import test from 'node:test';
import assert from 'node:assert/strict';
import { handle } from '../src/index.js';
import { MemoryStore } from '../src/store.js';
import { checkQuota, readConfig, writeConfig, DEFAULT_LIMITS } from '../src/limits.js';
import { checkWav, parse, ApiError } from '../src/azure.js';
import { CLEANUP_MODEL, COACH_MODEL } from '../src/openrouter.js';
import { parseIssues, parseLesson } from '../src/coach.js';
import { verifyAccess, sha256Hex } from '../src/auth.js';

const ENV = {
  AZURE_SPEECH_KEY: 'azure-test-key',
  AZURE_SPEECH_REGION: 'eastus',
  OPENROUTER_API_KEY: 'openrouter-test-key',
  ADMIN_EMAIL: 'me@example.com',
  ACCESS_TEAM_DOMAIN: 'team.cloudflareaccess.com',
  ACCESS_AUD: 'aud-123',
};

/** A silent 16 kHz mono 16-bit WAV of the given length. */
function wav(seconds, { rate = 16000, channels = 1 } = {}) {
  const data = Buffer.alloc(Math.round(seconds * rate * 2 * channels));
  const header = Buffer.alloc(44);
  header.write('RIFF', 0);
  header.writeUInt32LE(36 + data.length, 4);
  header.write('WAVEfmt ', 8);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(channels, 22);
  header.writeUInt32LE(rate, 24);
  header.writeUInt32LE(rate * 2 * channels, 28);
  header.writeUInt16LE(2 * channels, 32);
  header.writeUInt16LE(16, 34);
  header.write('data', 36);
  header.writeUInt32LE(data.length, 40);
  return new Uint8Array(Buffer.concat([header, data]));
}

const SUCCESS = {
  RecognitionStatus: 'Success',
  NBest: [{ Display: 'different', PronunciationAssessment: { AccuracyScore: 91, CompletenessScore: 100 }, Words: [] }],
};

/** A fake upstream that answers for Azure and OpenRouter, and records every call. */
function upstream({ azure = SUCCESS, azureStatus = 200, cleanupReply = 'A cleaner sentence.', cleanupStatus = 200 } = {}) {
  const calls = [];
  const fetch = async (url, init = {}) => {
    const href = String(url);
    calls.push({ url: href, init });
    if (href.includes('stt.speech.microsoft.com')) return new Response(JSON.stringify(azure), { status: azureStatus });
    if (href.includes('openrouter.ai')) {
      return new Response(JSON.stringify({ choices: [{ message: { content: cleanupReply } }] }), { status: cleanupStatus });
    }
    throw new Error(`unexpected request to ${href}`);
  };
  return { fetch, calls };
}

const assessRequest = (body = wav(1), { token, reference = 'different' } = {}) =>
  new Request(`https://api.clappin.app/v1/assess?reference=${encodeURIComponent(reference)}`, {
    method: 'POST',
    headers: { 'Content-Type': 'audio/wav', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body,
  });

const cleanupRequest = (payload, { token, raw } = {}) =>
  new Request('https://api.clappin.app/v1/cleanup', {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: `Bearer ${token}` } : {}) },
    body: raw ?? JSON.stringify(payload),
  });

// ---- Keys for the Cloudflare Access tests -------------------------------------------------------------------------

async function accessKeys() {
  const pair = await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  );
  const jwk = { ...(await crypto.subtle.exportKey('jwk', pair.publicKey)), kid: 'k1', alg: 'RS256', use: 'sig' };
  return { privateKey: pair.privateKey, jwk };
}

async function signJwt(privateKey, claims, { kid = 'k1' } = {}) {
  const encode = (value) => Buffer.from(value).toString('base64url');
  const header = encode(JSON.stringify({ alg: 'RS256', kid, typ: 'JWT' }));
  const payload = encode(JSON.stringify(claims));
  const signature = await crypto.subtle.sign('RSASSA-PKCS1-v1_5', privateKey, new TextEncoder().encode(`${header}.${payload}`));
  return `${header}.${payload}.${Buffer.from(signature).toString('base64url')}`;
}

const goodClaims = (overrides = {}) => ({
  iss: 'https://team.cloudflareaccess.com',
  aud: ['aud-123'],
  exp: Math.floor(Date.now() / 1000) + 3600,
  email: 'me@example.com',
  ...overrides,
});

/** Fetch that serves the Access signing keys and nothing else. */
const certsFetch = (jwk) => async (url) => {
  if (String(url).endsWith('/cdn-cgi/access/certs')) return Response.json({ keys: [jwk] });
  throw new Error(`unexpected request to ${url}`);
};

// ---- Pure rules ----------------------------------------------------------------------------------------------------

test('checkWav accepts 16 kHz mono 16-bit up to 30 seconds and names what is wrong otherwise', () => {
  assert.equal(checkWav(wav(1)), null);
  assert.equal(checkWav(wav(1, { rate: 44100 })), 'wrong_format');
  assert.equal(checkWav(wav(1, { channels: 2 })), 'wrong_format');
  assert.equal(checkWav(wav(31)), 'too_long');
  assert.equal(checkWav(wav(0.1)), 'too_short');
  assert.equal(checkWav(new Uint8Array(100)), 'not_wav');
});

test('parse reads scores and treats silence as no_speech', () => {
  const result = parse(SUCCESS);
  assert.equal(result.accuracy, 91);
  assert.equal(result.completeness, 100);
  assert.throws(() => parse({ RecognitionStatus: 'NoMatch' }), (error) => error instanceof ApiError && error.code === 'no_speech');
});

test('parse keeps where each word sits in the recording, in seconds', () => {
  const root = {
    RecognitionStatus: 'Success',
    NBest: [{ Display: 'hi there', PronunciationAssessment: { AccuracyScore: 90 }, Words: [
      { Word: 'hi', Offset: 5_000_000, Duration: 2_500_000, PronunciationAssessment: { AccuracyScore: 95 } },
      { Word: 'there', PronunciationAssessment: { AccuracyScore: 80 } },
    ] }],
  };
  const [first, second] = parse(root).words;
  assert.equal(first.start, 0.5);
  assert.equal(first.duration, 0.25);
  assert.equal(second.start, undefined, 'no timing is left out, not guessed');
});

test('settings default to running with the default limits, and bad values are refused', async () => {
  const store = new MemoryStore();
  assert.deepEqual(await readConfig(store), { enabled: true, limits: DEFAULT_LIMITS });
  const saved = await writeConfig(store, { enabled: false, limits: { assessPerDay: 50 } });
  assert.equal(saved.enabled, false);
  assert.equal(saved.limits.assessPerDay, 50);
  assert.equal(saved.limits.cleanupPerDay, DEFAULT_LIMITS.cleanupPerDay);
  await assert.rejects(writeConfig(store, { limits: { assessPerDay: -1 } }), RangeError);
  await assert.rejects(writeConfig(store, { limits: { nonsense: 1 } }), RangeError);
  await assert.rejects(writeConfig(store, { enabled: 'yes' }), RangeError);
});

test('the daily total stops more calls for everyone and resets the next day', async () => {
  const store = new MemoryStore();
  const limits = { ...DEFAULT_LIMITS, assessPerDay: 2 };
  const day1 = Date.UTC(2026, 10, 29, 12);
  assert.equal((await checkQuota(store, { kind: 'assess', limits, now: day1 })).ok, true);
  assert.equal((await checkQuota(store, { kind: 'assess', limits, now: day1 })).ok, true);
  const refused = await checkQuota(store, { kind: 'assess', limits, now: day1 });
  assert.equal(refused.code, 'daily_total');
  assert.ok(refused.retryAfterSeconds > 0);
  assert.equal((await checkQuota(store, { kind: 'assess', limits, now: day1 + 86_400_000 })).ok, true);
});

test('a shared token has its own hourly allowance that does not touch other tokens', async () => {
  const store = new MemoryStore();
  const limits = { ...DEFAULT_LIMITS, tokenPerHour: 2 };
  const now = Date.UTC(2026, 10, 29, 12, 5);
  const friend = { id: 'friend' };
  const other = { id: 'other' };
  assert.equal((await checkQuota(store, { kind: 'cleanup', limits, token: friend, now })).ok, true);
  assert.equal((await checkQuota(store, { kind: 'cleanup', limits, token: friend, now })).ok, true);
  const refused = await checkQuota(store, { kind: 'cleanup', limits, token: friend, now });
  assert.equal(refused.code, 'token_hourly');
  assert.ok(refused.retryAfterSeconds <= 3600);
  assert.equal((await checkQuota(store, { kind: 'cleanup', limits, token: other, now })).ok, true);
});

// ---- Routes --------------------------------------------------------------------------------------------------------

test('assess returns Azure scores and never the key', async () => {
  const { fetch, calls } = upstream();
  const response = await handle(assessRequest(), ENV, { store: new MemoryStore(), fetch });
  assert.equal(response.status, 200);
  const text = await response.text();
  assert.equal(JSON.parse(text).accuracy, 91);
  assert.ok(!text.includes(ENV.AZURE_SPEECH_KEY), 'the key must not appear in a response');
  assert.equal(calls[0].init.headers['Ocp-Apim-Subscription-Key'], ENV.AZURE_SPEECH_KEY);
});

test('assess is refused when paused, when the key is missing, and when the audio is wrong', async () => {
  const store = new MemoryStore();
  const { fetch, calls } = upstream();
  await writeConfig(store, { enabled: false });
  assert.equal((await handle(assessRequest(), ENV, { store, fetch })).status, 503);
  await writeConfig(store, { enabled: true });
  assert.equal((await handle(assessRequest(), {}, { store, fetch })).status, 503);
  assert.equal((await handle(assessRequest(wav(1, { rate: 44100 })), ENV, { store, fetch })).status, 400);
  assert.equal(calls.length, 0, 'nothing should reach Azure in these cases');
});

test('the daily total is enforced on the routes, and refused calls are not sent upstream', async () => {
  const store = new MemoryStore();
  await writeConfig(store, { limits: { assessPerDay: 1 } });
  const { fetch, calls } = upstream();
  assert.equal((await handle(assessRequest(), ENV, { store, fetch })).status, 200);
  const refused = await handle(assessRequest(), ENV, { store, fetch });
  assert.equal(refused.status, 429);
  assert.equal((await refused.json()).error, 'daily_total');
  assert.equal(calls.length, 1);
});

test('a shared token works, and stops working the moment it is revoked', async () => {
  const store = new MemoryStore();
  const { fetch } = upstream();
  const token = 'clp_friend_token_for_the_test';
  await store.addToken({ hash: await sha256Hex(token), label: 'Friend', created: Date.now() });
  assert.equal((await handle(assessRequest(wav(1), { token }), ENV, { store, fetch })).status, 200);
  assert.equal((await handle(assessRequest(wav(1), { token: 'clp_wrong' }), ENV, { store, fetch })).status, 401);
  await store.revokeToken(await sha256Hex(token));
  assert.equal((await handle(assessRequest(wav(1), { token }), ENV, { store, fetch })).status, 401);
});

test('cleanup returns the cleaned text, uses a fixed model, and keeps the key server-side', async () => {
  const { fetch, calls } = upstream({ cleanupReply: '"I would like to book a table."' });
  const response = await handle(cleanupRequest({ text: 'um I wanna like book a table', model: 'expensive/model' }), ENV, {
    store: new MemoryStore(),
    fetch,
  });
  assert.equal(response.status, 200);
  const body = await response.json();
  assert.equal(body.text, 'I would like to book a table.');
  assert.ok(!JSON.stringify(body).includes(ENV.OPENROUTER_API_KEY));
  const sent = JSON.parse(calls[0].init.body);
  assert.equal(sent.model, CLEANUP_MODEL, 'callers cannot choose the model');
  assert.equal(calls[0].init.headers.Authorization, `Bearer ${ENV.OPENROUTER_API_KEY}`);
});

test('cleanup rejects empty, oversized and malformed requests before spending anything', async () => {
  const { fetch, calls } = upstream();
  const store = new MemoryStore();
  assert.equal((await handle(cleanupRequest({ text: '   ' }), ENV, { store, fetch })).status, 400);
  assert.equal((await handle(cleanupRequest({ text: 'x'.repeat(1001) }), ENV, { store, fetch })).status, 400);
  assert.equal((await handle(cleanupRequest(null, { raw: '{nope' }), ENV, { store, fetch })).status, 400);
  assert.equal((await handle(cleanupRequest({ text: 'hi' }), {}, { store, fetch })).status, 503);
  assert.equal(calls.length, 0);
});

test('status reports only whether each service is set up, never the keys', async () => {
  const response = await handle(new Request('https://api.clappin.app/v1/status'), ENV, { store: new MemoryStore() });
  const text = await response.text();
  assert.deepEqual(JSON.parse(text), { enabled: true, soundCheck: { configured: true }, cleanup: { configured: true }, coach: { configured: true } });
  assert.ok(!text.includes(ENV.AZURE_SPEECH_KEY));
  assert.ok(!text.includes(ENV.OPENROUTER_API_KEY));
});

test('unknown routes are 404 and a GET to assess is 405', async () => {
  const store = new MemoryStore();
  assert.equal((await handle(new Request('https://api.clappin.app/nope'), ENV, { store })).status, 404);
  assert.equal((await handle(new Request('https://api.clappin.app/v1/assess'), ENV, { store })).status, 405);
});

// ---- Admin ---------------------------------------------------------------------------------------------------------

test('the admin page refuses anyone without a valid Cloudflare Access token', async () => {
  const store = new MemoryStore();
  const response = await handle(new Request('https://api.clappin.app/admin/api/state'), ENV, { store });
  assert.equal(response.status, 403);
});

test('the admin can pause, set limits, create a token once, and revoke it', async () => {
  const keys = await accessKeys();
  const store = new MemoryStore();
  const { fetch } = upstream();
  const jwt = await signJwt(keys.privateKey, goodClaims());
  const admin = (path, init = {}) =>
    handle(
      new Request(`https://api.clappin.app${path}`, {
        ...init,
        headers: { 'cf-access-jwt-assertion': jwt, ...(init.headers || {}) },
      }),
      ENV,
      { store, fetch: certsFetch(keys.jwk) },
    );
  const json = (value) => ({ method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(value) });

  const state = await admin('/admin/api/state');
  assert.equal(state.status, 200);
  assert.equal((await state.json()).keys.azure, true);

  assert.equal((await admin('/admin/api/settings', json({ enabled: false }))).status, 200);
  assert.equal((await readConfig(store)).enabled, false);

  const plain = await admin('/admin/api/settings', { method: 'POST', body: '{"enabled":true}' });
  assert.equal(plain.status, 415, 'writes must be JSON, which a cross-site form cannot send');

  const created = await admin('/admin/api/tokens', json({ label: 'Friend' }));
  const { token, state: afterCreate } = await created.json();
  assert.match(token, /^clp_[0-9a-f]{48}$/);
  assert.ok(!JSON.stringify(afterCreate).includes(token), 'the token is never listed again');
  assert.equal(afterCreate.tokens[0].label, 'Friend');

  const hash = await sha256Hex(token);
  await admin('/admin/api/settings', json({ enabled: true }));
  assert.equal((await handle(assessRequest(wav(1), { token }), ENV, { store, fetch })).status, 200, 'works before revoking');
  await admin('/admin/api/tokens/revoke', json({ hash }));
  const revoked = await handle(assessRequest(wav(1), { token }), ENV, { store, fetch });
  assert.equal(revoked.status, 401);
});

test('verifyAccess accepts a signed token for this app and this admin email only', async () => {
  const keys = await accessKeys();
  const request = (jwt) => new Request('https://api.clappin.app/admin', { headers: { 'cf-access-jwt-assertion': jwt } });
  const check = (jwt, fetch = certsFetch(keys.jwk)) => verifyAccess(request(jwt), ENV, { fetchImpl: fetch });

  assert.equal(await check(await signJwt(keys.privateKey, goodClaims())), 'me@example.com');
  assert.equal(await check(await signJwt(keys.privateKey, goodClaims({ email: 'someone@else.com' }))), null);
  assert.equal(await check(await signJwt(keys.privateKey, goodClaims({ aud: ['other-app'] }))), null);
  assert.equal(await check(await signJwt(keys.privateKey, goodClaims({ iss: 'https://evil.example' }))), null);
  assert.equal(await check(await signJwt(keys.privateKey, goodClaims({ exp: 1 }))), null, 'expired');
  assert.equal(await check(await signJwt(keys.privateKey, goodClaims(), { kid: 'unknown' })), null);

  // A valid token with its payload changed afterwards fails the signature check.
  const genuine = await signJwt(keys.privateKey, goodClaims({ email: 'someone@else.com' }));
  const [header, , signature] = genuine.split('.');
  const forged = `${header}.${Buffer.from(JSON.stringify(goodClaims())).toString('base64url')}.${signature}`;
  assert.equal(await check(forged), null);
  assert.equal(await verifyAccess(new Request('https://api.clappin.app/admin'), ENV, { fetchImpl: certsFetch(keys.jwk) }), null);
});

// ---- The coach: slip finder and lessons -----------------------------------------------------------------------------

const coachRequest = (path, payload, { raw } = {}) =>
  new Request(`https://api.clappin.app/v1/${path}`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: raw ?? JSON.stringify(payload),
  });

const LESSON_REPLY = JSON.stringify({
  rule: 'Use fewer for things you can count.',
  why: 'Everyday talk uses less for both.',
  trick: 'Put a number in front.',
  examples: [{ wrong: 'less bugs', right: 'fewer bugs' }, { wrong: 'less meetings', right: 'fewer meetings' }, { wrong: 'less people', right: 'fewer people' }, { wrong: 'extra', right: 'extra' }],
  practice: ['We have fewer bugs.', 'Fewer meetings help.', 'Fewer people came.', 'A fourth one.'],
});

test('issues returns only slips that really are in the sentence, with the fixed model and the key kept server-side', async () => {
  const reply = JSON.stringify([
    { kind: 'grammar', said: 'less people', better: 'fewer people', rule: 'Fewer or less' },
    { kind: 'grammar', said: 'invented words', better: 'real words', rule: 'Made up' },
    { kind: 'wording', said: 'less people', better: 'LESS PEOPLE', rule: 'Same thing' },
  ]);
  const { fetch, calls } = upstream({ cleanupReply: `Here you go:\n${reply}` });
  const response = await handle(coachRequest('issues', { said: 'There are less people today', model: 'expensive/model' }), ENV, { store: new MemoryStore(), fetch });
  assert.equal(response.status, 200);
  const body = await response.json();
  assert.deepEqual(body.issues, [{ kind: 'grammar', said: 'less people', better: 'fewer people', rule: 'Fewer or less' }]);
  assert.ok(!JSON.stringify(body).includes(ENV.OPENROUTER_API_KEY));
  assert.equal(JSON.parse(calls[0].init.body).model, COACH_MODEL, 'callers cannot choose the model');
  assert.match(JSON.parse(calls[0].init.body).messages[1].content, /<said>There are less people today<\/said>/);
});

test('lesson returns a trimmed, well-formed lesson', async () => {
  const { fetch } = upstream({ cleanupReply: LESSON_REPLY });
  const response = await handle(
    coachRequest('lesson', { title: 'Fewer or less', kind: 'grammar', examples: [{ said: 'less people', better: 'fewer people' }] }),
    ENV,
    { store: new MemoryStore(), fetch },
  );
  assert.equal(response.status, 200);
  const { lesson } = await response.json();
  assert.equal(lesson.examples.length, 3);
  assert.equal(lesson.practice.length, 3);
  assert.equal(lesson.rule, 'Use fewer for things you can count.');
});

test('lesson answers 502 when the model sends something that is not a lesson', async () => {
  const { fetch } = upstream({ cleanupReply: 'Sorry, I cannot help.' });
  const response = await handle(
    coachRequest('lesson', { title: 'Fewer or less', examples: [{ said: 'a', better: 'b' }] }),
    ENV,
    { store: new MemoryStore(), fetch },
  );
  assert.equal(response.status, 502);
});

test('the coach rejects bad input before spending anything, and honours the key, the pause and the daily total', async () => {
  const { fetch, calls } = upstream({ cleanupReply: '[]' });
  const store = new MemoryStore();
  assert.equal((await handle(coachRequest('issues', { said: '  ' }), ENV, { store, fetch })).status, 400);
  assert.equal((await handle(coachRequest('issues', null, { raw: '{nope' }), ENV, { store, fetch })).status, 400);
  assert.equal((await handle(coachRequest('issues', { said: 'x'.repeat(1001) }), ENV, { store, fetch })).status, 200, 'long text is clipped, not rejected');
  assert.equal((await handle(coachRequest('lesson', { title: 'T', examples: [] }), ENV, { store, fetch })).status, 400);
  assert.equal((await handle(coachRequest('issues', { said: 'hi there' }), {}, { store, fetch })).status, 503);
  assert.equal(calls.length, 1, 'only the clipped request reached the model');

  const small = new MemoryStore();
  await writeConfig(small, { limits: { coachPerDay: 1 } });
  assert.equal((await handle(coachRequest('issues', { said: 'one two' }), ENV, { store: small, fetch })).status, 200);
  assert.equal((await handle(coachRequest('issues', { said: 'one two' }), ENV, { store: small, fetch })).status, 429);

  await writeConfig(store, { enabled: false });
  assert.equal((await handle(coachRequest('issues', { said: 'one two' }), ENV, { store, fetch })).status, 503);
  assert.equal((await handle(new Request('https://api.clappin.app/v1/issues'), ENV, { store })).status, 405);
});

test('parseIssues and parseLesson survive broken replies', () => {
  assert.deepEqual(parseIssues('no json here', 'anything'), []);
  assert.deepEqual(parseIssues('[{broken', 'anything'), []);
  assert.equal(parseLesson('nothing'), null);
  assert.equal(parseLesson('{"rule":"r","examples":[],"practice":["p"]}'), null);
});

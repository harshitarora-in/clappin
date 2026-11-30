'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const { Platform, platformFromEnv } = require('../lib/platform');
const { Limiter } = require('../lib/limits');
const { createServer } = require('../server');

/** A silent 16 kHz mono 16-bit WAV of the given length. */
function wav(seconds) {
  const data = Buffer.alloc(Math.round(seconds * 16000 * 2));
  const header = Buffer.alloc(44);
  header.write('RIFF', 0);
  header.writeUInt32LE(36 + data.length, 4);
  header.write('WAVEfmt ', 8);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(1, 22);
  header.writeUInt32LE(16000, 24);
  header.writeUInt32LE(32000, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write('data', 36);
  header.writeUInt32LE(data.length, 40);
  return Buffer.concat([header, data]);
}

/** A fake platform. `state` decides what /v1/status says; every call is recorded. */
function fakePlatform(state = {}) {
  const calls = [];
  const fetchImpl = async (url, init = {}) => {
    const href = String(url);
    calls.push({ url: href, init });
    if (href.endsWith('/v1/status')) {
      if (state.down) throw new Error('connection refused');
      return Response.json({
        enabled: state.enabled !== false,
        soundCheck: { configured: state.soundCheck !== false },
        cleanup: { configured: state.cleanup !== false },
        coach: { configured: state.coach !== false },
      });
    }
    if (href.includes('/v1/assess')) {
      return Response.json(state.assessBody || { accuracy: 88, words: [] }, { status: state.assessStatus || 200 });
    }
    if (href.endsWith('/v1/cleanup')) {
      return Response.json(state.cleanupBody || { text: 'A cleaner sentence.' }, { status: state.cleanupStatus || 200 });
    }
    if (href.endsWith('/v1/issues')) return Response.json({ issues: [{ kind: 'grammar', said: 'less people', better: 'fewer people', rule: 'Fewer or less' }] });
    if (href.endsWith('/v1/lesson')) return Response.json({ lesson: { rule: 'r', why: 'w', trick: 't', examples: [{ wrong: 'a', right: 'b' }], practice: ['p'] } });
    throw new Error(`unexpected ${href}`);
  };
  return { fetchImpl, calls };
}

const BASE = 'https://api.test.example';

async function withServer(platform, fn, limiters) {
  const server = createServer({ platform, limiters });
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const url = `http://127.0.0.1:${server.address().port}`;
  try {
    await fn(url);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
}

// ---- The client ----------------------------------------------------------------------------------------------------

test('with no CLAPPIN_API the platform is off and says the key is not set', async () => {
  const platform = new Platform({});
  assert.equal(platform.configured, false);
  assert.equal((await platform.soundCheckProblem()).error, 'not_configured');
  assert.equal((await platform.cleanupProblem()).error, 'not_configured');
  assert.equal(platformFromEnv({}).configured, false);
  assert.equal(platformFromEnv({ CLAPPIN_API: 'https://api.test.example/' }).base, BASE);
});

test('status is cached for a minute, so a busy page does not ask the platform on every click', async () => {
  const { fetchImpl, calls } = fakePlatform();
  let now = 0;
  const platform = new Platform({ base: BASE, fetchImpl, now: () => now });
  assert.equal((await platform.status()).soundCheck, true);
  await platform.status();
  assert.equal(calls.length, 1);
  now += 61_000;
  await platform.status();
  assert.equal(calls.length, 2);
});

test('a platform that is down is noticed quickly and reported as unavailable, not as a missing key', async () => {
  const { fetchImpl } = fakePlatform({ down: true });
  let now = 0;
  const platform = new Platform({ base: BASE, fetchImpl, now: () => now });
  assert.equal((await platform.soundCheckProblem()).error, 'unavailable');
  assert.equal((await platform.cleanupProblem()).error, 'unavailable');
});

test('a paused platform says so, and a platform without the key says the key is not set', async () => {
  const paused = new Platform({ base: BASE, fetchImpl: fakePlatform({ enabled: false }).fetchImpl });
  assert.equal((await paused.soundCheckProblem()).error, 'paused');
  const noKey = new Platform({ base: BASE, fetchImpl: fakePlatform({ soundCheck: false }).fetchImpl });
  assert.equal((await noKey.soundCheckProblem()).error, 'not_configured');
  assert.equal(await noKey.cleanupProblem() === null, true, 'cleanup is still on');
});

test('an assess call is passed on as the platform answered it, with the shared token if one is set', async () => {
  const { fetchImpl, calls } = fakePlatform({ assessBody: { accuracy: 77 } });
  const platform = new Platform({ base: BASE, token: 'clp_shared', fetchImpl });
  const result = await platform.assess(wav(1), 'different');
  assert.equal(result.status, 200);
  assert.deepEqual(result.body, { accuracy: 77 });
  const call = calls.find((c) => c.url.includes('/v1/assess'));
  assert.match(call.url, /\/v1\/assess\?reference=different$/);
  assert.equal(call.init.headers.Authorization, 'Bearer clp_shared');
});

test('a call that cannot reach the platform becomes a clean 502, not a crash', async () => {
  const platform = new Platform({ base: BASE, fetchImpl: async () => { throw new Error('offline'); } });
  const result = await platform.cleanup('hello');
  assert.equal(result.status, 502);
  assert.equal(result.body.error, 'unreachable');
});

// ---- The server, passing calls on ----------------------------------------------------------------------------------

test('the server passes sound checks to the platform and relays the scores', async () => {
  const { fetchImpl, calls } = fakePlatform({ assessBody: { accuracy: 91, words: [{ word: 'different' }] } });
  const platform = new Platform({ base: BASE, fetchImpl });
  await withServer(platform, async (url) => {
    const response = await fetch(`${url}/api/assess?reference=different`, { method: 'POST', body: wav(1) });
    assert.equal(response.status, 200);
    assert.equal((await response.json()).accuracy, 91);
    const forwarded = calls.find((c) => c.url.includes('/v1/assess'));
    assert.equal(forwarded.init.body.length, wav(1).length, 'the audio is forwarded unchanged');
  });
});

test('the server refuses a sound check while the platform is paused, without calling Azure', async () => {
  const { fetchImpl, calls } = fakePlatform({ enabled: false });
  const platform = new Platform({ base: BASE, fetchImpl });
  await withServer(platform, async (url) => {
    const response = await fetch(`${url}/api/assess?reference=different`, { method: 'POST', body: wav(1) });
    assert.equal(response.status, 503);
    assert.equal((await response.json()).error, 'paused');
  });
  assert.equal(calls.filter((c) => c.url.includes('/v1/assess')).length, 0);
});

test('the per-visitor limit applies on the proxy path too, before anything is forwarded', async () => {
  const { fetchImpl, calls } = fakePlatform();
  const platform = new Platform({ base: BASE, fetchImpl });
  const limiters = { assess: new Limiter({ perVisitorPerHour: 1, totalPerDay: 100 }), cleanup: new Limiter({ perVisitorPerHour: 20, totalPerDay: 300 }) };
  await withServer(platform, async (url) => {
    assert.equal((await fetch(`${url}/api/assess?reference=a`, { method: 'POST', body: wav(1) })).status, 200);
    const second = await fetch(`${url}/api/assess?reference=a`, { method: 'POST', body: wav(1) });
    assert.equal(second.status, 429);
  }, limiters);
  assert.equal(calls.filter((c) => c.url.includes('/v1/assess')).length, 1);
});

test('cleanup is relayed, and bad input is refused before the platform is asked', async () => {
  const { fetchImpl, calls } = fakePlatform({ cleanupBody: { text: 'I would like a table.' } });
  const platform = new Platform({ base: BASE, fetchImpl });
  await withServer(platform, async (url) => {
    const post = (body) => fetch(`${url}/api/cleanup`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body });
    const ok = await post(JSON.stringify({ text: 'um I wanna a table' }));
    assert.equal(ok.status, 200);
    assert.equal((await ok.json()).text, 'I would like a table.');
    assert.equal((await post('{nope')).status, 400);
    assert.equal((await post(JSON.stringify({ text: '   ' }))).status, 400);
    assert.equal((await post(JSON.stringify({ text: 'x'.repeat(1001) }))).status, 400);
    assert.equal((await fetch(`${url}/api/cleanup`)).status, 405);
  });
  assert.equal(calls.filter((c) => c.url.includes('/v1/cleanup')).length, 1);
});

test('status says whether the platform can do the sound check and cleanup, and never shows a key', async () => {
  const { fetchImpl } = fakePlatform();
  const platform = new Platform({ base: BASE, fetchImpl });
  await withServer(platform, async (url) => {
    const status = await (await fetch(`${url}/api/status`)).json();
    assert.equal(status.soundCheck.configured, true);
    assert.equal(status.cleanup.configured, true);
    assert.ok(!JSON.stringify(status).toLowerCase().includes('key'));
  });
});

test('with the platform down, the app still answers clearly', async () => {
  const { fetchImpl } = fakePlatform({ down: true });
  const platform = new Platform({ base: BASE, fetchImpl });
  await withServer(platform, async (url) => {
    const status = await (await fetch(`${url}/api/status`)).json();
    assert.equal(status.soundCheck.configured, false);
    const assess = await fetch(`${url}/api/assess?reference=a`, { method: 'POST', body: wav(1) });
    assert.equal(assess.status, 503);
    assert.equal((await assess.json()).error, 'unavailable');
    assert.equal((await fetch(`${url}/`)).status, 200);
  });
});

test('the coach routes are relayed, trimmed to what the platform takes, and refused when the input is bad', async () => {
  const { fetchImpl, calls } = fakePlatform();
  const platform = new Platform({ base: BASE, fetchImpl });
  await withServer(platform, async (url) => {
    const post = (path, body) => fetch(`${url}/api/${path}`, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body });
    const issues = await post('issues', JSON.stringify({ said: 'There are less people', model: 'expensive/model' }));
    assert.equal(issues.status, 200);
    assert.equal((await issues.json()).issues[0].better, 'fewer people');
    const lesson = await post('lesson', JSON.stringify({ title: 'Fewer or less', kind: 'grammar', examples: [{ said: 'less people', better: 'fewer people' }, { said: '', better: 'x' }] }));
    assert.equal(lesson.status, 200);
    assert.equal((await lesson.json()).lesson.rule, 'r');
    assert.equal((await post('issues', '{nope')).status, 400);
    assert.equal((await post('issues', JSON.stringify({ said: ' ' }))).status, 400);
    assert.equal((await post('lesson', JSON.stringify({ title: 'T', examples: [] }))).status, 400);
    assert.equal((await fetch(`${url}/api/issues`)).status, 405);
  });
  const sent = JSON.parse(calls.find((c) => c.url.endsWith('/v1/issues')).init.body);
  assert.deepEqual(Object.keys(sent).sort(), ['cleaned', 'said'], 'nothing else is passed on');
  assert.equal(JSON.parse(calls.find((c) => c.url.endsWith('/v1/lesson')).init.body).examples.length, 1);
  assert.equal(calls.filter((c) => c.url.endsWith('/v1/issues') || c.url.endsWith('/v1/lesson')).length, 2);
});

test('the coach has its own per-visitor limit, and says when it is off', async () => {
  const { fetchImpl, calls } = fakePlatform();
  const platform = new Platform({ base: BASE, fetchImpl });
  const limiters = {
    assess: new Limiter({}),
    cleanup: new Limiter({}),
    coach: new Limiter({ perVisitorPerHour: 1, totalPerDay: 100 }),
  };
  await withServer(platform, async (url) => {
    const ask = () => fetch(`${url}/api/issues`, { method: 'POST', body: JSON.stringify({ said: 'one two three' }) });
    assert.equal((await ask()).status, 200);
    assert.equal((await ask()).status, 429);
  }, limiters);
  assert.equal(calls.filter((c) => c.url.endsWith('/v1/issues')).length, 1);

  const off = fakePlatform({ coach: false });
  await withServer(new Platform({ base: BASE, fetchImpl: off.fetchImpl }), async (url) => {
    const status = await (await fetch(`${url}/api/status`)).json();
    assert.equal(status.coach.configured, false);
    const response = await fetch(`${url}/api/issues`, { method: 'POST', body: JSON.stringify({ said: 'one two three' }) });
    assert.equal(response.status, 503);
  });
});

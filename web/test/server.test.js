'use strict';

const test = require('node:test');
const assert = require('node:assert/strict');
const azure = require('../lib/azure');
const { Limiter } = require('../lib/limits');
const { createServer, checkWav } = require('../server');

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
  return Buffer.concat([header, data]);
}

async function withServer(fn) {
  const server = createServer();
  await new Promise((resolve) => server.listen(0, '127.0.0.1', resolve));
  const base = `http://127.0.0.1:${server.address().port}`;
  try {
    await fn(base);
  } finally {
    await new Promise((resolve) => server.close(resolve));
  }
}

// ---- Azure parsing ---------------------------------------------------------------------------------------------

const restResponse = {
  RecognitionStatus: 'Success',
  NBest: [
    {
      Display: 'Wednesday.',
      AccuracyScore: 82,
      CompletenessScore: 100,
      ProsodyScore: 71,
      Words: [
        {
          Word: 'wednesday',
          AccuracyScore: 80,
          ErrorType: 'None',
          Phonemes: [
            { Phoneme: 'w', AccuracyScore: 100 },
            { Phoneme: 'eh', AccuracyScore: 62 },
          ],
          Feedback: { Prosody: { Break: { ErrorTypes: ['UnexpectedBreak'] }, Intonation: { ErrorTypes: ['Monotone'] } } },
        },
      ],
    },
  ],
};

test('parse reads the flat REST layout, with phonemes and prosody', () => {
  const result = azure.parse(restResponse);
  assert.equal(result.recognized, 'Wednesday.');
  assert.equal(result.accuracy, 82);
  assert.equal(result.words[0].phonemes[1].accuracy, 62);
  assert.deepEqual(result.prosody, { score: 71, monotone: true, unexpectedBreaks: ['wednesday'], missingBreaks: [] });
});

test('parse keeps where each word sits in the recording, in seconds, and leaves it out when Azure sent none', () => {
  const root = {
    RecognitionStatus: 'Success',
    NBest: [{ Display: 'Hi there.', PronunciationAssessment: { AccuracyScore: 90 }, Words: [
      { Word: 'hi', Offset: 5_000_000, Duration: 2_500_000, PronunciationAssessment: { AccuracyScore: 95 }, Phonemes: [] },
      { Word: 'there', PronunciationAssessment: { AccuracyScore: 80 }, Phonemes: [] },
    ] }],
  };
  const [first, second] = azure.parse(root).words;
  assert.equal(first.start, 0.5);
  assert.equal(first.duration, 0.25);
  assert.equal(second.start, undefined);
});

test('parse reads the nested SDK layout', () => {
  const nested = {
    RecognitionStatus: 'Success',
    NBest: [{ Display: 'Hi.', PronunciationAssessment: { AccuracyScore: 90 }, Words: [{ Word: 'hi', PronunciationAssessment: { AccuracyScore: 88, ErrorType: 'None' }, Phonemes: [] }] }],
  };
  const result = azure.parse(nested);
  assert.equal(result.accuracy, 90);
  assert.equal(result.words[0].accuracy, 88);
  assert.equal(result.prosody, null);
});

test('parse reports silence as no_speech', () => {
  assert.throws(() => azure.parse({ RecognitionStatus: 'NoMatch' }), (error) => error.code === 'no_speech');
});

test('config needs both a key and a plausible region', () => {
  assert.equal(azure.config({}).configured, false);
  assert.equal(azure.config({ AZURE_SPEECH_KEY: 'x', AZURE_SPEECH_REGION: 'eastus' }).configured, true);
  assert.equal(azure.config({ AZURE_SPEECH_KEY: 'x', AZURE_SPEECH_REGION: 'evil.example.com/' }).configured, false);
});

test('assess sends the key and the assessment header, and maps a rejected key', async () => {
  let seen;
  const env = { AZURE_SPEECH_KEY: 'secret-key', AZURE_SPEECH_REGION: 'eastus' };
  const ok = await azure.assess(wav(1), 'wednesday', env, async (url, init) => {
    seen = { url, init };
    return { status: 200, json: async () => restResponse };
  });
  assert.equal(ok.words[0].word, 'wednesday');
  assert.match(seen.url, /^https:\/\/eastus\.stt\.speech\.microsoft\.com\//);
  assert.equal(seen.init.headers['Ocp-Apim-Subscription-Key'], 'secret-key');
  const header = JSON.parse(Buffer.from(seen.init.headers['Pronunciation-Assessment'], 'base64').toString());
  assert.equal(header.ReferenceText, 'wednesday');
  assert.equal(header.EnableProsodyAssessment, true);

  await assert.rejects(azure.assess(wav(1), 'x', env, async () => ({ status: 401 })), (error) => error.code === 'key_rejected');
  await assert.rejects(azure.assess(wav(1), 'x', env, async () => ({ status: 429 })), (error) => error.code === 'quota');
  await assert.rejects(azure.assess(wav(1), 'x', {}, async () => ({ status: 200 })), (error) => error.code === 'not_configured');
});

// ---- Limits ----------------------------------------------------------------------------------------------------

test('limiter caps each visitor per hour and the whole server per day', () => {
  let now = 0;
  const limiter = new Limiter({ perVisitorPerHour: 2, totalPerDay: 3, now: () => now });
  assert.equal(limiter.take('a').ok, true);
  assert.equal(limiter.take('a').ok, true);
  assert.equal(limiter.take('a').reason, 'visitor_hourly');
  assert.equal(limiter.take('b').ok, true);
  assert.equal(limiter.take('c').reason, 'daily_total');
  now += 25 * 60 * 60 * 1000;
  assert.equal(limiter.take('a').ok, true);
});

// ---- WAV checks ------------------------------------------------------------------------------------------------

test('checkWav accepts 16 kHz mono and rejects the rest', () => {
  assert.equal(checkWav(wav(2)), null);
  assert.equal(checkWav(Buffer.from('not a wav file at all, not even close to one, no really....')), 'not_wav');
  assert.equal(checkWav(wav(2, { rate: 44100 })), 'wrong_format');
  assert.equal(checkWav(wav(2, { channels: 2 })), 'wrong_format');
  assert.equal(checkWav(wav(31)), 'too_long');
  assert.equal(checkWav(wav(0.05)), 'too_short');
});

// ---- The server, with no key set -------------------------------------------------------------------------------

test('the app starts with no keys: main page, status and a clear "not set" answer', async () => {
  const saved = { key: process.env.AZURE_SPEECH_KEY, region: process.env.AZURE_SPEECH_REGION };
  delete process.env.AZURE_SPEECH_KEY;
  delete process.env.AZURE_SPEECH_REGION;
  try {
    await withServer(async (base) => {
      const page = await fetch(`${base}/`);
      assert.equal(page.status, 200);
      assert.match(await page.text(), /Clappin/);

      assert.deepEqual((await (await fetch(`${base}/api/health`)).json()).ok, true);
      const status = await (await fetch(`${base}/api/status`)).json();
      assert.equal(status.soundCheck.configured, false);

      const words = await (await fetch(`${base}/shared/words.json`)).json();
      assert.ok(words.length >= 40);

      const assess = await fetch(`${base}/api/assess?reference=hello`, { method: 'POST', body: wav(1) });
      assert.equal(assess.status, 503);
      assert.equal((await assess.json()).error, 'not_configured');

      assert.equal((await fetch(`${base}/api/assess?reference=hello`)).status, 405);
      assert.equal((await fetch(`${base}/..%2f..%2fetc/passwd`)).status, 404);
      assert.equal((await fetch(`${base}/nope.txt`)).status, 404);
    });
  } finally {
    if (saved.key !== undefined) process.env.AZURE_SPEECH_KEY = saved.key;
    if (saved.region !== undefined) process.env.AZURE_SPEECH_REGION = saved.region;
  }
});

// ---- Security headers and file serving -------------------------------------------------------------------------

test('every response carries a strict content policy and cannot be framed', async () => {
  await withServer(async (base) => {
    for (const path of ['/', '/api/health', '/js/main.js', '/nope']) {
      const response = await fetch(base + path);
      const policy = response.headers.get('content-security-policy') || '';
      assert.match(policy, /script-src 'self'(;|$)/, path);
      assert.match(policy, /frame-ancestors 'none'/, path);
      assert.match(policy, /object-src 'none'/, path);
      assert.equal(response.headers.get('x-frame-options'), 'DENY', path);
      assert.equal(response.headers.get('x-content-type-options'), 'nosniff', path);
    }
  });
});

test('files outside the public folder cannot be fetched', async () => {
  await withServer(async (base) => {
    for (const path of ['/../server.js', '/%2e%2e/server.js', '/..%2fserver.js', '/shared/../server.js', '/%00', '/js/../../package.json']) {
      const response = await fetch(base + path);
      const text = await response.text();
      assert.ok(!text.includes('createServer'), path);
      assert.ok(!text.includes('"scripts"'), path);
    }
  });
});

import test from 'node:test';
import assert from 'node:assert/strict';

// capture.js reads the browser's speech recognition when it loads, so the fakes go in first.
const instances = [];

class FakeRecognition {
  constructor() {
    this.stopped = false;
    instances.push(this);
  }
  start() {
    setTimeout(() => this.onstart?.(), 5);
  }
  stop() {
    this.stopped = true;
    setTimeout(() => this.onend?.(), 5);
  }
  abort() { this.stop(); }
  // Test helpers: what the browser would do on its own.
  say(text) { this.onresult?.({ results: [[{ transcript: text }]] }); }
  endBySilence() { setTimeout(() => this.onend?.(), 1); }
  fail(code) { this.onerror?.({ error: code }); setTimeout(() => this.onend?.(), 1); }
}

class FakeRecorder {
  constructor() { this.mimeType = 'audio/webm'; }
  start() {}
  stop() { setTimeout(() => this.onstop?.(), 1); }
}

globalThis.window = globalThis;
globalThis.SpeechRecognition = FakeRecognition;
globalThis.MediaRecorder = FakeRecorder;
Object.defineProperty(globalThis.navigator, 'mediaDevices', { value: { getUserMedia: async () => ({ active: true, getTracks: () => [] }) }, configurable: true });

const { Capture, recognitionProblem, MIN_SECONDS } = await import('../public/js/capture.js');

const sleep = (ms) => new Promise((resolve) => setTimeout(resolve, ms));
const newCapture = (extra = {}) => {
  instances.length = 0;
  return new Capture({ ...extra });
};
const startedCapture = async (extra) => {
  const capture = newCapture(extra);
  await capture.open();
  capture.start({ maxSeconds: 30 });
  return capture;
};
const hold = async (capture, ms = MIN_SECONDS * 1000 + 60) => {
  await sleep(ms);
  return capture.stop();
};

test('says it is ready only once the browser has started listening', async () => {
  let ready = 0;
  const capture = await startedCapture({ onReady: () => ready++ });
  assert.equal(ready, 0, 'not ready the moment the button goes down');
  await sleep(30);
  assert.equal(ready, 1);
  await hold(capture);
  assert.equal(ready, 1, 'said once per try');
});

test('keeps listening through a silent gap and joins what was said before and after it', async () => {
  const capture = await startedCapture();
  await sleep(20);
  instances[0].say('I would like');
  instances[0].endBySilence(); // the browser gave up after a quiet few seconds
  await sleep(30);
  assert.equal(instances.length, 2, 'started listening again while the button was still held');
  instances[1].say('to book a table');
  const take = await hold(capture);
  assert.equal(take.transcript, 'I would like to book a table');
});

test('does not start again after the speaker lets go', async () => {
  const capture = await startedCapture();
  await sleep(20);
  instances[0].say('hello');
  await hold(capture);
  await sleep(30);
  assert.equal(instances.length, 1);
});

test('keeps the reason when the browser cannot listen, and does not loop', async () => {
  const capture = await startedCapture();
  await sleep(20);
  instances[0].fail('network');
  await sleep(30);
  assert.equal(instances.length, 1, 'a blocked service is not retried');
  const take = await hold(capture);
  assert.equal(take.error, 'network');
  assert.equal(take.transcript, '');
});

test('silence on its own is not an error', async () => {
  const capture = await startedCapture();
  await sleep(20);
  instances[0].fail('no-speech');
  await sleep(30);
  const take = await hold(capture);
  assert.equal(take.error, null);
});

test('stops retrying after a handful of restarts', async () => {
  const capture = await startedCapture();
  for (let i = 0; i < 14; i++) {
    await sleep(12);
    instances.at(-1).endBySilence();
  }
  await sleep(20);
  assert.ok(instances.length <= 12, `started ${instances.length} times`);
  await capture.stop();
});

test('a new try starts clean', async () => {
  const capture = await startedCapture();
  await sleep(20);
  instances[0].say('first try');
  await hold(capture);
  capture.start({ maxSeconds: 30 });
  await sleep(20);
  instances.at(-1).say('second try');
  const take = await hold(capture);
  assert.equal(take.transcript, 'second try');
});

test('explains each way recognition can fail in plain words', () => {
  assert.match(recognitionProblem('not-allowed'), /blocked/);
  assert.match(recognitionProblem('service-not-allowed'), /blocked/);
  assert.match(recognitionProblem('network'), /internet/);
  assert.match(recognitionProblem('audio-capture'), /microphone/i);
  assert.match(recognitionProblem('something-new'), /unexpectedly/);
  assert.equal(recognitionProblem(null), null);
});

// Where the weight of the voice fell now counts: a word with the right sounds but the weight on the wrong beat is not
// a pass, the page says which beat it fell on, and a sentence shows which words to push and which to keep quick.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

const memory = new Map();
globalThis.localStorage = {
  getItem: (key) => (memory.has(key) ? memory.get(key) : null),
  setItem: (key, value) => memory.set(key, String(value)),
  removeItem: (key) => memory.delete(key),
};
globalThis.window ??= {};

const { Runner } = await import('../public/js/runner.js');
const { feedbackHtml } = await import('../public/js/sessionview.js');
const { sayDrill } = await import('../public/js/plan.js');
const { measure } = await import('../public/js/stress.js');

const shared = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'shared');
const load = (name) => JSON.parse(readFileSync(path.join(shared, `${name}.json`), 'utf8'));
const content = { lessons: load('lessons'), vocab: load('vocab'), words: load('words'), sounds: load('sounds') };
const word = content.words.find((w) => w.respelling.split('-').length >= 3 && /[A-Z]/.test(w.respelling));

const azure = (target, accuracy = 95) => ({
  recognized: target,
  accuracy,
  completeness: 100,
  words: target.split(' ').map((w) => ({ word: w, accuracy, error: 'None', phonemes: [] })),
  prosody: null,
});

function tryOn(index, attempt) {
  const runner = new Runner([sayDrill(word)], { content });
  runner.start();
  runner.next();
  for (let i = 0; i < index; i++) {
    runner.receive({ transcript: word.word, azure: azure(word.word) });
    runner.next();
  }
  runner.receive({ transcript: runner.rep.target, ...attempt });
  return runner;
}

const beatCount = word.respelling.split('-').length;
const stressedAt = word.respelling.split('-').findIndex((part) => part === part.toUpperCase() && /[A-Z]/.test(part)) + 1;
const stress = (verdict, extra = {}) => ({
  verdict,
  beatsHeard: beatCount,
  beatsExpected: beatCount,
  expectedStress: stressedAt,
  weights: Array.from({ length: beatCount }, (_, i) => (i + 1 === stressedAt ? 1 : 0.3)),
  ...extra,
});
const app = (runner) => ({ runner, status: { soundCheck: true, cleanup: false }, holdNote: '' });

test('right sounds with the weight on the right beat pass, and the page says so', () => {
  const runner = tryOn(0, { azure: azure(word.word), stress: stress('right') });
  assert.equal(runner.repDone, true);
  const html = feedbackHtml(app(runner));
  assert.match(html, /weight is on the right beat/);
  assert.match(html, /class="stress-strip"/);
});

test('right sounds with the weight on the wrong beat do not pass, and the page names the beat it fell on', () => {
  const runner = tryOn(0, { azure: azure(word.word), stress: stress('wrong', { heard: 1 }) });
  assert.equal(runner.repDone, false);
  assert.equal(runner.misses, 1);
  const html = feedbackHtml(app(runner));
  assert.match(html, /weight fell on/);
  assert.match(html, /It belongs on/);
});

test('every beat the same weight does not pass either, and after two misses the answer is shown instead of blocking', () => {
  const runner = tryOn(0, { azure: azure(word.word), stress: stress('flat') });
  assert.equal(runner.repDone, false);
  assert.match(feedbackHtml(app(runner)), /same weight/);
  runner.receive({ transcript: word.word, azure: azure(word.word), stress: stress('flat') });
  assert.equal(runner.revealed, true);
  assert.equal(runner.canAdvance, true);
  assert.match(feedbackHtml(app(runner)), /Let(&#39;|')s move on/);
});

test('when the weight could not be measured the word still passes on its sounds, with a note', () => {
  const unclear = tryOn(0, { azure: azure(word.word), stress: stress('unclear') });
  assert.equal(unclear.repDone, true);
  assert.match(feedbackHtml(app(unclear)), /couldn't measure the weight/);
  const missing = tryOn(0, { azure: azure(word.word), stress: null });
  assert.equal(missing.repDone, true);
  assert.match(feedbackHtml(missing && app(missing)), /couldn't measure the weight/);
});

test('a sentence shows which words to push and which to keep quick, with the rhythm advice', () => {
  const sentence = word.sentence;
  const words = sentence.split(' ');
  const emphasis = words.map((w, id) => ({ id, word: w, weight: 0.5, role: id === 1 ? 'push' : id === 2 ? 'quick' : 'fine' }));
  const runner = tryOn(1, { azure: { ...azure(sentence), prosody: { score: 80, monotone: false, unexpectedBreaks: [], missingBreaks: [] } }, emphasis });
  const html = feedbackHtml(app(runner));
  assert.match(html, /class="w-push"/);
  assert.match(html, /class="w-quick"/);
  assert.match(html, /Say these louder and a little longer/);
  assert.match(html, /Small words go soft and fast/);
  assert.match(html, /Rhythm/);
});

test('a sentence with no clear emphasis still shows the rhythm card, with an honest line', () => {
  const sentence = word.sentence;
  const runner = tryOn(1, { azure: { ...azure(sentence), prosody: { score: 80, monotone: false, unexpectedBreaks: [], missingBreaks: [] } }, emphasis: null });
  assert.match(feedbackHtml(app(runner)), /couldn't tell which word stood out/);
});

test('the single word card never shows the sentence card', () => {
  const runner = tryOn(0, { azure: { ...azure(word.word), prosody: { score: 80, monotone: false, unexpectedBreaks: [], missingBreaks: [] } }, stress: stress('right') });
  assert.doesNotMatch(feedbackHtml(app(runner)), /class="rhythm"/);
});

test('measure never throws, and returns nothing without audio, timings or a sentence', () => {
  assert.deepEqual(measure(null, azure('hi'), { focus: 'hi' }), { stress: null, emphasis: null });
  assert.deepEqual(measure(new Float32Array(100), null, { focus: 'hi' }), { stress: null, emphasis: null });
  assert.deepEqual(measure(new Float32Array(16000), azure('hi there now'), { focus: 'hi', respelling: 'HI', sentence: true }), { stress: null, emphasis: null });
});

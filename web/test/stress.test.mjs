import test from 'node:test';
import assert from 'node:assert/strict';
import { checkStress, emphasis, timedWords, SMALL_WORDS } from '../public/js/stress.js';

const RATE = 16000;

/** Voice-like audio: for each [seconds, amplitude, hz] part, a tone. Amplitude 0 is silence. */
function voice(parts) {
  const total = parts.reduce((sum, [seconds]) => sum + seconds, 0);
  const out = new Float32Array(Math.round(total * RATE));
  let at = 0;
  for (const [seconds, amplitude, hz = 160] of parts) {
    const n = Math.round(seconds * RATE);
    for (let i = 0; i < n; i++) {
      // A soft rise and fall, so each part is one clean beat.
      const edge = Math.min(1, i / (0.03 * RATE), (n - i) / (0.03 * RATE));
      const t = i / RATE;
      out[at + i] = amplitude * edge * (Math.sin(2 * Math.PI * hz * t) + 0.4 * Math.sin(2 * Math.PI * 2 * hz * t)) * 0.7;
    }
    at += n;
  }
  return out;
}

/** Pads a word with silence either side, so it has a place in a longer recording. */
const placed = (word, before = 0.5) => ({ samples: voice([[before, 0], ...word, [0.4, 0]]), start: before });
const lengthOf = (word) => word.reduce((sum, [seconds]) => sum + seconds, 0);

const LOUD_THEN_SOFT = [[0.22, 0.4, 190], [0.08, 0.01], [0.25, 0.09, 150]];
const SOFT_THEN_LOUD = [[0.2, 0.09, 150], [0.08, 0.01], [0.27, 0.4, 190]];
const THREE_BEATS = [[0.2, 0.4, 190], [0.08, 0.01], [0.2, 0.08, 150], [0.08, 0.01], [0.2, 0.08, 150]];
const EVEN = [[0.22, 0.25, 170], [0.08, 0.01], [0.22, 0.25, 170]];

test('the weight on the first beat is right for a word that stresses its first beat', () => {
  const { samples, start } = placed(LOUD_THEN_SOFT);
  assert.equal(checkStress(samples, start, lengthOf(LOUD_THEN_SOFT), 'KOL-eeg').verdict, 'right');
});

test('weight on the wrong beat is named, with the beat it fell on', () => {
  const { samples, start } = placed(THREE_BEATS);
  const duration = lengthOf(THREE_BEATS);
  assert.equal(checkStress(samples, start, duration, 'KOL-ee-uh').verdict, 'right');
  const wrong = checkStress(samples, start, duration, 'kol-ee-UH');
  assert.equal(wrong.verdict, 'wrong');
  assert.equal(wrong.heard, 1, 'it says which beat the weight really fell on');
  assert.equal(wrong.expectedStress, 3);
});

test('the weight on the last beat is right when that is the stressed one', () => {
  const { samples, start } = placed(SOFT_THEN_LOUD);
  const result = checkStress(samples, start, lengthOf(SOFT_THEN_LOUD), 'kol-EEG');
  assert.equal(result.verdict, 'right');
  assert.equal(result.weights.length, 2);
  assert.ok(result.weights[1] > result.weights[0], 'the bars follow the voice');
});

test('beats of equal weight are called flat', () => {
  const { samples, start } = placed(EVEN);
  assert.equal(checkStress(samples, start, lengthOf(EVEN), 'KOL-eeg').verdict, 'flat');
});

test('one-beat words, words with no marked beat, silence and too-short slices are not judged', () => {
  const { samples, start } = placed(LOUD_THEN_SOFT);
  const duration = lengthOf(LOUD_THEN_SOFT);
  assert.equal(checkStress(samples, start, duration, 'kat'), null);
  assert.equal(checkStress(samples, start, duration, 'kol-eeg'), null);
  assert.equal(checkStress(new Float32Array(RATE), 0, 1, 'KOL-eeg'), null);
  assert.equal(checkStress(samples, start, 0.1, 'KOL-eeg'), null);
  assert.equal(checkStress(null, start, duration, 'KOL-eeg'), null);
});

/** A sentence from [word, amplitude] pairs, with the position of each word. */
function sentence(items) {
  const parts = [[0.3, 0]];
  const words = [];
  let at = 0.3;
  for (const [word, amplitude, hz = 160] of items) {
    parts.push([0.32, amplitude, hz], [0.08, 0]);
    words.push({ word, start: at, duration: 0.32 });
    at += 0.4;
  }
  parts.push([0.3, 0]);
  return { samples: voice(parts), words };
}

test('a flat content word is called out to push, and a small word said too strongly is called out to go quick', () => {
  const { samples, words } = sentence([['I', 0.1], ['need', 0.04], ['the', 0.45], ['report', 0.45], ['today', 0.12]]);
  const result = emphasis(samples, words);
  const role = (word) => result.find((r) => r.word === word).role;
  assert.equal(role('need'), 'push');
  assert.equal(role('the'), 'quick');
  assert.equal(role('report'), 'fine');
});

test('at most three words are called out to push', () => {
  const { samples, words } = sentence([['report', 0.5], ['sales', 0.03], ['budget', 0.03], ['launch', 0.03], ['plan', 0.03], ['team', 0.03]]);
  const pushes = emphasis(samples, words).filter((r) => r.role === 'push');
  assert.equal(pushes.length, 3);
});

test('a sentence said with even weight, or with too few words, says nothing', () => {
  const even = sentence([['tell', 0.2], ['them', 0.2], ['about', 0.2], ['sales', 0.2]]);
  assert.equal(emphasis(even.samples, even.words), null);
  const few = sentence([['hello', 0.4], ['there', 0.05]]);
  assert.equal(emphasis(few.samples, few.words), null);
  assert.equal(emphasis(null, few.words), null);
});

test('timedWords keeps only words the sound check placed in the recording', () => {
  const azure = {
    words: [
      { word: 'a', start: 0.1, duration: 0.2 },
      { word: 'b' },
      { word: 'c', start: 0.5, duration: 0.2, error: 'Omission' },
    ],
  };
  assert.deepEqual(timedWords(azure).map((w) => w.word), ['a']);
  assert.deepEqual(timedWords(null), []);
  assert.ok(SMALL_WORDS.has('the') && !SMALL_WORDS.has('report'));
});

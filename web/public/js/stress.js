// Where the weight of a voice fell: on which beat of a word, and on which words of a sentence. Ported from the Mac
// app's StressAnalyzer and EmphasisAnalyzer, with the same numbers, so both apps give the same advice.
//
// The sound check only says the right sounds came out. This looks at how the recording was *said*: loudness and
// pitch, frame by frame. It runs in the browser on the recording, and nothing leaves the page.

import { RATE, FRAME, FRAME_SECONDS, pitchTrack } from './delivery.js';
import { syllables } from './coach.js';

/** Loudness of each 20 ms frame in dB, and the loudest of them. */
function levels(samples, count) {
  const level = new Array(count);
  for (let i = 0; i < count; i++) {
    let sum = 0;
    for (let j = i * FRAME; j < (i + 1) * FRAME; j++) sum += samples[j] * samples[j];
    level[i] = 10 * Math.log10(Math.max(sum / FRAME, 1e-12));
  }
  return level;
}

/** Pitch of each voiced frame in semitones from the median. Null where there is no pitch, or too little to trust. */
function semitonesOf(samples, count, voiced) {
  const pitch = pitchTrack(samples, count, voiced);
  const hz = pitch.filter((p) => p != null).sort((a, b) => a - b);
  const out = new Array(count).fill(null);
  if (hz.length >= 6) {
    const median = hz[Math.floor(hz.length / 2)];
    for (let i = 0; i < count; i++) if (pitch[i] != null) out[i] = 12 * Math.log2(pitch[i] / median);
  }
  return out;
}

// ---- Stress inside one word -------------------------------------------------------------------------------------

/** Local maxima at least 100 ms apart that rise 3 dB or more above the dips beside them. */
function beatsIn(smooth, from, to) {
  const found = [];
  const minGap = Math.floor(0.1 / FRAME_SECONDS);
  for (let i = Math.max(from, 1); i < Math.min(to, smooth.length - 1); i++) {
    if (!(smooth[i] >= smooth[i - 1] && smooth[i] > smooth[i + 1])) continue;
    // Lowest point before a higher one on each side.
    let left = smooth[i];
    let j = i - 1;
    while (j >= from && smooth[j] <= smooth[i]) {
      left = Math.min(left, smooth[j]);
      j--;
    }
    if (j < from) left = Math.min(...smooth.slice(from, i + 1));
    let right = smooth[i];
    let k = i + 1;
    while (k <= to && smooth[k] <= smooth[i]) {
      right = Math.min(right, smooth[k]);
      k++;
    }
    if (k > to) right = Math.min(...smooth.slice(i, to + 1));
    if (smooth[i] - Math.max(left, right) >= 3) found.push({ index: i, level: smooth[i] });
  }
  // Peaks too close together are one beat: keep the stronger.
  const kept = [];
  for (const beat of found) {
    const last = kept[kept.length - 1];
    if (last && beat.index - last.index < minGap) {
      if (beat.level > last.level) kept[kept.length - 1] = beat;
    } else kept.push(beat);
  }
  return kept;
}

const scaled = (weights) => {
  const low = Math.min(...weights);
  const high = Math.max(...weights);
  return high > low ? weights.map((w) => 0.25 + (0.75 * (w - low)) / (high - low)) : weights.map(() => 0.5);
};

/** The analysis on the samples of one word. `expected` beats, the one at `stressed` (from 0) should carry the weight. */
export function analyzeWord(slice, expected, stressed) {
  const count = Math.floor(slice.length / FRAME);
  if (count < 12) return null;
  const level = levels(slice, count);
  const peak = Math.max(...level);
  if (peak <= -50) return null;
  const voiced = level.map((l) => l > peak - 28);
  const first = voiced.indexOf(true);
  const last = voiced.lastIndexOf(true);
  if (first < 0 || last - first < 10) return null;

  // A light smoothing so one noisy frame isn't a beat.
  const smooth = level.slice();
  for (let i = 1; i < count - 1; i++) smooth[i] = (level[i - 1] + 2 * level[i] + level[i + 1]) / 4;
  const semitones = semitonesOf(slice, count, voiced);

  const peaks = beatsIn(smooth, first, last).sort((a, b) => a.index - b.index);
  if (!peaks.length) return { verdict: 'unclear', beatsHeard: 0, beatsExpected: expected, expectedStress: stressed + 1, weights: [] };

  // Weight of a beat: mostly how loud it is, plus how high the voice goes on it.
  const weights = peaks.map((beat) => {
    let top = null;
    for (let k = Math.max(first, beat.index - 3); k <= Math.min(last, beat.index + 3); k++) {
      if (semitones[k] != null && (top == null || semitones[k] > top)) top = semitones[k];
    }
    return 2 * (beat.level - peak) + 1.2 * (top ?? 0);
  });
  const ordered = weights.map((w, i) => [i, w]).sort((a, b) => b[1] - a[1]);
  const [topIndex, topWeight] = ordered[0];
  const margin = ordered.length > 1 ? topWeight - ordered[1][1] : 10;

  // Where in the word the weight fell, compared with where the stressed beat should be.
  const span = Math.max(last - first, 1);
  const position = (peaks[topIndex].index - first) / span;
  const sizes = new Array(expected).fill(1);
  sizes[stressed] = 1.6;
  sizes[expected - 1] *= 1.2;
  const total = sizes.reduce((a, b) => a + b, 0);
  const centres = [];
  let before = 0;
  for (const size of sizes) {
    centres.push((before + size / 2) / total);
    before += size;
  }
  const width = 1 / expected;
  const distance = Math.abs(position - centres[stressed]) / width;
  let nearest = stressed;
  for (let i = 0; i < centres.length; i++) if (Math.abs(centres[i] - position) < Math.abs(centres[nearest] - position)) nearest = i;

  const result = { beatsHeard: peaks.length, beatsExpected: expected, expectedStress: stressed + 1, weights: scaled(weights) };
  if (peaks.length === expected && margin < 1.0) return { ...result, verdict: 'flat' };
  if (distance <= 0.85) return { ...result, verdict: 'right' };
  if (distance >= 1.4 && nearest !== stressed) return { ...result, verdict: 'wrong', heard: nearest + 1 };
  return { ...result, verdict: 'unclear' };
}

/**
 * Measures one word inside a recording. `start` and `duration` (seconds) are where the sound check found the word;
 * `respelling` is the word's beats ("par-TIK-yuh-ler-lee"). Null when the word has one beat or can't be measured.
 */
export function checkStress(samples, start, duration, respelling) {
  const beats = syllables(respelling || '');
  const stressed = beats.findIndex((b) => b.stressed);
  if (beats.length < 2 || stressed < 0 || !samples) return null;
  // The recogniser's timing can be a little off either side, so take a margin.
  const from = Math.max(0, Math.floor((start - 0.06) * RATE));
  const to = Math.min(samples.length, Math.floor((start + duration + 0.08) * RATE));
  if (to - from <= FRAME * 12) return null;
  return analyzeWord(samples.subarray(from, to), beats.length, stressed);
}

// ---- Emphasis across a sentence ---------------------------------------------------------------------------------

/** Small words that are normally said quick and soft in English. Everything else should carry the weight. */
export const SMALL_WORDS = new Set(
  ('a an the to of on in at by for from with into about as and or but so if than that this these those it its is am are ' +
    'was were be been being do does did have has had will would can could should shall may might must not no i me my we us our you ' +
    "your he him his she her they them their there here let's let just then also some any all more very").split(' '),
);
const PUSH_LIMIT = 3; // at most this many words are called out, so the advice stays easy to act on
const PUSH_BELOW = 0.35; // below this share of the sentence's range a content word is called flat
const QUICK_ABOVE = 0.65; // above this share a small word is called too strong
const MINIMUM_RANGE = 8.0; // below this spread the words all sound alike, so nothing is called out
const PUSH_GAP = 6.0; // a pushed word must sit this far under the loudest, and a quick word this close to it

/**
 * Which words of a sentence were stressed. `words` are [{ word, start, duration }] in seconds, from the sound check.
 * Returns [{ id, word, weight, role }] with role push (flat, should be louder), quick (small word pushed too hard)
 * or fine. Null when there is too little to judge.
 */
export function emphasis(samples, words) {
  if (!samples || !words || words.length < 3) return null;
  const count = Math.floor(samples.length / FRAME);
  if (count <= 25) return null;
  const level = levels(samples, count);
  const peak = Math.max(...level);
  if (peak <= -50) return null;
  const voiced = level.map((l) => l > peak - 28);
  const semitones = semitonesOf(samples, count, voiced);

  const raw = words.map((word) => {
    const from = Math.max(0, Math.floor((word.start * RATE) / FRAME) - 1);
    const to = Math.min(count, Math.floor(((word.start + word.duration) * RATE) / FRAME) + 2);
    if (from >= to) return null;
    const frames = [];
    for (let i = from; i < to; i++) if (voiced[i]) frames.push(i);
    if (frames.length < 3) return null;
    const loudness = frames.reduce((sum, i) => sum + level[i], 0) / frames.length - peak;
    const high = frames.map((i) => semitones[i]).filter((v) => v != null).sort((a, b) => a - b);
    const top = high.length ? high[Math.floor((high.length - 1) * 0.9)] : 0;
    return 2 * loudness + 1.2 * top;
  });
  const measured = raw.map((value, index) => [index, value]).filter(([, value]) => value != null);
  if (measured.length < 3) return null;
  const low = Math.min(...measured.map(([, v]) => v));
  const high = Math.max(...measured.map(([, v]) => v));
  if (high - low < MINIMUM_RANGE) return null;

  const rated = measured.map(([index, value]) => {
    const weight = (value - low) / (high - low);
    const word = words[index].word;
    const key = word.toLowerCase().replace(/[^\p{L}'\u2019]/gu, '');
    const gap = high - value;
    let role = 'fine';
    if (!SMALL_WORDS.has(key) && weight <= PUSH_BELOW && gap >= PUSH_GAP) role = 'push';
    else if (SMALL_WORDS.has(key) && weight >= QUICK_ABOVE && gap < PUSH_GAP) role = 'quick';
    return { id: index, word, weight, role };
  });
  // Keep only the flattest few content words as "push". The rest become fine.
  const keep = new Set(rated.filter((r) => r.role === 'push').sort((a, b) => a.weight - b.weight).slice(0, PUSH_LIMIT).map((r) => r.id));
  return rated.map((r) => (r.role === 'push' && !keep.has(r.id) ? { ...r, role: 'fine' } : r));
}

/** The sound check's words that carry a position in the recording, as the analyzers want them. */
export const timedWords = (azure) =>
  (azure?.words || []).filter((w) => typeof w.start === 'number' && typeof w.duration === 'number' && w.error !== 'Omission');

/**
 * Everything the page measures on one try of a pronunciation drill, from the recording and the sound check's answer:
 * the weight inside the word, and (for a sentence) which words stood out. Either is null when it can't be measured.
 * Never throws: a failure here must not stop the try being judged.
 */
export function measure(samples, azure, { focus, respelling, sentence = false } = {}) {
  const none = { stress: null, emphasis: null };
  if (!samples || !azure) return none;
  try {
    const want = String(focus || '').toLowerCase().replace(/[^\p{L}\p{N}']/gu, '');
    const hit = timedWords(azure).find((w) => w.word.toLowerCase().replace(/[^\p{L}\p{N}']/gu, '') === want);
    return {
      stress: hit ? checkStress(samples, hit.start, hit.duration, respelling) : null,
      emphasis: sentence ? emphasis(samples, timedWords(azure)) : null,
    };
  } catch {
    return none;
  }
}

import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { Session, MISSES_BEFORE_ANSWER } from '../public/js/session.js';
import { tokens, fillersIn, insights, judgeScored, findWord } from '../public/js/coach.js';

const read = (name) => JSON.parse(readFileSync(new URL(`../../shared/${name}`, import.meta.url), 'utf8'));
const words = read('words.json');
const sounds = read('sounds.json');

const scoredResult = (word, accuracy, phonemes = [], extra = {}) => ({
  recognized: word,
  accuracy,
  completeness: 100,
  words: [{ word, accuracy, error: 'None', phonemes }],
  prosody: null,
  ...extra,
});

test('shared content has what the app needs', () => {
  assert.ok(words.length >= 40);
  for (const w of words) assert.ok(w.word && w.respelling && w.tip && w.sentence, w.word);
  assert.ok(sounds.th && sounds.th.how);
});

test('tokens ignores punctuation and case', () => {
  assert.deepEqual(tokens('Don\u2019t stop, Wednesday!'), ["don't", 'stop', 'wednesday']);
});

test('judging: 75 passes, low scores and mispronunciations do not', () => {
  assert.equal(judgeScored({ accuracy: 88, error: 'None' }), 'clear');
  assert.equal(judgeScored({ accuracy: 75, error: 'None' }), 'clear');
  assert.equal(judgeScored({ accuracy: 70, error: 'None' }), 'unsure');
  assert.equal(judgeScored({ accuracy: 80, error: 'Mispronunciation' }), 'wrong');
  assert.equal(judgeScored(null), 'wrong');
});

test('insights names the worst sounds first, at most two', () => {
  const detail = { phonemes: [{ phoneme: 'w', accuracy: 40 }, { phoneme: 'eh', accuracy: 80 }, { phoneme: 'n', accuracy: 100 }, { phoneme: 'th', accuracy: 10 }] };
  const found = insights(detail, sounds);
  assert.equal(found.length, 2);
  assert.equal(found[0].level, 'missing');
  assert.match(found[0].sound, /th/);
  assert.equal(found[0].place, 'near the end of the word');
});

test('fillers: finds the English ones and leaves a plain "like" alone', () => {
  assert.deepEqual(fillersIn('Um, I actually like pizza, you know, like, a lot').map((f) => f.word), ['um', 'actually', 'you know', 'like']);
});

test('a word is clear on the first good try', () => {
  const session = new Session([words[0]], { sounds, scored: true, talk: false });
  const feedback = session.submit({ azure: scoredResult('particularly', 91), transcript: 'particularly' });
  assert.equal(feedback.outcome, 'clear');
  assert.equal(feedback.score, 91);
  assert.equal(feedback.canContinue, true);
  assert.equal(feedback.canImprove, true);
});

test('two misses reveal the answer and the drill fails', () => {
  const session = new Session([words[0]], { sounds, scored: true, talk: false });
  const bad = { azure: scoredResult('particularly', 40, [{ phoneme: 'th', accuracy: 10 }]), transcript: 'x' };
  const first = session.submit(bad);
  assert.equal(first.reveal, false);
  assert.equal(first.canContinue, false);
  const second = session.submit(bad);
  assert.equal(second.tries, MISSES_BEFORE_ANSWER);
  assert.equal(second.reveal, true);
  session.advance(); // now the sentence
  session.submit({ azure: scoredResult('particularly', 90), transcript: '' });
  session.advance();
  assert.equal(session.finished, true);
  const summary = session.summary();
  assert.equal(summary.passed, 0);
  assert.equal(summary.failed.length, 1);
});

test('a different word is reported as what was heard, never the same word twice', () => {
  const session = new Session([words.find((w) => w.word === 'wednesday')], { sounds, scored: true, talk: false });
  const omitted = (recognized) => ({ recognized, accuracy: 0, completeness: 0, prosody: null, words: [{ word: 'wednesday', accuracy: 0, error: 'Omission', phonemes: [] }] });

  const other = session.submit({ azure: omitted('Analysis.'), transcript: 'analysis' });
  assert.equal(other.outcome, 'wrong');
  assert.equal(other.heard, 'analysis');
  assert.equal(other.unheard, false);

  const same = session.submit({ azure: omitted('.'), transcript: 'wednesday' });
  assert.equal(same.heard, '');
  assert.equal(same.unheard, true);
});

test('without a sound check the browser transcript decides', () => {
  const session = new Session([words[0]], { sounds, scored: false, talk: false });
  assert.equal(session.submit({ transcript: 'particularly' }).outcome, 'clear');
  session.advance();
  const miss = session.submit({ transcript: 'something else entirely' });
  assert.equal(miss.outcome, 'wrong');
  assert.equal(miss.heard, 'something else entirely');
  assert.equal(session.submit({ transcript: '' }).unheard, true);
});

test('a too-short recording is not counted as a try', () => {
  const session = new Session([words[0]], { sounds, talk: false });
  const feedback = session.submit({ tooShort: true });
  assert.equal(feedback.outcome, 'short');
  assert.equal(session.repState.tries, 0);
});

test('sentence step adds rhythm advice from the prosody scores', () => {
  const session = new Session([words[0]], { sounds, scored: true, talk: false });
  session.submit({ azure: scoredResult('particularly', 90), transcript: 'particularly' });
  session.advance();
  const feedback = session.submit({
    azure: scoredResult('particularly', 92, [], { prosody: { score: 70, monotone: true, unexpectedBreaks: [], missingBreaks: [] } }),
    transcript: '',
  });
  assert.equal(feedback.rhythm.score, 70);
  assert.match(feedback.rhythm.advice[0], /pitch stayed flat/);
});

test('the talk drill passes with few fillers and fails with many', () => {
  const clean = 'Yesterday I reviewed the roadmap with the design team and we agreed to ship the new onboarding flow next week after one more round of testing';
  const messy = 'Um so basically I actually reviewed the roadmap and you know we kind of agreed to ship it, like, next week after some more testing and stuff';
  const session = new Session([], { sounds, talk: true });
  assert.equal(session.drill.kind, 'talk');
  assert.equal(session.submit({ transcript: 'too few words' }).outcome, 'short');
  assert.equal(session.submit({ transcript: messy }).outcome, 'wrong');
  const good = session.submit({ transcript: clean });
  assert.equal(good.outcome, 'clear');
  assert.equal(good.count, 0);
});

test('findWord ignores omitted words', () => {
  assert.equal(findWord({ words: [{ word: 'hi', error: 'Omission' }] }, 'hi'), null);
});

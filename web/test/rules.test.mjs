// Tests for the session rules: the runner, the daily plan, the progress numbers and the text matching.
// They import the same modules the browser runs, so a rule can't drift between what is tested and what ships.

import { test } from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import path from 'node:path';

import { Runner, MISSES_BEFORE_ANSWER } from '../public/js/runner.js';
import { dailyDrills, practiceList, sessionOffer, fixDrill, vocabDrill, sayDrill, fillerDrill, deliveryDrill, dayKey } from '../public/js/plan.js';
import { perDay, topFillers, streak } from '../public/js/stats.js';
import { parseTranscript, SAMPLE_TRANSCRIPT } from '../public/js/store.js';
import { matches, missedWords, fillersIn, PASS_MARK, vocabJudge } from '../public/js/coach.js';

const shared = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'shared');
const load = (name) => JSON.parse(readFileSync(path.join(shared, `${name}.json`), 'utf8'));
const content = { lessons: load('lessons'), vocab: load('vocab'), words: load('words'), sounds: load('sounds') };

const lessonKey = Object.keys(content.lessons)[0];
const lesson = content.lessons[lessonKey];

/** A runner already on the first try of one drill. */
function onFirstTry(drill) {
  const runner = new Runner([drill], { content });
  runner.start();
  runner.next(); // lesson -> first try
  return runner;
}

// ---- Matching what was said ------------------------------------------------------------------------------------

test('matches accepts the corrected phrase and ignores case and punctuation', () => {
  assert.equal(matches('ravi and i are handling it', 'Ravi and I are handling it.'), true);
});

test('matches rejects the original mistake and an unrelated sentence', () => {
  assert.equal(matches('Ravi and me is handling it', 'Ravi and I are handling it.'), false);
  assert.equal(matches('the weather is lovely today in the city', 'Ravi and I are handling it.'), false);
  assert.equal(matches('', 'Ravi and I are handling it.'), false);
});

test('missedWords points at the words that changed', () => {
  const missed = missedWords('Ravi and me is handling it', 'Ravi and I are handling it.');
  assert.deepEqual([...missed].sort(), [2, 3]);
});

test('fillersIn finds single and two word fillers', () => {
  const words = fillersIn('Um so basically you know it works').map((f) => f.word);
  assert.deepEqual(words, ['um', 'basically', 'you know']);
});

// ---- The runner: grammar drills --------------------------------------------------------------------------------

test('a correct grammar try passes the try and opens Next', () => {
  const runner = onFirstTry(fixDrill(content, lessonKey));
  assert.equal(runner.canAdvance, false, 'Next stays shut before any try');
  runner.receive({ transcript: lesson.examples[0].right });
  assert.equal(runner.repDone, true);
  assert.equal(runner.canAdvance, true);
});

test('two misses reveal the answer and open Next, and one miss does not', () => {
  const runner = onFirstTry(fixDrill(content, lessonKey));
  runner.receive({ transcript: lesson.examples[0].wrong });
  assert.equal(runner.revealed, false);
  assert.equal(runner.canAdvance, false);
  assert.equal(runner.needsRetry, true);
  runner.tryAgain();
  runner.receive({ transcript: lesson.examples[0].wrong });
  assert.equal(MISSES_BEFORE_ANSWER, 2);
  assert.equal(runner.revealed, true);
  assert.equal(runner.canAdvance, true);
});

test('an empty try is not counted as a miss', () => {
  const runner = onFirstTry(fixDrill(content, lessonKey));
  runner.receive({ transcript: '' });
  assert.equal(runner.feedback.type, 'nothing');
  assert.equal(runner.misses, 0);
});

test('a drill passes when at least 75% of its tries are right', () => {
  const drill = fixDrill(content, lessonKey);
  const runner = new Runner([drill], { content });
  runner.start();
  runner.next();
  const targets = runner.reps.map((rep) => rep.target);
  for (const target of targets) {
    runner.receive({ transcript: target });
    runner.next();
  }
  assert.equal(runner.passed.has(drill.id), true);
  assert.deepEqual(runner.score[drill.id], { right: targets.length, of: targets.length });
});

test('answers that are never right leave the drill unpassed', () => {
  const drill = fixDrill(content, lessonKey);
  const runner = new Runner([drill], { content });
  runner.start();
  runner.next();
  while (runner.phase.type === 'rep') {
    runner.receive({ transcript: 'nothing useful here' });
    runner.receive({ transcript: 'still nothing useful' });
    runner.next();
  }
  assert.equal(runner.passed.has(drill.id), false);
});

test('a session walks overview, drills, then summary and reports it', () => {
  const events = [];
  const drills = [fixDrill(content, lessonKey), fillerDrill('basically')];
  const runner = new Runner(drills, { content, onEvent: (e) => events.push(e.type) });
  assert.equal(runner.step.type, 'overview');
  runner.start();
  runner.skip();
  assert.equal(runner.step.index, 1);
  runner.skip();
  assert.equal(runner.step.type, 'summary');
  assert.equal(events[0], 'started');
  assert.equal(events.at(-1), 'summary');
});

// ---- The runner: filler, vocab, pronunciation, delivery -------------------------------------------------------

test('a filler talk counts the chosen word and passes either way', () => {
  const runner = onFirstTry(fillerDrill('basically'));
  runner.receive({ transcript: 'So basically I think we basically agree and um yes' });
  assert.equal(runner.feedback.type, 'filler');
  assert.equal(runner.feedback.count, 2);
  assert.equal(runner.repDone, true);
});

test('vocab: keeping the plain word is a miss, a sharper word is a swap', () => {
  const entry = content.vocab.find((v) => v.word === 'good');
  const target = entry.clozes[0];
  assert.equal(vocabJudge(target, entry, target).kind, 'missed');
  assert.equal(vocabJudge(target.replace(/good/i, entry.swaps[0].word), entry, target).kind, 'swapped');
});

test('pronunciation without a sound check passes only when the word is in the transcript', () => {
  const word = content.words[0];
  const runner = onFirstTry(sayDrill(word));
  runner.receive({ transcript: 'something else entirely' });
  assert.equal(runner.repDone, false);
  runner.tryAgain();
  runner.receive({ transcript: word.word });
  assert.equal(runner.repDone, true);
});

test('delivery with too little speech asks again and is not a pass', () => {
  const runner = onFirstTry(deliveryDrill());
  runner.receive({ transcript: 'hi', delivery: { span: 2 } });
  assert.equal(runner.feedback.type, 'tooShort');
  assert.equal(runner.repDone, false);
});

// ---- The daily plan --------------------------------------------------------------------------------------------

test('the daily plan is the same all day, has no repeats and is long enough to be worth doing', () => {
  const morning = new Date(2026, 10, 29, 8);
  const night = new Date(2026, 10, 29, 22);
  const a = dailyDrills(content, ['lead', 'fillers'], morning);
  const b = dailyDrills(content, ['lead', 'fillers'], night);
  assert.deepEqual(a.map((d) => d.id), b.map((d) => d.id));
  assert.equal(new Set(a.map((d) => d.id)).size, a.length);
  assert.ok(a.length >= 4);
});

test('goals shape the plan: fillers bring a filler drill, mistakes bring grammar', () => {
  const date = new Date(2026, 10, 29, 12);
  assert.ok(dailyDrills(content, ['fillers'], date).some((d) => d.type === 'filler'));
  assert.ok(dailyDrills(content, ['accuracy'], date).some((d) => d.type === 'fix'));
});

test('the practice list offers every lesson and some words and vocabulary', () => {
  const list = practiceList(content);
  const ids = list.map((d) => d.id);
  for (const key of Object.keys(content.lessons)) assert.ok(ids.includes(`fix-${key}`));
  assert.ok(list.some((d) => d.type === 'say'));
  assert.ok(list.some((d) => d.type === 'vocab'));
  assert.equal(new Set(ids).size, ids.length);
  assert.ok(vocabDrill(content.vocab[0]).id.startsWith('vocab-'));
});

test('the start button follows what the speaker already did today', () => {
  const all = [{ id: 'a', title: 'A' }, { id: 'b', title: 'B' }, { id: 'c', title: 'C' }];
  assert.equal(sessionOffer(all, { started: false, finished: false, passed: [] }).kind, 'start');
  assert.equal(sessionOffer(all, { started: true, finished: false, passed: ['a'] }).kind, 'resume');
  const retry = sessionOffer(all, { started: true, finished: true, passed: ['a'] });
  assert.equal(retry.kind, 'retry');
  assert.deepEqual(retry.drills.map((d) => d.id), ['b', 'c']);
  assert.equal(sessionOffer(all, { started: true, finished: true, passed: ['a', 'b', 'c'] }).kind, 'done');
});

// ---- Progress numbers ------------------------------------------------------------------------------------------

test('perDay sums words, averages pace and holds back a rate for tiny samples', () => {
  const now = new Date(2026, 10, 29, 15);
  const at = (day, hours) => new Date(2026, 10, day, hours).toISOString();
  const entries = [
    { type: 'try', at: at(29, 9), words: 60, pace: 140, fillers: { um: 3 } },
    { type: 'try', at: at(29, 11), words: 40, pace: 160, fillers: { basically: 1 } },
    { type: 'try', at: at(28, 9), words: 5, fillers: { um: 5 } },
  ];
  const days = perDay(entries, now, 14);
  assert.equal(days.length, 14);
  const today = days.at(-1);
  assert.equal(today.key, dayKey(now));
  assert.equal(today.words, 100);
  assert.equal(today.pace, 150);
  assert.equal(today.per100, 4);
  assert.equal(days.at(-2).per100, null, 'five words is too few to call a rate');
});

test('topFillers sorts by how often each was used', () => {
  const list = topFillers([{ fillers: { um: 2, basically: 5 } }, { fillers: { um: 4 } }]);
  assert.deepEqual(list, [['um', 6], ['basically', 5]]);
});

test('the pass mark is 75', () => {
  assert.equal(PASS_MARK, 75);
});

// ---- Demo transcripts ------------------------------------------------------------------------------------------

test('parseTranscript makes one entry per line and cuts long lines at a sentence end', () => {
  const lines = parseTranscript('Um so basically it works.\n\nSecond thought here.');
  assert.deepEqual(lines, ['Um so basically it works.', 'Second thought here.']);
  const long = Array.from({ length: 6 }, (_, i) => `This is sentence number ${i} of a long paragraph with words.`).join(' ');
  const chunks = parseTranscript(long, 20);
  assert.ok(chunks.length > 1);
  assert.ok(chunks.every((chunk) => /[.!?]$/.test(chunk)), 'every cut lands on a sentence end');
});

test('parseTranscript ignores empty input and single words', () => {
  assert.deepEqual(parseTranscript(''), []);
  assert.deepEqual(parseTranscript('hello'), []);
  assert.equal(parseTranscript(SAMPLE_TRANSCRIPT).length, 7);
});

// ---- Streak ----------------------------------------------------------------------------------------------------

const keyOf = (month, day) => dayKey(new Date(2026, month, day, 12));

test('streak counts days in a row back from today', () => {
  const now = new Date(2026, 10, 29, 9);
  const result = streak([keyOf(10, 29), keyOf(10, 28), keyOf(10, 27), keyOf(10, 24)], now);
  assert.equal(result.current, 3);
  assert.equal(result.practisedToday, true);
  assert.equal(result.best, 3);
});

test('streak stays alive until the day ends, and breaks after a missed day', () => {
  const now = new Date(2026, 10, 29, 9);
  const alive = streak([keyOf(10, 28), keyOf(10, 27)], now);
  assert.equal(alive.current, 2);
  assert.equal(alive.practisedToday, false);
  const broken = streak([keyOf(10, 27), keyOf(10, 26)], now);
  assert.equal(broken.current, 0);
  assert.equal(broken.best, 2, 'the best run is kept after a break');
});

test('streak handles month ends, empty history and the week strip', () => {
  const now = new Date(2026, 11, 2, 9); // 2 December
  const across = streak([keyOf(10, 30), keyOf(11, 1), keyOf(11, 2)], now);
  assert.equal(across.current, 3);
  assert.deepEqual(streak([], now).week.map((d) => d.done), Array(7).fill(false));
  assert.equal(streak([], now).current, 0);
  assert.equal(across.week.length, 7);
  assert.equal(across.week.at(-1).today, true);
  assert.deepEqual(across.week.slice(-3).map((d) => d.done), [true, true, true]);
});

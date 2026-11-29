// Tests for the Daily Wrap-up and the clap celebration: the numbers, what the log keeps, what the screen shows,
// and the maths of the animation. They import the same modules the browser runs.

import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';

// The store keeps things in localStorage, which Node doesn't have.
const memory = new Map();
globalThis.localStorage = {
  getItem: (key) => (memory.has(key) ? memory.get(key) : null),
  setItem: (key, value) => memory.set(key, String(value)),
  removeItem: (key) => memory.delete(key),
};

globalThis.window ??= {}; // the speech module looks for `window.speechSynthesis` when it loads

const { dayStats, clock, MIN_SENTENCE_WORDS } = await import('../public/js/stats.js');
const { log, importTranscript, saidText, SAMPLE_TRANSCRIPT } = await import('../public/js/store.js');
const { shellView, ROUTES } = await import('../public/js/shell.js');
const { sparks, sparkAt, beatAt, envelope, seeded, SPARK_COUNT, DURATION } = await import('../public/js/celebrate.js');

beforeEach(() => memory.clear());

const entry = (said, extra = {}) => ({ type: 'try', kind: 'talk', words: said.split(' ').length, seconds: 6, said, ...extra });

// ---- The numbers -------------------------------------------------------------------------------------------------

test('dayStats counts only tries that kept their words', () => {
  const stats = dayStats([
    entry('so basically I think we should go', { fillers: { basically: 1 } }),
    { type: 'try', kind: 'say', words: 1, seconds: 2 }, // a single practice word: no `said`
    { type: 'drill', id: 'x', passed: true },
    entry('um the plan is ready now', { fillers: { um: 1 } }),
  ]);
  assert.equal(stats.sentences.length, 2);
  assert.equal(stats.words, 7 + 6);
  assert.equal(stats.seconds, 12);
  assert.equal(stats.fillerTotal, 2);
  assert.deepEqual(stats.fillers.map(([word]) => word).sort(), ['basically', 'um']);
});

test('dayStats works out words a minute, and leaves it blank for very little speech', () => {
  assert.equal(dayStats([entry('one two three four five six', { seconds: 6 })]).pace, 60);
  assert.equal(dayStats([entry('one two three', { seconds: 2 })]).pace, null);
  assert.deepEqual(dayStats([]), { sentences: [], words: 0, seconds: 0, pace: null, fillers: [], fillerTotal: 0 });
});

test('clock formats seconds as minutes and seconds', () => {
  assert.equal(clock(65), '1:05');
  assert.equal(clock(9), '0:09');
});

test('a sentence needs at least three words', () => {
  assert.equal(MIN_SENTENCE_WORDS, 3);
});

// ---- What the log keeps ------------------------------------------------------------------------------------------

test('saidText tidies spaces and trims the length', () => {
  assert.equal(saidText('  hello   there \n friend '), 'hello there friend');
  assert.equal(saidText('a'.repeat(900)).length, 400);
  assert.equal(saidText(null), '');
});

test('a pasted transcript becomes sentences in today\u2019s wrap-up, marked as demo', () => {
  const added = importTranscript(SAMPLE_TRANSCRIPT);
  assert.ok(added >= 5);
  const stats = dayStats(log.today());
  assert.equal(stats.sentences.length, added);
  assert.ok(stats.sentences.every((s) => s.demo && s.said));
  assert.ok(stats.fillerTotal > 0);
});

test('log.update saves a tidied sentence against the right entry', () => {
  const one = new Date().toISOString();
  const two = new Date(Date.now() + 1000).toISOString();
  log.add({ at: one, type: 'try', words: 4, seconds: 3, said: 'one two three four' });
  log.add({ at: two, type: 'try', words: 4, seconds: 3, said: 'five six seven eight' });
  assert.equal(log.update(two, { cleaned: 'Five, six, seven, eight.' }), true);
  const [first, second] = log.all();
  assert.equal(first.cleaned, undefined);
  assert.equal(second.cleaned, 'Five, six, seven, eight.');
  assert.equal(second.said, 'five six seven eight', 'the original words are kept');
  assert.equal(log.update('1999-01-01T00:00:00.000Z', { cleaned: 'x' }), false);
});

// ---- The screen --------------------------------------------------------------------------------------------------

const appFor = (extra = {}) => ({
  route: 'wrapup',
  profile: { shortcut: { label: 'Fn' }, name: 'Asha', goals: [], customGoal: '' },
  offer: { kind: 'start', button: 'Start session', shortButton: 'Start', total: 3, drills: [], headline: '', detail: '' },
  status: { cleanup: true },
  mic: 'granted',
  wrapTidy: null,
  ...extra,
});

test('the wrap-up is a route called Daily Wrap-up, between Today and Practice', () => {
  const ids = ROUTES.map((r) => r.id);
  assert.deepEqual(ids.slice(0, 3), ['today', 'wrapup', 'practice']);
  assert.match(shellView(appFor()), /<h1>Daily Wrap-up<\/h1>/);
});

test('an empty day says so and offers a sample', () => {
  const html = shellView(appFor());
  assert.match(html, /No sentences yet/);
  assert.match(html, /data-action="wrap-sample"/);
});

test('a day with sentences shows the numbers, marks fillers, and offers Tidy up', () => {
  log.add(entry('so basically I think we should go', { fillers: { basically: 1 } }));
  const html = shellView(appFor());
  assert.match(html, /<mark>basically<\/mark>/);
  assert.match(html, />Sentence</);
  assert.match(html, /data-action="wrap-tidy"/);
  assert.doesNotMatch(html, /No sentences yet/);
});

test('a tidied sentence shows its clean version instead of the button', () => {
  log.add(entry('so basically I think we should go', { cleaned: 'I think we should go.' }));
  const html = shellView(appFor());
  assert.match(html, /I think we should go\./);
  assert.doesNotMatch(html, /data-action="wrap-tidy"/);
});

test('no Tidy up button when the server has no cleanup', () => {
  log.add(entry('so basically I think we should go'));
  assert.doesNotMatch(shellView(appFor({ status: { cleanup: false } })), /data-action="wrap-tidy"/);
});

test('words from a sentence are escaped, never run as markup', () => {
  log.add(entry('<img src=x onerror=alert(1)> and more words'));
  const html = shellView(appFor());
  assert.doesNotMatch(html, /<img src=x/);
  assert.match(html, /&lt;img src=x/);
});

test('a failed tidy shows the reason and a Try again button', () => {
  log.add(entry('so basically I think we should go'));
  const at = log.all()[0].at;
  const html = shellView(appFor({ wrapTidy: { at, state: 'error', message: 'Tidying up is not available right now.' } }));
  assert.match(html, /not available right now/);
  assert.match(html, /Try again/);
});

// ---- The clap celebration ----------------------------------------------------------------------------------------

test('the same claps fly every time, half from each corner', () => {
  assert.deepEqual(sparks(), sparks());
  const list = sparks();
  assert.equal(list.length, SPARK_COUNT);
  assert.equal(list.filter((s) => s.fromLeft).length, SPARK_COUNT / 2);
  assert.ok(list.every((s) => s.delay + s.life < DURATION), 'every clap is gone before the end');
});

test('a clap starts at its corner, rises, and fades out', () => {
  const [left, right] = sparks();
  const start = sparkAt(left, 0, 1000, 800);
  assert.equal(Math.round(start.x), 44);
  assert.equal(Math.round(start.y), 780);
  assert.equal(start.opacity, 0);
  assert.equal(Math.round(sparkAt(right, 0, 1000, 800).x), 956);
  const middle = sparkAt(left, 0.5, 1000, 800);
  assert.ok(middle.y < start.y, 'it has risen');
  assert.equal(middle.opacity, 1);
  assert.equal(sparkAt(left, 1, 1000, 800).opacity, 0);
});

test('the middle clap beats about three times a second and starts at rest', () => {
  assert.equal(beatAt(0).scale, 1);
  assert.ok(beatAt(1 / 6).scale > 1.15, 'peak of the first beat');
  assert.ok(beatAt(1 / 3).scale < 1.01, 'back to rest before the next');
});

test('the fade in, hold and fade out never leaves 0 to 1', () => {
  assert.equal(envelope(0), 0);
  assert.equal(envelope(1.8), 1);
  assert.equal(envelope(DURATION), 0);
  for (let t = 0; t <= DURATION; t += 0.1) assert.ok(envelope(t) >= 0 && envelope(t) <= 1);
});

test('the seeded generator is repeatable and stays between 0 and 1', () => {
  const a = seeded(5);
  const b = seeded(5);
  for (let i = 0; i < 50; i++) {
    const value = a();
    assert.equal(value, b());
    assert.ok(value >= 0 && value < 1);
  }
});

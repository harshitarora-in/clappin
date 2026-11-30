// The coach on the web: slips found in what was said, grouped into patterns, turned into lessons and drills; and the
// capture bar that lets a sentence be said outside a session. They import the same modules the browser runs.

import { test, beforeEach } from 'node:test';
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

const { category, patternsOf, unchecked, mergeLessons, readyPatterns, needingLessons } = await import('../public/js/insights.js');
const { dailyDrills, practiceList, detail } = await import('../public/js/plan.js');
const { log, lessons, profile } = await import('../public/js/store.js');
const { shellView, captureLine } = await import('../public/js/shell.js');

const shared = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'shared');
const load = (name) => JSON.parse(readFileSync(path.join(shared, `${name}.json`), 'utf8'));
const fresh = () => ({ lessons: load('lessons'), vocab: load('vocab'), words: load('words'), sounds: load('sounds') });

beforeEach(() => memory.clear());

const said = (text, issues, extra = {}) => ({ type: 'try', kind: 'capture', at: `t${Math.random()}`, said: text, words: text.split(' ').length, seconds: 5, ...(issues ? { issues } : {}), ...extra });
const slip = (saidWords, better, rule, kind = 'grammar') => ({ kind, said: saidWords, better, rule });

const WRITTEN = {
  rule: 'A short rule.', why: 'Because.', trick: 'A trick.',
  examples: [{ wrong: 'a', right: 'b' }], practice: ['Say this one out loud.'],
};

// ---- Grouping ------------------------------------------------------------------------------------------------------

test('slips are grouped by pattern, so different wordings of one slip count together', () => {
  assert.deepEqual(category(slip('less people', 'fewer people', 'Fewer or less')), ['fewer-less', 'Fewer or less']);
  assert.deepEqual(category(slip('he go', 'he goes', 'Subject and verb agreement'))[0], 'agreement');
  assert.deepEqual(category(slip('I seen it', 'I saw it', 'Wrong past tense'))[0], 'tense');
  assert.deepEqual(category(slip('depend of', 'depend on', 'Preposition choice'))[0], 'prepositions');
  assert.deepEqual(category(slip('I have idea', 'I have an idea', 'Missing article'))[0], 'articles');
  // A rule with no known family keeps its own wording, as a safe key.
  assert.deepEqual(category(slip('very much good', 'very good', 'Double intensifier!')), ['double-intensifier', 'Double intensifier!']);
  assert.deepEqual(category({ kind: 'wording', said: 'x', better: 'y', rule: '' }), ['wording', 'Wording']);
});

test('patternsOf counts sentences, keeps the most repeated first, and caps examples and patterns', () => {
  const entries = [
    said('there are less people today', [slip('less people', 'fewer people', 'Fewer or less')]),
    said('we have less meetings now', [slip('less meetings', 'fewer meetings', 'Fewer or less')]),
    said('he go to the office early', [slip('he go', 'he goes', 'Subject and verb agreement')]),
    said('she depend of me for it', [slip('depend of', 'depend on', 'Preposition choice')]),
    said('I have idea about this plan', [slip('have idea', 'have an idea', 'Missing article')]),
    said('a fine sentence', []),
  ];
  const patterns = patternsOf(entries);
  assert.equal(patterns.length, 3, 'at most three at once');
  assert.deepEqual([patterns[0].key, patterns[0].count], ['fewer-less', 2]);
  assert.equal(patterns[0].examples.length, 2);
  assert.equal(patternsOf(entries, 10).length, 4);
});

test('the same slip said twice in one sentence counts that sentence once, and repeats of a phrase are one example', () => {
  const one = said('less people and less people', [slip('less people', 'fewer people', 'Fewer or less'), slip('Less People', 'fewer people', 'Fewer or less')]);
  const [pattern] = patternsOf([one]);
  assert.equal(pattern.count, 1);
  assert.equal(pattern.examples.length, 1);
});

test('only sentences long enough, with words, and not yet read are worth asking the coach about', () => {
  const entries = [
    said('too short to check'),
    said('this one is long enough to be checked'),
    said('this one was read already and is fine today', []),
    { type: 'drill', id: 'x' },
  ];
  assert.deepEqual(unchecked(entries).map((e) => e.said), ['this one is long enough to be checked']);
});

// ---- Lessons and drills --------------------------------------------------------------------------------------------

test('a written lesson sits next to the built-in ones, and a built-in lesson is never replaced', () => {
  const content = fresh();
  const builtIn = content.lessons['fewer-less'].rule;
  mergeLessons(content, { 'fewer-less': WRITTEN, 'double-intensifier': { ...WRITTEN, title: 'Double intensifier' }, broken: { rule: 'x' } });
  assert.equal(content.lessons['fewer-less'].rule, builtIn);
  assert.equal(content.lessons['double-intensifier'].title, 'Double intensifier');
  assert.equal(content.lessons.broken, undefined, 'a lesson missing its examples is not used');
  mergeLessons(content, {});
  assert.equal(content.lessons['double-intensifier'], undefined, 'deleted lessons go away');
});

test('slips with a lesson are ready to practise, and the ones without are the ones to write', () => {
  const content = fresh();
  const entries = [
    said('there are less people today', [slip('less people', 'fewer people', 'Fewer or less')]),
    said('very much good work here', [slip('very much good', 'very good', 'Double intensifier')]),
  ];
  assert.deepEqual(readyPatterns(entries, content).map((p) => p.key), ['fewer-less']);
  assert.deepEqual(needingLessons(entries, content).map((p) => p.key), ['double-intensifier']);
  mergeLessons(content, { 'double-intensifier': { ...WRITTEN, title: 'Double intensifier' } });
  assert.deepEqual(needingLessons(entries, content), []);
});

test('the speaker\'s own slips come first in the session and the Practice list, and are marked as theirs', () => {
  const content = fresh();
  mergeLessons(content, { 'double-intensifier': { ...WRITTEN, title: 'Double intensifier' } });
  const personal = [{ key: 'double-intensifier', count: 3, said: 'very much good', better: 'very good' }];
  const fix = dailyDrills(content, ['accuracy'], new Date('2026-11-30T10:00:00'), personal).filter((d) => d.type === 'fix');
  assert.equal(fix[0].key, 'double-intensifier');
  assert.equal(fix[0].kindLabel, 'Your slip');
  assert.equal(fix.length, 2, 'the built-in topics fill the rest');
  assert.notEqual(fix[1].key, 'double-intensifier');
  assert.match(detail(fix[0], content), /From what you said: \u201Cvery much good\u201D \u2192 \u201Cvery good\u201D \u00B7 in 3 of your sentences/);

  const list = practiceList(content, new Date('2026-11-30T10:00:00'), personal);
  assert.equal(list[0].key, 'double-intensifier');
  assert.equal(list.filter((d) => d.key === 'double-intensifier').length, 1, 'never listed twice');
});

test('with no slips found, the plan is exactly the built-in plan', () => {
  const content = fresh();
  const date = new Date('2026-11-30T10:00:00');
  assert.deepEqual(dailyDrills(content, ['accuracy'], date, []), dailyDrills(content, ['accuracy'], date));
  assert.ok(practiceList(content, date, []).every((d) => !d.seen));
});

// ---- What the log and the lesson store keep ------------------------------------------------------------------------

test('log.add hands back the entry so it can be found again, and issues are kept with it', () => {
  const saved = log.add({ type: 'try', said: 'one two three four five six', words: 6 });
  assert.ok(saved.at);
  log.update(saved.at, { issues: [slip('one', 'two', 'rule')] });
  assert.equal(log.all()[0].issues.length, 1);
});

test('deleting the practice history also deletes the lessons written from it', () => {
  lessons.set('double-intensifier', WRITTEN);
  assert.ok(lessons.all()['double-intensifier']);
  log.clearAll();
  assert.deepEqual(lessons.all(), {});
  lessons.set('x', WRITTEN);
  profile.reset();
  assert.deepEqual(lessons.all(), {});
});

// ---- The screens ---------------------------------------------------------------------------------------------------

const appFor = (extra = {}) => ({
  route: 'wrapup',
  profile: { shortcut: { label: 'Fn', code: 'Fn' }, name: 'Asha', goals: [], customGoal: '' },
  offer: { kind: 'start', button: 'Start session', shortButton: 'Start', total: 3, drills: [], headline: '', detail: '' },
  status: { cleanup: true, coach: true },
  mic: 'granted',
  wrapTidy: null,
  practice: [],
  recording: false,
  busy: false,
  liveText: '',
  slips: { busy: false, note: '' },
  writing: new Set(),
  capture: { state: 'idle', note: '', said: '' },
  canCapture: true,
  ...extra,
});

test('the capture bar is on every screen when the browser can listen, and says where sentences go', () => {
  for (const route of ['today', 'wrapup', 'practice', 'progress', 'settings']) {
    const html = shellView(appFor({ route, content: { words: [], vocab: [], lessons: {} } }));
    assert.match(html, /id="capture-bar"/, route);
    assert.match(html, /data-hold/, route);
  }
  assert.match(captureLine(appFor()), /Hold Fn anywhere in Clappin.*while this tab is open/);
});

test('there is no capture bar when the browser cannot listen, and the wrap-up says to use a session', () => {
  const html = shellView(appFor({ canCapture: false }));
  assert.doesNotMatch(html, /id="capture-bar"/);
  assert.match(html, /in a session/);
});

test('the capture bar says what happened to the last hold', () => {
  assert.equal(captureLine(appFor({ capture: { state: 'listening' }, liveText: 'so I think' })), 'so I think');
  assert.equal(captureLine(appFor({ capture: { state: 'listening' } })), 'Listening\u2026');
  assert.equal(captureLine(appFor({ capture: { state: 'busy' } })), 'Saving\u2026');
  assert.match(captureLine(appFor({ capture: { state: 'saved', said: 'I will send the deck today' } })), /Saved to today\u2019s Wrap-up: \u201CI will send the deck today\u201D/);
  assert.equal(captureLine(appFor({ capture: { state: 'note', note: 'That was too short.' } })), 'That was too short.');
});

test('the wrap-up shows the slips found in a sentence and the patterns, with Practise once a lesson is ready', () => {
  log.add(said('there are less people today', [slip('less people', 'fewer people', 'Fewer or less')], { at: new Date().toISOString() }));
  const waiting = shellView(appFor({ practice: [] }));
  assert.match(waiting, /\u201Cless people\u201D<\/span> \u2192 <b>\u201Cfewer people\u201D/);
  assert.match(waiting, /Slips to work on/);
  assert.match(waiting, /Fewer or less/);
  assert.doesNotMatch(waiting, /data-action="practise"/);

  assert.match(shellView(appFor({ writing: new Set(['fewer-less']) })), /Writing your lesson/);
  const ready = shellView(appFor({ practice: [{ id: 'fix-fewer-less' }] }));
  assert.match(ready, /data-action="practise" data-id="fix-fewer-less"/);
});

test('the Check button counts the sentences not yet read, only when the coach is on, and shows progress while reading', () => {
  log.add({ type: 'try', kind: 'capture', said: 'this sentence has enough words to read', words: 7, seconds: 4 });
  assert.match(shellView(appFor()), /data-action="find-slips">Check 1 sentence for slips/);
  assert.doesNotMatch(shellView(appFor({ status: { cleanup: true, coach: false } })), /find-slips/);
  const busy = shellView(appFor({ slips: { busy: true, note: '' } }));
  assert.match(busy, /Reading your sentences/);
  assert.doesNotMatch(busy, /find-slips/);
  assert.match(shellView(appFor({ slips: { busy: false, note: 'The coach has reached its limit for now.' } })), /reached its limit/);
});

test('a sentence the coach found fine shows no slips, and nothing from the coach appears without any', () => {
  log.add(said('this is a perfectly fine sentence today', [], { at: new Date().toISOString() }));
  const html = shellView(appFor({ status: { cleanup: true, coach: false } }));
  assert.doesNotMatch(html, /class="slips"/);
  assert.doesNotMatch(html, /Slips to work on/);
});

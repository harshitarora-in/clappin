// Practice is always live. Sample data fills the boards, but a session listens to your voice and shows real scores,
// so every kind of drill has to render its try page with the microphone button, and nothing scripted.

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
const { sessionView } = await import('../public/js/sessionview.js');
const { fixDrill, vocabDrill, sayDrill, fillerDrill, deliveryDrill } = await import('../public/js/plan.js');

const shared = path.join(path.dirname(fileURLToPath(import.meta.url)), '..', '..', 'shared');
const load = (name) => JSON.parse(readFileSync(path.join(shared, `${name}.json`), 'utf8'));
const content = { lessons: load('lessons'), vocab: load('vocab'), words: load('words'), sounds: load('sounds') };

const appFor = (runner, extra = {}) => ({
  runner,
  content,
  profile: { shortcut: { label: 'Fn', code: 'Fn' }, name: 'Asha', goals: [], customGoal: '', demo: true }, // an old demo flag must change nothing
  status: { soundCheck: true },
  offer: { kind: 'start', button: 'Start', shortButton: 'Start', total: 1, drills: [], headline: '', detail: '' },
  mic: 'granted',
  recording: false,
  busy: false,
  holdNote: '',
  liveText: '',
  tidy: null,
  canRecordFor: () => true,
  ...extra,
});

function tryPage(drill) {
  const runner = new Runner([drill], { content });
  runner.start();
  runner.next(); // lesson -> first try
  return sessionView(appFor(runner));
}

const drills = {
  fix: fixDrill(content, Object.keys(content.lessons)[0]),
  filler: fillerDrill('basically'),
  say: sayDrill(content.words[0]),
  vocab: vocabDrill(content.vocab[0]),
  delivery: deliveryDrill(),
};

for (const [kind, drill] of Object.entries(drills)) {
  test(`a ${kind} drill's try page has the live microphone button, even with an old demo flag`, () => {
    const html = tryPage(drill);
    assert.match(html, /data-hold/);
    assert.doesNotMatch(html, /scripted|demo-try|Play a scripted try/i);
    assert.match(html, /data-action="skip-drill"/);
  });
}

test('typing is offered as a way to answer, in every drill except the speaking one', () => {
  assert.match(tryPage(drills.say), /Type instead/);
  assert.doesNotMatch(tryPage(drills.delivery), /Type instead/);
});

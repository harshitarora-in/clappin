// Tests for the "this contains demo data" notice: it shows only when sample data is on screen, says what kind,
// and links to the Settings card where it can be removed.

import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';

const memory = new Map();
globalThis.localStorage = {
  getItem: (key) => (memory.has(key) ? memory.get(key) : null),
  setItem: (key, value) => memory.set(key, String(value)),
  removeItem: (key) => memory.delete(key),
};
globalThis.window ??= {};

const { log, seedSample } = await import('../public/js/store.js');
const { shellView, demoNotice } = await import('../public/js/shell.js');

beforeEach(() => memory.clear());

const appFor = (route, profile = {}) => ({
  route,
  profile: { shortcut: { label: 'Fn' }, name: 'Asha', goals: [], customGoal: '', demo: false, ...profile },
  offer: { kind: 'start', button: 'Start session', shortButton: 'Start', total: 3, drills: [], headline: '', detail: '' },
  status: { cleanup: true },
  mic: 'granted',
  wrapTidy: null,
  practice: [],
  content: {},
  pasting: false,
  pasted: '',
  demoNote: '',
});

test('no notice when nothing on screen is demo data', () => {
  log.add({ type: 'try', kind: 'talk', words: 8, seconds: 4, said: 'this is a real sentence I spoke' });
  assert.equal(demoNotice(appFor('today')), '');
});

test('sample entries produce the notice, with a count and a link to Settings', () => {
  seedSample();
  const html = demoNotice(appFor('progress'));
  assert.match(html, /Right now, this contains demo data\./);
  assert.match(html, new RegExp(`${log.demoCount()} sample entries`));
  assert.match(html, /data-action="demo-settings"/);
});

test('the notice says practice is live, and old demo-mode flags no longer change anything', () => {
  seedSample();
  const html = demoNotice(appFor('today', { demo: true })); // a profile saved by an older version
  assert.match(html, /Your own practice is live/);
  assert.equal(demoNotice(appFor('today', { demo: true })), demoNotice(appFor('today')));
  log.clearDemo();
  assert.equal(demoNotice(appFor('today', { demo: true })), '', 'no sample data means no notice, whatever the old flag says');
});

test('it appears on Today, Wrap-up, Practice and Progress, but not on Settings where the controls already are', () => {
  seedSample();
  for (const route of ['today', 'wrapup', 'practice', 'progress']) {
    assert.match(shellView(appFor(route)), /Right now, this contains demo data\./, route);
  }
  const settings = shellView(appFor('settings'));
  assert.doesNotMatch(settings, /demo-banner/);
  assert.match(settings, /id="demo-data"/); // the link lands here
});

test('removing the demo data removes the notice', () => {
  seedSample();
  log.clearDemo();
  assert.equal(demoNotice(appFor('today')), '');
});

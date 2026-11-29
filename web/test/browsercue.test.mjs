// Tests for the Chrome cue: Safari and Firefox are told to use Chrome or Edge for speaking practice, and Chrome and Edge
// are not told anything. The check reads the browser's identity, because Safari can expose speech recognition and still fail.

import { test, beforeEach } from 'node:test';
import assert from 'node:assert/strict';

const memory = new Map();
globalThis.localStorage = {
  getItem: (key) => (memory.has(key) ? memory.get(key) : null),
  setItem: (key, value) => memory.set(key, String(value)),
  removeItem: (key) => memory.delete(key),
};
globalThis.window ??= {};

const { needsChrome, chromeCue } = await import('../public/js/ui.js');
const { shellView } = await import('../public/js/shell.js');

beforeEach(() => memory.clear());

const CHROME = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';
const EDGE = `${CHROME} Edg/131.0.0.0`;
const SAFARI = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 14_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Safari/605.1.15';
const IOS_SAFARI = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.6 Mobile/15E148 Safari/604.1';
const FIREFOX = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 14.7; rv:130.0) Gecko/20100101 Firefox/130.0';
const FIREFOX_IOS = 'Mozilla/5.0 (iPhone; CPU iPhone OS 17_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) FxiOS/130.0 Mobile/15E148 Safari/605.1.15';

test('Safari and Firefox, on a computer or a phone, are asked to use Chrome or Edge', () => {
  for (const ua of [SAFARI, IOS_SAFARI, FIREFOX, FIREFOX_IOS]) assert.equal(needsChrome(ua), true, ua);
});

test('Chrome and Edge are not asked to change anything', () => {
  assert.equal(needsChrome(CHROME), false);
  assert.equal(needsChrome(EDGE), false);
  assert.equal(chromeCue(), '', 'no cue when the browser is fine');
});

test('the Today screen shows the cue in Safari, with the instruction, and not in Chrome', () => {
  const app = {
    route: 'today',
    profile: { shortcut: { label: 'Fn' }, name: 'Asha', goals: [], customGoal: '' },
    offer: { kind: 'start', button: 'Start session', shortButton: 'Start', total: 3, drills: [], headline: '', detail: '' },
    status: { cleanup: true }, mic: 'granted', wrapTidy: null, practice: [], content: {}, demoNote: '', pasting: false, pasted: '',
  };
  const original = Object.getOwnPropertyDescriptor(globalThis, 'navigator');
  Object.defineProperty(globalThis, 'navigator', { value: { userAgent: SAFARI }, configurable: true });
  try {
    assert.match(shellView(app), /Use Chrome or Edge for speaking practice\./);
    Object.defineProperty(globalThis, 'navigator', { value: { userAgent: CHROME }, configurable: true });
    assert.doesNotMatch(shellView(app), /Use Chrome or Edge for speaking practice\./);
  } finally {
    if (original) Object.defineProperty(globalThis, 'navigator', original); else delete globalThis.navigator;
  }
});

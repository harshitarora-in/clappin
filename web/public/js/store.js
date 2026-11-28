// Everything Clappin remembers lives in this browser (localStorage) and is never sent anywhere:
// who you are, the goals and voice you picked, where today's session stands, and a log of what you practised.

import { dayKey } from './plan.js';
import { SHORTCUTS } from './shortcuts.js';

const PROFILE = 'clappin.web.profile.v2';
const DAILY = 'clappin.web.daily.v1';
const LOG = 'clappin.web.log.v1';

function read(key, fallback) {
  try {
    return JSON.parse(localStorage.getItem(key)) ?? fallback;
  } catch {
    return fallback;
  }
}

function write(key, value) {
  try {
    localStorage.setItem(key, JSON.stringify(value));
  } catch {
    /* private mode or full storage: the app still works, it just forgets */
  }
}

export const DEFAULT_SHORTCUT = SHORTCUTS[0];

const blankProfile = () => ({
  name: '',
  goals: [],
  customGoal: '',
  accent: 'indian',
  shortcut: DEFAULT_SHORTCUT,
  shortcutTested: false,
  onboarded: false,
  step: 0,
  demo: false,
});

export const profile = {
  get() {
    const saved = { ...blankProfile(), ...read(PROFILE, {}) };
    // A shortcut saved by an older version may lack its drawing details: take them from the preset.
    const preset = SHORTCUTS.find((s) => s.code === saved.shortcut?.code);
    return preset ? { ...saved, shortcut: preset } : saved;
  },
  set: (change) => write(PROFILE, { ...profile.get(), ...change }),
  reset() {
    for (const key of [PROFILE, DAILY, LOG]) {
      try { localStorage.removeItem(key); } catch { /* nothing to remove */ }
    }
  },
};

/** Where today's session stands. It resets each day. */
export const daily = {
  get() {
    const saved = read(DAILY, null);
    return saved?.day === dayKey() ? saved : { day: dayKey(), started: false, finished: false, passed: [] };
  },
  update(change) {
    const next = daily.get();
    change(next);
    write(DAILY, next);
    return next;
  },
};

/**
 * What was practised, newest last. Three kinds of entry:
 *   clarity  { word, score }                      a scored word
 *   talk     { words, fillers: {um: 2}, pace? }   a talk with its words and fillers
 *   drill    { id, title, kind, passed }          a drill finished
 */
export const log = {
  all: () => read(LOG, []),
  add(entry) {
    write(LOG, [...log.all(), { at: new Date().toISOString(), ...entry }].slice(-600));
  },
  today() {
    const today = dayKey();
    return log.all().filter((e) => dayKey(new Date(e.at)) === today);
  },
  demoCount: () => log.all().filter((e) => e.demo).length,
  clearDemo: () => write(LOG, log.all().filter((e) => !e.demo)),
};

/** Two weeks of made-up practice, marked as sample data, so the charts can be seen before there is any of your own. */
export function seedSample(now = new Date()) {
  if (log.demoCount()) return;
  const rates = [5.5, 6.5, 2.4, 5.2, 5.3, 6.5, 1, 3.7, 6.8, 3.7, 6.2, 3.8, 4.2, 3.6];
  const words = ['basically', 'um', 'uh', 'actually', 'you know'];
  const pool = words.flatMap((word, k) => Array(13 - k * 2).fill(word)); // "basically" most, "you know" least
  const entries = [];
  rates.forEach((rate, i) => {
    const date = new Date(now.getFullYear(), now.getMonth(), now.getDate() - (rates.length - 1 - i), 10 + (i % 5));
    const spoken = 92 + ((i * 7) % 24);
    const total = Math.max(0, Math.round((spoken * rate) / 100));
    const fillers = {};
    for (let n = 0; n < total; n++) {
      const word = pool[(n * 7 + i * 3) % pool.length];
      fillers[word] = (fillers[word] || 0) + 1;
    }
    entries.push({ at: date.toISOString(), type: 'try', kind: 'filler', words: spoken, seconds: 40, pace: 146 + ((i * 5) % 11), fillers, demo: true });
  });
  entries.push({ at: now.toISOString(), type: 'clarity', word: 'schedule', score: 66, demo: true });
  entries.push({ at: now.toISOString(), type: 'drill', id: 'fix-fewer-less', key: 'fewer-less', title: 'Fewer or less', kind: 'fix', passed: false, demo: true });
  write(LOG, [...entries, ...log.all()].sort((a, b) => a.at.localeCompare(b.at)));
}

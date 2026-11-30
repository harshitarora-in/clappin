// Everything Clappin remembers lives in this browser (localStorage) and is never sent anywhere:
// who you are, the goals and voice you picked, where today's session stands, and a log of what you practised.

import { dayKey } from './plan.js';
import { SHORTCUTS } from './shortcuts.js';
import { tokens, fillersIn, fillerCounts } from './coach.js';

const PROFILE = 'clappin.web.profile.v2';
const DAILY = 'clappin.web.daily.v1';
const LOG = 'clappin.web.log.v1';
const DAYS = 'clappin.web.days.v1';
const LESSONS = 'clappin.web.lessons.v1';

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
  guideHidden: false,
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
    for (const key of [PROFILE, DAILY, LOG, DAYS, LESSONS]) {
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
 * A spoken try of three words or more also keeps `said`, the words themselves, for the Daily Wrap-up.
 * A tidied version of it is kept as `cleaned`, and the slips the coach found in it as `issues`:
 * [{ kind: 'grammar' | 'wording', said, better, rule }]. An empty list means it was checked and was fine.
 */
export const log = {
  all: () => read(LOG, []),
  /** Adds an entry and returns it, so the caller can find it again by its `at`. */
  add(entry) {
    const saved = { at: new Date().toISOString(), ...entry };
    write(LOG, [...log.all(), saved].slice(-600));
    return saved;
  },
  /** Changes one entry, found by when it was made. Returns whether it was found. */
  update(at, change) {
    let found = false;
    write(LOG, log.all().map((e) => (e.at === at ? ((found = true), { ...e, ...change }) : e)));
    return found;
  },
  today() {
    const today = dayKey();
    return log.all().filter((e) => dayKey(new Date(e.at)) === today);
  },
  demoCount: () => log.all().filter((e) => e.demo).length,
  clearDemo: () => write(LOG, log.all().filter((e) => !e.demo)),
  clearAll() {
    write(LOG, []);
    days.clear();
    lessons.clear();
  },
};

/**
 * Lessons the coach wrote for slips that have no hand-written lesson, kept by pattern key so each is only written once.
 * Each is { title, kind, rule, why, trick, examples: [{ wrong, right }], practice: [...] }.
 */
export const lessons = {
  all: () => read(LESSONS, {}),
  set(key, lesson) {
    write(LESSONS, { ...lessons.all(), [key]: lesson });
  },
  clear: () => write(LESSONS, {}),
};

/** The days something was passed. A separate list, so a streak survives the log being trimmed to its last 600 entries. */
export const days = {
  all: () => read(DAYS, []),
  add(key = dayKey()) {
    const saved = days.all();
    if (!saved.includes(key)) write(DAYS, [...saved, key].sort().slice(-400));
  },
  clear: () => write(DAYS, []),
};

/** Every day with practice in it: a drill passed, or a try in the log (sample data included, so the demo shows a streak). */
export function practisedDays() {
  const fromLog = log.all().filter((e) => e.type === 'try' || (e.type === 'drill' && e.passed)).map((e) => dayKey(new Date(e.at)));
  return [...new Set([...days.all(), ...fromLog])];
}

/** A made-up day of talking, with fillers in it, for trying the app without speaking. */
export const SAMPLE_TRANSCRIPT = `So basically I wanted to give a quick update on the onboarding project.
Um, the design is done and we actually shipped the first version last week.
You know, the feedback so far has been really good, like people finish setup in under two minutes.
The next step is the pricing page, and basically I need a decision from the team by Friday.
Uh, one risk is that the payment provider is still reviewing our account, so we might slip a few days.
I think we should, you know, keep the launch date but tell customers early.
That is all from me, and I am happy to take questions.`;

/** Splits pasted text into thoughts: one per line, and long lines are cut at the end of a sentence. */
export function parseTranscript(text, longest = 35) {
  const chunks = [];
  for (const line of String(text).split(/\r?\n/)) {
    let chunk = '';
    for (const sentence of line.match(/[^.!?]+[.!?]*\s*/g) || []) {
      if (chunk && tokens(chunk + sentence).length > longest) {
        chunks.push(chunk.trim());
        chunk = '';
      }
      chunk += sentence;
    }
    if (chunk.trim()) chunks.push(chunk.trim());
  }
  return chunks.filter((chunk) => tokens(chunk).length >= 2);
}

/** The words of a try, as kept in the log. Trimmed to a sensible length. */
export const saidText = (text) => String(text || '').replace(/\s+/g, ' ').trim().slice(0, 400);

/** Adds a transcript to the practice log as today's talking, marked as demo data. Returns how many entries it added. */
export function importTranscript(text, now = new Date()) {
  const chunks = parseTranscript(text).slice(0, 200);
  const entries = chunks.map((chunk, i) => {
    const words = tokens(chunk).length;
    const fillers = Object.fromEntries(fillerCounts(fillersIn(chunk)));
    return {
      at: new Date(now.getTime() - (chunks.length - i) * 20_000).toISOString(),
      type: 'try', kind: 'talk', words, seconds: Math.max(1, Math.round(words / 2.5)), fillers, demo: true, said: saidText(chunk),
    };
  });
  write(LOG, [...log.all(), ...entries].sort((a, b) => a.at.localeCompare(b.at)).slice(-600));
  return entries.length;
}

/** What the demo entries add up to, for the Demo data card. */
export function demoTotals() {
  const demo = log.all().filter((e) => e.demo && e.type === 'try');
  return {
    entries: log.demoCount(),
    words: demo.reduce((sum, e) => sum + (e.words || 0), 0),
    fillers: demo.reduce((sum, e) => sum + Object.values(e.fillers || {}).reduce((a, b) => a + b, 0), 0),
  };
}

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

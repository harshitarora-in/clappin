// Turns the practice log into what the Progress screen draws. Pure functions, so they can be tested without a page.

import { dayKey } from './plan.js';

const DAYS = 14;

/** The last `days` days, oldest first, with what was spoken on each. */
export function perDay(entries, now = new Date(), days = DAYS) {
  const list = [];
  for (let back = days - 1; back >= 0; back--) {
    const date = new Date(now.getFullYear(), now.getMonth(), now.getDate() - back, 12);
    list.push({ key: dayKey(date), date, words: 0, fillers: 0, paceSum: 0, paceCount: 0 });
  }
  const byKey = new Map(list.map((day) => [day.key, day]));
  for (const entry of entries) {
    if (entry.type !== 'try') continue;
    const day = byKey.get(dayKey(new Date(entry.at)));
    if (!day) continue;
    day.words += entry.words || 0;
    day.fillers += Object.values(entry.fillers || {}).reduce((a, b) => a + b, 0);
    if (entry.pace) {
      day.paceSum += entry.pace;
      day.paceCount++;
    }
  }
  return list.map((day) => ({
    key: day.key,
    date: day.date,
    words: day.words,
    per100: day.words >= 20 ? (day.fillers / day.words) * 100 : null,
    pace: day.paceCount ? Math.round(day.paceSum / day.paceCount) : null,
  }));
}

/** A spoken try this long counts as a sentence in the Daily Wrap-up. A single practice word does not. */
export const MIN_SENTENCE_WORDS = 3;

/**
 * The Daily Wrap-up's numbers, from a day's log entries. Only tries that kept their words count, so every number
 * matches the sentences listed under it.
 */
export function dayStats(entries) {
  const sentences = entries.filter((e) => e.type === 'try' && e.said);
  const words = sentences.reduce((n, e) => n + (e.words || 0), 0);
  const seconds = sentences.reduce((n, e) => n + (e.seconds || 0), 0);
  const fillers = topFillers(sentences);
  return {
    sentences,
    words,
    seconds,
    pace: seconds >= 5 && words > 0 ? Math.round((words / seconds) * 60) : null,
    fillers,
    fillerTotal: fillers.reduce((n, [, count]) => n + count, 0),
  };
}

/** "1:05" for 65 seconds. */
export const clock = (seconds) => `${Math.floor(seconds / 60)}:${String(Math.round(seconds % 60)).padStart(2, '0')}`;

/** The fillers used most: [["basically", 13], ...]. */
export function topFillers(entries) {
  const counts = new Map();
  for (const entry of entries) {
    for (const [word, n] of Object.entries(entry.fillers || {})) counts.set(word, (counts.get(word) || 0) + n);
  }
  return [...counts].sort((a, b) => b[1] - a[1]);
}

const quote = (text) => `\u201C${text}\u201D`;

/** What to work on next, from what was practised. Each item can start a drill. */
export function whatToWork(entries, days) {
  const items = [];
  const fillers = topFillers(entries);
  const total = fillers.reduce((sum, [, n]) => sum + n, 0);
  const recent = days.filter((d) => d.per100 != null).slice(-7);
  if (fillers.length && recent.length) {
    const rate = recent.reduce((s, d) => s + d.per100, 0) / recent.length;
    items.push({ kind: 'Fillers', title: `${rate.toFixed(1)} per 100 words`, body: `${quote(fillers[0][0])} is the one you use most, ${fillers[0][1]} times. ${total} fillers in all.`, action: { label: 'Practise', drill: 'filler', word: fillers[0][0] } });
  }

  const missed = entries.filter((e) => e.type === 'drill' && !e.passed && e.kind === 'fix').slice(-1)[0];
  if (missed) items.push({ kind: 'Grammar', title: missed.title, body: 'You needed another go at this one. A second try, while it is fresh, makes it stick.', action: { label: 'Practise', drill: 'fix', key: missed.key } });

  const clarity = entries.filter((e) => e.type === 'clarity');
  if (clarity.length) {
    const worst = clarity.reduce((a, b) => (b.score < a.score ? b : a));
    if (worst.score < 90) items.push({ kind: 'Pronunciation', title: quote(worst.word), body: `Scored ${worst.score} of 100. Hear it, then say it again.`, action: { label: 'Hear it and say it', drill: 'say', word: worst.word } });
  }

  const paces = days.filter((d) => d.pace);
  if (paces.length) {
    const pace = Math.round(paces.reduce((s, d) => s + d.pace, 0) / paces.length);
    const note = pace < 120 ? 'A little slow. Keep the small words moving.' : pace > 170 ? 'Quite fast. Breathe at the end of each sentence.' : 'A comfortable pace. Most listeners follow easily at this speed.';
    items.push({ kind: 'Pace', title: `${pace} words a minute`, body: note, action: null });
  }
  return items;
}

// ---- Streak ------------------------------------------------------------------------------------------------------

const dayNumberOf = (key) => {
  const [y, m, d] = key.split('-').map(Number);
  return Date.UTC(y, m - 1, d) / 86_400_000;
};

/**
 * Days in a row with some practice. `dayKeys` are the days practised, as "2026-11-29".
 * The streak is still alive if today is not done yet: it counts back from yesterday until the day ends.
 */
export function streak(dayKeys, now = new Date()) {
  const done = new Set(dayKeys);
  const keyBack = (back) => dayKey(new Date(now.getFullYear(), now.getMonth(), now.getDate() - back, 12));
  const practisedToday = done.has(keyBack(0));

  let current = 0;
  for (let back = practisedToday ? 0 : 1; done.has(keyBack(back)); back++) current++;

  let best = 0;
  let run = 0;
  let previous = null;
  for (const key of [...done].sort()) {
    const n = dayNumberOf(key);
    run = previous !== null && n - previous === 1 ? run + 1 : 1;
    previous = n;
    best = Math.max(best, run);
  }

  const week = [];
  for (let back = 6; back >= 0; back--) {
    const date = new Date(now.getFullYear(), now.getMonth(), now.getDate() - back, 12);
    week.push({ key: dayKey(date), letter: date.toLocaleDateString('en', { weekday: 'narrow' }), done: done.has(dayKey(date)), today: back === 0 });
  }
  return { current, best, practisedToday, week };
}

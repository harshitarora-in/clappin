// Turns scores into plain advice. Ported from the macOS app's SoundCoach so both teach the same way.
// Nothing here touches the page, so it can be tested on its own.

export const PASS_MARK = 75;
/** A word can score 88 and still have a sound to polish. */
export const POLISH_BELOW = 85;

/** Lower-case words of a text, apostrophes kept: "Don't stop" -> ["don't", "stop"]. */
export function tokens(text) {
  return (String(text || '').toLowerCase().replace(/[\u2018\u2019]/g, "'").match(/[a-z0-9']+/g) || []).map((t) => t.replace(/^'+|'+$/g, '')).filter(Boolean);
}

/** The scored word inside a sound-check result, or null when the check did not hear it. */
export function findWord(result, target) {
  const want = tokens(target)[0];
  const hit = (result?.words || []).find((w) => tokens(w.word)[0] === want);
  return hit && hit.error !== 'Omission' ? hit : null;
}

/** clear (75 or more), unsure (a bit short), or wrong (a different or mangled word). */
export function judgeScored(detail) {
  if (!detail) return 'wrong';
  if (detail.error === 'Mispronunciation' || detail.accuracy < 55) return 'wrong';
  return detail.accuracy >= PASS_MARK ? 'clear' : 'unsure';
}

const LEVELS = {
  missing: { rank: 0, label: 'Not heard' },
  weak: { rank: 1, label: 'Hard to hear' },
  slightlyOff: { rank: 2, label: 'Almost there' },
};

function place(index, count) {
  if (count <= 2) return 'in the word';
  const position = index / (count - 1);
  if (position <= 0.25) return 'at the start of the word';
  if (position >= 0.75) return 'near the end of the word';
  return 'in the middle of the word';
}

/** The sounds that cost the most, worst first. `sounds` is shared/sounds.json. */
export function insights(detail, sounds, limit = 2) {
  const count = detail?.phonemes?.length || 0;
  const list = [];
  (detail?.phonemes || []).forEach((phoneme, index) => {
    const tip = sounds[String(phoneme.phoneme).toLowerCase()];
    if (phoneme.accuracy >= POLISH_BELOW || !tip) return;
    const level = phoneme.accuracy < 30 ? 'missing' : phoneme.accuracy < 60 ? 'weak' : 'slightlyOff';
    list.push({ order: index, sound: tip.sound, place: place(index, count), level, label: LEVELS[level].label, how: tip.how, example: tip.example });
  });
  list.sort((a, b) => LEVELS[a.level].rank - LEVELS[b.level].rank || a.order - b.order);
  return list.slice(0, limit);
}

/** One line on how the word went, pointing at what to do next. */
export function headline(score, found) {
  if (score >= 95) return 'That is very clean.';
  if (found.length === 0) return 'Close to perfect. Say it once more at a natural pace to polish it.';
  return score >= PASS_MARK ? 'Good. To get closer to 100, polish these:' : 'To get to a pass, work on these:';
}

/** Advice on pitch and pauses for a sentence. */
export function prosodyAdvice(prosody) {
  const lines = [];
  if (!prosody) return lines;
  if (prosody.monotone) lines.push('Your pitch stayed flat. Let your voice rise on the important words, and drop at the end of the sentence.');
  if (prosody.unexpectedBreaks?.[0]) lines.push(`You paused after \u201C${prosody.unexpectedBreaks[0]}\u201D where a native speaker would keep going. Say the phrase as one flow.`);
  if (prosody.missingBreaks?.[0]) lines.push(`Take a short breath after \u201C${prosody.missingBreaks[0]}\u201D. A small pause there makes it easier to follow.`);
  return lines;
}

export function prosodyHeadline(score) {
  if (score >= 90) return 'Natural rhythm.';
  if (score >= 75) return 'Good rhythm. A little more life will help.';
  return 'The rhythm needs work.';
}

// ---- Filler words -------------------------------------------------------------------------------------------------

// English fillers only, so Hindi words are never flagged. A plain "like" is usually a verb, so only "like," counts.
const FILLERS = [/\bum+\b/gi, /\buh+\b/gi, /\bbasically\b/gi, /\bactually\b/gi, /\bmaybe\b/gi, /\byou know\b/gi, /\bi mean\b/gi, /\bkind of\b/gi, /\bsort of\b/gi, /\blike(?=,)/gi];

/** Every filler in the text with its position, in order. */
export function fillersIn(text) {
  const found = [];
  for (const pattern of FILLERS) {
    for (const match of String(text || '').matchAll(pattern)) found.push({ word: match[0].toLowerCase(), index: match.index, length: match[0].length });
  }
  return found.sort((a, b) => a.index - b.index);
}

/** The text cut into pieces, with the fillers marked so the page can highlight them. */
export function segments(text) {
  const out = [];
  let at = 0;
  for (const filler of fillersIn(text)) {
    if (filler.index < at) continue;
    if (filler.index > at) out.push({ text: text.slice(at, filler.index), filler: false });
    out.push({ text: text.slice(filler.index, filler.index + filler.length), filler: true });
    at = filler.index + filler.length;
  }
  if (at < text.length) out.push({ text: text.slice(at), filler: false });
  return out;
}

/** The fillers that came up, most used first: [["actually", 2], ["um", 1]]. */
export function fillerCounts(list) {
  const counts = new Map();
  for (const filler of list) counts.set(filler.word, (counts.get(filler.word) || 0) + 1);
  return [...counts].sort((a, b) => b[1] - a[1]);
}

// ---- Grammar and vocabulary drills ---------------------------------------------------------------------------------

const norm = (word) => String(word || '').toLowerCase().replace(/[^\p{L}\p{N}]/gu, '');

/** Length of the longest run of words that appear in both lists, in order. */
function commonWords(a, b) {
  const table = Array.from({ length: a.length + 1 }, () => new Array(b.length + 1).fill(0));
  for (let i = 1; i <= a.length; i++) {
    for (let j = 1; j <= b.length; j++) {
      table[i][j] = a[i - 1] === b[j - 1] ? table[i - 1][j - 1] + 1 : Math.max(table[i - 1][j], table[i][j - 1]);
    }
  }
  return table[a.length][b.length];
}

/**
 * Did the spoken attempt contain the corrected phrase? Every word of a short phrase, or at least 80% of a longer one, must appear in order, and the
 * attempt can't be much longer than the phrase, so a whole other sentence doesn't count.
 */
export function matches(heard, target) {
  const spoken = tokens(heard);
  const wanted = tokens(target);
  if (!spoken.length || !wanted.length) return false;
  // A short sentence is mostly the one word that is being fixed, so every word has to be there. Longer ones can lose a word to the mic.
  const needed = wanted.length <= 6 ? 1 : 0.8;
  return commonWords(spoken, wanted) / wanted.length >= needed && spoken.length <= wanted.length + 6;
}

/** Which words of `target` were missed or changed. Indexes into the target split on spaces. */
export function missedWords(heard, target) {
  const shown = String(target).split(/\s+/).filter(Boolean);
  const wanted = shown.map(norm);
  const spoken = String(heard).split(/\s+/).map(norm).filter(Boolean);
  const table = Array.from({ length: spoken.length + 1 }, () => new Array(wanted.length + 1).fill(0));
  for (let i = 1; i <= spoken.length; i++) {
    for (let j = 1; j <= wanted.length; j++) {
      table[i][j] = spoken[i - 1] === wanted[j - 1] ? table[i - 1][j - 1] + 1 : Math.max(table[i - 1][j], table[i][j - 1]);
    }
  }
  const matched = new Set();
  let i = spoken.length;
  let j = wanted.length;
  while (i > 0 && j > 0) {
    if (spoken[i - 1] === wanted[j - 1]) {
      matched.add(j - 1);
      i--;
      j--;
    } else if (table[i - 1][j] >= table[i][j - 1]) i--;
    else j--;
  }
  return new Set(shown.map((_, k) => k).filter((k) => !matched.has(k) && wanted[k]));
}

/** Word positions in `text` that are this vocabulary word. Handles two and three word phrases. */
export function vocabHighlight(entry, text) {
  const words = String(text).split(/\s+/).filter(Boolean).map(norm);
  const found = new Set();
  for (const form of entry.forms) {
    const parts = form.split(' ').map(norm);
    for (let start = 0; start + parts.length <= words.length; start++) {
      if (parts.every((part, k) => words[start + k] === part)) parts.forEach((_, k) => found.add(start + k));
    }
  }
  return found;
}

export const vocabUses = (entry, text) => {
  const words = String(text).split(/\s+/).filter(Boolean).map(norm);
  let count = 0;
  for (const form of entry.forms) {
    const parts = form.split(' ').map(norm);
    for (let start = 0; start + parts.length <= words.length; start++) {
      if (parts.every((part, k) => words[start + k] === part)) count++;
    }
  }
  return count;
};

/** A good swap said, the word dropped where that is fine, or neither. */
export function vocabJudge(heard, entry, target) {
  const spoken = ` ${String(heard).split(/\s+/).map(norm).filter(Boolean).join(' ')} `;
  const options = [...entry.swaps.map((s) => s.word), ...entry.accepts].map((o) => o.split(' ').map(norm).join(' '));
  for (const option of options) {
    if (spoken.includes(` ${option} `)) return { kind: 'swapped', word: option };
  }
  if (entry.cuttable && vocabUses(entry, heard) === 0) {
    const drop = vocabHighlight(entry, target);
    const cut = String(target).split(/\s+/).filter((_, k) => !drop.has(k)).join(' ');
    if (matches(heard, cut)) return { kind: 'cut' };
  }
  return { kind: 'missed' };
}

/** The same lesson for any filler word. Fillers are about habit, not grammar. */
export function fillerLesson(word) {
  return {
    rule: 'A filler is a word or sound you say while you think. A few are normal. Many make you sound less sure than you are.',
    why: 'Silence feels long when you are the one speaking, so your brain fills it. Listeners hear a short pause as someone thinking, not as something missing.',
    trick: `Swap \u201C${word}\u201D for a silent breath. Stop, think, then say the next word. Start small: aim for one fewer a minute.`,
    examples: [
      { wrong: 'So basically, the numbers look good.', right: 'The numbers look good.' },
      { wrong: "It's, um, due on Friday.", right: "It's due on Friday." },
    ],
    practice: [],
  };
}

/** Things to talk about for the delivery exercise. One a day, so it changes without being random. */
export const DELIVERY_TOPICS = [
  'Explain what you worked on today, as if to a teammate.',
  'Describe your product to someone who has never heard of it.',
  'Give a status update: what is done, what is next, and what is blocked.',
  'Tell a story about a problem you solved recently.',
];

/** "par-TIK-yuh-ler-lee" -> [{ text: 'par', stressed: false }, { text: 'tik', stressed: true }, ...] */
export function syllables(respelling) {
  return respelling.split('-').map((part) => ({ text: part.toLowerCase(), stressed: part === part.toUpperCase() && /[A-Z]/.test(part) }));
}

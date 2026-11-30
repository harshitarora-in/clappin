// Which drills make up today's session and the Practice list, and what the "start" button should say.
// Like the Mac app, the grammar drills come first from the speaker's own repeated slips (found by the coach in what they
// said). Whatever room is left is filled from the lessons, words and vocabulary the Mac app ships, picked from the
// speaker's goals and rotated by day.

import { DELIVERY_TOPICS } from './coach.js';
import { PASS_MARK } from './coach.js';

export const GOALS = [
  { id: 'lead', label: 'Lead meetings', sub: 'Updates and stand-ups, no rambling', skills: ['Clarity', 'Pace', 'Filler words'], icon: 'icon-practice-ai' },
  { id: 'pitch', label: 'Pitch ideas', sub: 'Explain a plan so people say yes', skills: ['Clarity', 'Expression', 'Fluency'], icon: 'icon-quick-tip' },
  { id: 'interview', label: 'Ace interviews', sub: 'Answer clearly under pressure', skills: ['Filler words', 'Fluency', 'Grammar'], icon: 'icon-feedback' },
  { id: 'confident', label: 'Sound confident', sub: 'A steady voice on calls', skills: ['Pace', 'Expression', 'Pronunciation'], icon: 'icon-record' },
  { id: 'fillers', label: 'Drop the fillers', sub: 'Fewer basically, like and um', skills: ['Filler words', 'Fluency', 'Pace'], icon: 'icon-filler-words' },
  { id: 'accuracy', label: 'Fix mistakes', sub: 'Grammar and words you keep missing', skills: ['Grammar', 'Pronunciation', 'Vocabulary'], icon: 'icon-grammar' },
  { id: 'natural', label: 'Sound natural', sub: 'Better words, less textbook', skills: ['Vocabulary', 'Expression', 'Fluency'], icon: 'icon-improve' },
  { id: 'custom', label: 'Something else', sub: 'Tell Clapp in a few words', skills: [], icon: 'icon-ai-coach' },
];

export const goalById = (id) => GOALS.find((goal) => goal.id === id);

const FILLER_WORDS = ['um', 'basically', 'actually', 'uh', 'you know'];
const KIND = { fix: 'Grammar', filler: 'Fillers', say: 'Pronunciation', vocab: 'Vocabulary', delivery: 'Delivery' };

export const dayNumber = (date = new Date()) => Math.floor((date.getTime() - date.getTimezoneOffset() * 60000) / 86_400_000);
export const dayKey = (date = new Date()) => new Date(date.getTime() - date.getTimezoneOffset() * 60000).toISOString().slice(0, 10);

// ---- Building drills -------------------------------------------------------------------------------------------

/** A grammar drill. `seen` ({ count, said, better }) marks one built from the speaker's own sentences. */
export const fixDrill = (content, key, seen = null) => ({
  id: `fix-${key}`,
  type: 'fix',
  key,
  title: content.lessons[key].title,
  kindLabel: seen ? 'Your slip' : KIND.fix,
  ...(seen ? { seen } : {}),
});
export const fillerDrill = (word) => ({ id: `filler-${word}`, type: 'filler', word, title: `Talk without \u201C${word}\u201D`, kindLabel: KIND.filler });
export const sayDrill = (entry) => ({ id: `say-${entry.word}`, type: 'say', word: entry, title: `Say \u201C${entry.word}\u201D`, kindLabel: KIND.say });
export const vocabDrill = (entry) => ({ id: `vocab-${entry.word}`, type: 'vocab', word: entry.word, sample: entry.clozes[0], title: `Beyond \u201C${entry.word}\u201D`, kindLabel: KIND.vocab });
export const deliveryDrill = (date = new Date()) => ({ id: 'delivery', type: 'delivery', topic: DELIVERY_TOPICS[dayNumber(date) % DELIVERY_TOPICS.length], title: 'How you sound', kindLabel: KIND.delivery });

/** Picks `count` items, starting from a spot that moves one step each day. */
function rotate(list, count, day, offset = 0) {
  if (!list.length) return [];
  return Array.from({ length: Math.min(count, list.length) }, (_, i) => list[(day * count + offset + i) % list.length]);
}

/** The skills the speaker's goals train. Nothing chosen means all of them. */
function skillsOf(goals) {
  const skills = new Set(goals.flatMap((id) => goalById(id)?.skills || []));
  return skills.size ? skills : new Set(['Grammar', 'Pronunciation', 'Filler words', 'Vocabulary', 'Pace']);
}

/**
 * Today's session: what the goals train, a different set each day. About two minutes a drill.
 * `personal` are the speaker's own repeated slips that have a lesson ready ([{ key, count, said, better }]). They come
 * before the built-in topics, which fill whatever room is left.
 */
export function dailyDrills(content, goals = [], date = new Date(), personal = []) {
  const day = dayNumber(date);
  const skills = skillsOf(goals);
  const keys = Object.keys(content.lessons);
  const drills = [];

  if (skills.has('Grammar') || skills.has('Fluency')) {
    const wanted = skills.has('Grammar') ? 2 : 1;
    const mine = personal.slice(0, wanted);
    for (const p of mine) drills.push(fixDrill(content, p.key, p));
    for (const key of rotate(keys.filter((k) => !mine.some((p) => p.key === k)), wanted - mine.length, day)) drills.push(fixDrill(content, key));
  }
  if (skills.has('Filler words') || skills.has('Fluency')) drills.push(fillerDrill(FILLER_WORDS[day % FILLER_WORDS.length]));
  if (skills.has('Pronunciation') || skills.has('Clarity')) {
    for (const entry of rotate(content.words, skills.has('Pronunciation') ? 2 : 1, day)) drills.push(sayDrill(entry));
  }
  if (skills.has('Vocabulary') || skills.has('Expression')) drills.push(vocabDrill(rotate(content.vocab, 1, day)[0]));
  if (skills.has('Pace') || skills.has('Expression') || skills.has('Clarity')) drills.push(deliveryDrill(date));

  // A session needs enough in it to be worth doing.
  const fallback = [fixDrill(content, keys[day % keys.length]), sayDrill(rotate(content.words, 1, day)[0]), vocabDrill(rotate(content.vocab, 1, day)[0])];
  for (const drill of fallback) {
    if (drills.length >= 4) break;
    if (!drills.some((d) => d.id === drill.id)) drills.push(drill);
  }
  return drills;
}

/** Every exercise that can be practised on its own. */
export function practiceList(content, date = new Date(), personal = []) {
  const day = dayNumber(date);
  const mine = personal.map((p) => fixDrill(content, p.key, p));
  return [
    ...mine,
    ...Object.keys(content.lessons).filter((key) => !personal.some((p) => p.key === key)).map((key) => fixDrill(content, key)),
    fillerDrill(FILLER_WORDS[day % FILLER_WORDS.length]),
    ...rotate(content.words, 6, day).map(sayDrill),
    ...rotate(content.vocab, 4, day).map(vocabDrill),
  ];
}

/** One line under an exercise on the Practice screen. */
export function detail(drill, content) {
  const quote = (text) => `\u201C${text}\u201D`;
  switch (drill.type) {
    case 'fix': {
      if (drill.seen) {
        const times = drill.seen.count > 1 ? ` \u00B7 in ${drill.seen.count} of your sentences` : '';
        return `From what you said: ${quote(drill.seen.said)} \u2192 ${quote(drill.seen.better)}${times}`;
      }
      const example = content.lessons[drill.key].examples[0];
      return `${content.lessons[drill.key].examples.length} examples \u00B7 ${quote(example.wrong)} \u2192 ${quote(example.right)}`;
    }
    case 'filler':
      return `Talk for 30 seconds without ${quote(drill.word)}, and see how many slip out.`;
    case 'vocab': {
      const entry = content.vocab.find((v) => v.word === drill.word);
      return `Try: ${entry.swaps.slice(0, 3).map((s) => s.word).join(', ')}.`;
    }
    case 'delivery':
      return 'Talk for about 30 seconds and see your pace, pauses and pitch. Measured in your browser, never uploaded.';
    case 'say':
      return `${drill.word.respelling.toLowerCase()} \u00B7 ${drill.word.tip.split('. ')[0].replace(/\.$/, '')}.`;
    default:
      return '';
  }
}

// ---- Where today's session stands ------------------------------------------------------------------------------

/** What the start button should say and do, given what the speaker already did today. */
export function sessionOffer(all, progress) {
  const total = all.length;
  const left = all.filter((d) => !progress.passed.includes(d.id));
  let kind;
  let drills;
  if (!total || !progress.started) [kind, drills] = ['start', all];
  else if (!left.length) [kind, drills] = ['done', all];
  else [kind, drills] = [progress.finished ? 'retry' : 'resume', left];

  const minutes = Math.max(2, drills.length * 2);
  const passed = total - (kind === 'done' ? 0 : drills.length);
  const plural = (n, one, many) => (n === 1 ? one : many);
  return {
    kind,
    drills,
    total,
    button: { start: "Start today's session", resume: 'Resume session', retry: drills.length === 1 ? 'Retry the one you missed' : `Retry the ${drills.length} you missed`, done: 'Go again' }[kind],
    shortButton: { start: 'Start session', resume: 'Resume', retry: 'Retry', done: 'Go again' }[kind],
    headline: {
      start: `${drills.length} ${plural(drills.length, 'thing', 'things')} to work on, about ${Math.max(minutes, 7)} minutes`,
      resume: 'Pick up where you left off',
      retry: `${drills.length} ${plural(drills.length, 'thing', 'things')} still to get right`,
      done: "Today's session is done",
    }[kind],
    detail: {
      start: drills.map((d) => d.title).join('  \u00B7  '),
      resume: `${passed} of ${total} done. About ${minutes} minutes left.`,
      retry: `${passed} of ${total} passed. Go for a score of ${PASS_MARK} or more on the rest.`,
      done: `All ${total} passed. Go again whenever you want more practice.`,
    }[kind],
  };
}

// The slips someone repeats, found from what they said. Ported from the Mac app's CoachingPlan: slips are grouped so
// "Fewer or less" and "less people" count as one pattern, and the few that come up most become lessons to practise.

/** Most patterns worked on at once, so the advice stays easy to act on. */
export const PATTERN_LIMIT = 3;
/** A sentence needs this many words before it is worth asking the coach about. */
export const MIN_WORDS_FOR_SLIPS = 6;

const slug = (text) => text.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-+|-+$/g, '') || 'other';

/** Maps a slip to a pattern key and a readable title. Unknown rules keep their own wording. */
export function category(issue) {
  const text = `${issue.rule || ''} ${issue.said || ''} ${issue.better || ''}`.toLowerCase();
  if (text.includes('fewer') || text.includes('less ') || text.includes('less,')) return ['fewer-less', 'Fewer or less'];
  if (text.includes('article') || text.includes('a few') || String(issue.said || '').toLowerCase().includes('the today')) return ['articles', 'Articles: a, an, the'];
  if (text.includes('agreement') || text.includes('pronoun')) return ['agreement', 'Subject and verb agreement'];
  if (text.includes('tense')) return ['tense', 'Past and present tense'];
  if (text.includes('preposition')) return ['prepositions', 'Prepositions'];
  if (text.includes('adverb') || text.includes('word order') || text.includes('placing')) return ['word-order', 'Word order'];
  const rule = String(issue.rule || '').trim();
  const title = rule ? rule[0].toUpperCase() + rule.slice(1) : issue.kind === 'wording' ? 'Wording' : 'Grammar';
  return [slug(title), title];
}

/**
 * The most repeated slips across these log entries: [{ key, title, kind, count, examples: [{ said, better, sentence }] }],
 * most sentences first. `count` is how many sentences had the slip.
 */
export function patternsOf(entries, limit = PATTERN_LIMIT) {
  const groups = new Map();
  for (const entry of entries) {
    for (const issue of entry.issues || []) {
      const [key, title] = category(issue);
      const group = groups.get(key) || { key, title, kind: issue.kind, sentences: new Set(), examples: [] };
      group.sentences.add(entry.at);
      if (!group.examples.some((e) => e.said.toLowerCase() === issue.said.toLowerCase())) {
        group.examples.push({ said: issue.said, better: issue.better, sentence: entry.said });
      }
      groups.set(key, group);
    }
  }
  return [...groups.values()]
    .map((g) => ({ key: g.key, title: g.title, kind: g.kind, count: g.sentences.size, examples: g.examples.slice(0, 3) }))
    .sort((a, b) => b.count - a.count || (a.key < b.key ? -1 : 1))
    .slice(0, limit);
}

/** Entries that are free speech worth checking, and have not been checked yet. */
export const unchecked = (entries) =>
  entries.filter((e) => e.type === 'try' && e.said && !e.issues && (e.words || 0) >= MIN_WORDS_FOR_SLIPS);

/**
 * Puts the coach's written lessons next to the hand-written ones, so a slip with no built-in lesson can still be
 * practised. A hand-written lesson is never replaced. `content.builtIn` remembers which keys those are.
 */
export function mergeLessons(content, written) {
  if (!content.builtIn) content.builtIn = new Set(Object.keys(content.lessons));
  for (const key of Object.keys(content.lessons)) if (!content.builtIn.has(key) && !written[key]) delete content.lessons[key];
  for (const [key, lesson] of Object.entries(written)) {
    if (!content.builtIn.has(key) && lesson?.rule && lesson.examples?.length && lesson.practice?.length) content.lessons[key] = lesson;
  }
}

/** The patterns that have a lesson ready, as the plan wants them: [{ key, count, said, better }]. */
export function readyPatterns(entries, content) {
  return patternsOf(entries)
    .filter((p) => content.lessons[p.key])
    .map((p) => ({ key: p.key, count: p.count, said: p.examples[0].said, better: p.examples[0].better }));
}

/** Patterns that still need a lesson written: no hand-written one and none saved yet. */
export const needingLessons = (entries, content) => patternsOf(entries).filter((p) => !content.lessons[p.key]);

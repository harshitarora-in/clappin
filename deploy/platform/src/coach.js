// The coach: finds grammar and wording slips in a sentence, and writes a short lesson for a slip someone repeats.
// Same prompts as the Mac app (AIService.swift), so both apps coach the same way. Replies are checked here, so a
// caller only ever gets clean, well-formed data, and nothing the person didn't say.

import { ApiError } from './azure.js';
import { chat, COACH_MODEL } from './openrouter.js';

const ISSUE_SYSTEM = `You are an English speaking coach. You get what a person said, between <said> tags, and the cleaned version of it, between <clean> tags.
Find the real slips in how they spoke that are worth practising. Reply with only a JSON array, no other text.
Each item: {"kind": "grammar" or "wording", "said": "...", "better": "...", "rule": "..."}
- "grammar": agreement ("me and Sam is"), tense, articles, prepositions, wrong forms ("less people" should be "fewer people").
- "wording": a phrase that sounds unnatural or unclear in English, with a more natural way to say it.
- "said": the exact words from <said> that were wrong, as few words as possible, copied exactly.
- "better": those words fixed. It must fit in the same place in the sentence.
- "rule": the pattern in 3 to 6 plain words, such as "Subject and verb agreement" or "Fewer or less".
Skip: fillers (um, uh, like, basically), punctuation, capital letters, how numbers are written, self-corrections ("no, wait"), "new line" or "new paragraph", names, and words that look misheard by the speech recogniser (sound-alikes such as "then" for "than", "Mike" for "mic").
If a sentence is fine, or the only changes are on the skip list, return [].
Return at most 4 items, the most useful first. Do not invent mistakes that are not in <said>.`;

const LESSON_SYSTEM = `You are an English speaking coach for a busy professional whose first language is often Hindi. You get one slip they repeat, with examples of what they said and the fixed version.
Write a short lesson so they understand the reason and remember it. Reply with only a JSON object, no other text:
{"rule": "...", "why": "...", "trick": "...", "examples": [{"wrong": "...", "right": "..."}], "practice": ["..."]}
- "rule": the idea in one or two plain sentences. No grammar jargon without a plain example.
- "why": one or two sentences on why people slip here, so it stops feeling random.
- "trick": one or two sentences: a quick test or habit to use while speaking.
- "examples": exactly 3 wrong and right sentences about work. Do not reuse the user's own sentences.
- "practice": exactly 3 short sentences (6 to 12 words) that use the correct form, natural at work, to say out loud.
Keep everything simple, warm and direct. No markdown.`;

const text = (value) => (typeof value === 'string' ? value.trim() : '');

/** The text between the first `open` and the last `close`, parsed as JSON. Null when there is none or it is broken. */
function jsonBetween(reply, open, close) {
  const start = reply.indexOf(open);
  const end = reply.lastIndexOf(close);
  if (start < 0 || end <= start) return null;
  try {
    return JSON.parse(reply.slice(start, end + 1));
  } catch {
    return null;
  }
}

/** Keeps only slips whose "said" words really appear in the sentence, so nothing is invented. */
export function parseIssues(reply, said) {
  const items = jsonBetween(reply, '[', ']');
  if (!Array.isArray(items)) return [];
  const spoken = said.toLowerCase();
  const issues = [];
  for (const item of items) {
    const heard = text(item?.said).slice(0, 200);
    const better = text(item?.better).slice(0, 200);
    if (!heard || !better || heard.toLowerCase() === better.toLowerCase() || !spoken.includes(heard.toLowerCase())) continue;
    issues.push({
      kind: String(item?.kind || '').toLowerCase() === 'wording' ? 'wording' : 'grammar',
      said: heard,
      better,
      rule: text(item?.rule).slice(0, 80),
    });
    if (issues.length === 4) break;
  }
  return issues;
}

/** The lesson, or null when the reply is missing a rule, examples or practice sentences. */
export function parseLesson(reply) {
  const object = jsonBetween(reply, '{', '}');
  if (!object || typeof object !== 'object') return null;
  const examples = (Array.isArray(object.examples) ? object.examples : [])
    .map((item) => ({ wrong: text(item?.wrong).slice(0, 200), right: text(item?.right).slice(0, 200) }))
    .filter((item) => item.wrong && item.right)
    .slice(0, 3);
  const practice = (Array.isArray(object.practice) ? object.practice : []).map(text).filter(Boolean).map((s) => s.slice(0, 200)).slice(0, 3);
  const rule = text(object.rule).slice(0, 600);
  if (!rule || !examples.length || !practice.length) return null;
  return { rule, why: text(object.why).slice(0, 600), trick: text(object.trick).slice(0, 600), examples, practice };
}

/** Lists the slips in one sentence. `cleaned` is optional. */
export async function findIssues(said, cleaned, env, fetchImpl) {
  const user = `<said>${said}</said>\n<clean>${cleaned || said}</clean>`;
  const reply = await chat({ model: COACH_MODEL, system: ISSUE_SYSTEM, user, maxTokens: 700, temperature: 0.2, timeoutMs: 30_000, what: 'coach' }, env, fetchImpl);
  return parseIssues(reply, said);
}

/** Writes a lesson for a slip: { title, kind, examples: [{ said, better }] }. */
export async function writeLesson({ title, kind, examples }, env, fetchImpl) {
  const seen = examples.map((e) => `- said: ${e.said} | better: ${e.better}`).join('\n');
  const user = `Slip: ${title}\nKind: ${kind === 'wording' ? 'Wording' : 'Grammar'}\nWhat they said:\n${seen}`;
  const reply = await chat({ model: COACH_MODEL, system: LESSON_SYSTEM, user, maxTokens: 1200, temperature: 0.4, timeoutMs: 40_000, what: 'coach' }, env, fetchImpl);
  const lesson = parseLesson(reply);
  if (!lesson) throw new ApiError('bad_response', 'The coach sent a lesson that could not be read.');
  return lesson;
}

// The demo: scripted tries that show what a real session looks like, so the whole flow can be seen without a
// microphone, a key or even speech support. The scores here are examples, not a measurement of anyone's voice.

const mean = (phonemes) => Math.round(phonemes.reduce((sum, [, score]) => sum + score, 0) / phonemes.length);

// Sounds with a score, in word order. "th" and the soft "uh" are the usual trouble for Indian-English speakers.
const FIRST_TRY = [['s', 94], ['ax', 58], ['k', 100], ['ih', 76], ['th', 12], ['er', 96]];
const BETTER = [['s', 98], ['ax', 82], ['k', 100], ['ih', 94], ['th', 90], ['er', 97]];
const GOOD = [['s', 98], ['ax', 80], ['k', 100], ['ih', 92], ['th', 88], ['er', 96]];

function result(reference, target, phonemes, prosody = null) {
  const accuracy = mean(phonemes);
  return {
    recognized: reference,
    accuracy,
    completeness: 100,
    words: [{ word: target.toLowerCase(), accuracy, error: 'None', phonemes: phonemes.map(([phoneme, score]) => ({ phoneme, accuracy: score })) }],
    prosody,
  };
}

const MESSY_TALK =
  'Um so yesterday I basically reviewed the roadmap with the design team and you know we actually agreed to ship the new onboarding flow, like, next week after one more round of testing';
const CLEAN_TALK =
  'Yesterday I reviewed the roadmap with the design team and we agreed to ship the new onboarding flow next week after one more round of testing';

/** The next scripted try for the session's current step. Every other word needs a second go, to show the retry path. */
export function demoAttempt(session) {
  const tries = session.repState.tries;
  if (session.drill.kind === 'talk') return { transcript: tries === 0 ? MESSY_TALK : CLEAN_TALK };

  const target = session.targetWord;
  const reference = session.reference;
  const needsRetry = session.index % 2 === 0;

  if (session.rep === 0) {
    const phonemes = needsRetry ? (tries === 0 ? FIRST_TRY : BETTER) : GOOD;
    return { transcript: target, azure: result(reference, target, phonemes) };
  }
  const prosody = tries === 0 ? { score: 71, monotone: true, unexpectedBreaks: [], missingBreaks: [] } : { score: 91, monotone: false, unexpectedBreaks: [], missingBreaks: [] };
  return { transcript: reference, azure: result(reference, target, tries === 0 ? GOOD : BETTER, prosody) };
}

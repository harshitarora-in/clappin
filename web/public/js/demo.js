// The demo: scripted tries that show what a real session looks like, so the whole flow can be seen without a
// microphone, a key or even speech support. The scores here are examples, not a measurement of anyone's voice.

import { tokens } from './coach.js';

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
  'Um so yesterday I basically reviewed the roadmap with the design team and you know we actually agreed to ship the new onboarding flow, like, next week after one more round of testing and um a few other things as well';
const CLEAN_TALK =
  'Yesterday I reviewed the roadmap with the design team and we agreed to ship the new onboarding flow next week after one more round of testing and a few other small things as well';

/** A spoken-looking delivery measurement, so the Delivery drill can be shown without a microphone. */
function deliveryStats() {
  const activity = [1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1, 0, 1, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 1, 1, 1, 1, 1, 1, 1, 1].map(Boolean);
  const contour = activity.map((on, i) => (on ? Math.sin(i / 3) * 2.2 + (i % 7 === 0 ? 1.2 : 0) : null));
  return {
    duration: 34, span: 33.5, speaking: 29, pauseCount: 3, longPauseCount: 0, longestPause: 0.8, pauseShare: 0.1,
    pitchRange: 5, endingsChecked: 4, risingEnds: 1, fade: -2, level: -28, words: 71, activity, contour,
  };
}

/**
 * The next scripted try for the runner's current step. `attempt` counts the tries made on this step, starting at 0.
 * Every other drill needs a second go, to show the retry path.
 */
export function demoAttempt(runner, attempt) {
  const { drill, rep } = runner;
  const retryDrill = runner.step.index % 2 === 0;

  switch (drill.type) {
    case 'fix':
      return { transcript: retryDrill && runner.phase.index === 0 && attempt === 0 ? rep.said : rep.target };
    case 'filler':
      return { transcript: attempt === 0 ? MESSY_TALK : CLEAN_TALK };
    case 'vocab': {
      const entry = runner.content.vocab.find((v) => v.word === drill.word);
      const swap = (entry.swaps.find((s) => !/\s/.test(s.word)) || {}).word || ''; // a phrase would not fit the slot, so cut instead
      const sentence = rep.target.split(/\s+/).map((w) => (tokens(w)[0] === tokens(drill.word)[0] ? swap : w)).filter(Boolean).join(' ');
      return { transcript: sentence };
    }
    case 'delivery':
      return { transcript: CLEAN_TALK, delivery: deliveryStats() };
    case 'say': {
      const target = drill.word.word;
      if (runner.phase.index === 0) {
        const phonemes = retryDrill ? (attempt === 0 ? FIRST_TRY : BETTER) : GOOD;
        return { transcript: target, azure: result(rep.target, target, phonemes) };
      }
      const prosody = attempt === 0 ? { score: 71, monotone: true, unexpectedBreaks: [], missingBreaks: [] } : { score: 91, monotone: false, unexpectedBreaks: [], missingBreaks: [] };
      return { transcript: rep.target, azure: result(rep.target, target, attempt === 0 ? GOOD : BETTER, prosody) };
    }
    default:
      return { transcript: '' };
  }
}

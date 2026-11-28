// One practice session: a few words (each said alone, then in a sentence) and a short talk with no fillers.
// This mirrors the macOS SessionRunner: two misses and the answer is shown, 75 is a pass, and a pass can be improved.
// It holds the rules only. Recording and drawing live elsewhere, so it can be tested on its own.

import { PASS_MARK, tokens, findWord, judgeScored, insights, headline, prosodyAdvice, prosodyHeadline, fillersIn, segments, fillerCounts } from './coach.js';

export const MISSES_BEFORE_ANSWER = 2;
export const MIN_TALK_WORDS = 12;
/** Fillers per 100 words that still counts as a pass. */
export const FILLER_PASS_PER_100 = 3;

export const TALK_PROMPT = 'Tell me about your last working day, for about twenty seconds. Try not to say um, uh, basically, actually or you know.';

const emptyRep = () => ({ best: null, clear: false, tries: 0, done: false });

export class Session {
  /**
   * @param words    entries of shared/words.json to practise
   * @param options  sounds: shared/sounds.json; scored: whether sound-by-sound scores are available; talk: add the filler drill
   */
  constructor(words, { sounds = {}, scored = false, talk = true } = {}) {
    this.sounds = sounds;
    this.scored = scored;
    this.drills = words.map((word) => ({ kind: 'say', label: word.word, word }));
    if (talk) this.drills.push({ kind: 'talk', label: 'Talk without fillers' });
    this.state = this.drills.map((drill) => ({ reps: Array.from({ length: drill.kind === 'say' ? 2 : 1 }, emptyRep) }));
    this.index = 0;
    this.rep = 0;
    this.feedback = null;
    this.finished = this.drills.length === 0;
  }

  get drill() { return this.drills[this.index]; }
  get repState() { return this.state[this.index].reps[this.rep]; }
  get repCount() { return this.state[this.index].reps.length; }

  /** What the speaker has to say on this step. */
  get target() {
    const { drill } = this;
    if (drill.kind === 'talk') return TALK_PROMPT;
    return this.rep === 0 ? drill.word.word : drill.word.sentence;
  }

  /** The text the sound check scores against. Nothing for the talk drill. */
  get reference() { return this.drill.kind === 'say' ? this.target : null; }

  /** The word the scores are about, which is also the word inside the sentence. */
  get targetWord() { return this.drill.kind === 'say' ? this.drill.word.word : null; }

  // ---- Judging one try ------------------------------------------------------------------------------------------

  /**
   * @param attempt  { azure?: the sound check's result, transcript: what the browser heard or the typed text,
   *                   tooShort?: true, note?: why the sound check wasn't used }
   * @returns the feedback to show. It is also kept as `this.feedback`.
   */
  submit(attempt) {
    if (this.finished) return null;
    const rep = this.repState;
    if (attempt.tooShort) return (this.feedback = { outcome: 'short', counted: false });

    const wasClear = rep.clear;
    rep.tries += 1;
    const feedback = this.drill.kind === 'say' ? this.#judgeWord(attempt) : this.#judgeTalk(attempt);
    if (feedback.counted === false) {
      rep.tries -= 1;
      return (this.feedback = feedback);
    }

    if (feedback.outcome === 'clear') rep.clear = true;
    if (feedback.score != null) rep.best = Math.max(rep.best ?? 0, feedback.score);
    feedback.tries = rep.tries;
    feedback.best = rep.best;
    feedback.alreadyPassed = wasClear;
    // Two misses and the answer is shown. After a pass, an extra try never fails the step.
    feedback.reveal = !rep.clear && rep.tries >= MISSES_BEFORE_ANSWER;
    feedback.canContinue = rep.clear || feedback.reveal;
    feedback.canImprove = rep.clear && rep.best != null && rep.best < 95;
    this.feedback = feedback;
    return feedback;
  }

  #judgeWord(attempt) {
    const target = this.targetWord;
    const spoken = tokens(attempt.transcript);

    if (attempt.azure) {
      const detail = findWord(attempt.azure, target);
      const heard = tokens(attempt.azure.recognized);
      if (!detail) {
        // Azure marks a word it could not match as omitted. Show what it did hear, unless that is the same word.
        const sameWord = heard.length === 0 || (heard.length === 1 && heard[0] === target.toLowerCase());
        return { kind: 'sound', outcome: 'wrong', score: 0, scored: true, heard: sameWord ? '' : heard.join(' '), unheard: sameWord, found: [], note: attempt.note };
      }
      const outcome = judgeScored(detail);
      const found = insights(detail, this.sounds);
      const feedback = { kind: 'sound', outcome, score: Math.round(detail.accuracy), scored: true, heard: '', unheard: false, found, headline: headline(Math.round(detail.accuracy), found), note: attempt.note };
      if (this.rep === 1 && attempt.azure.prosody) {
        const prosody = attempt.azure.prosody;
        feedback.rhythm = { score: Math.round(prosody.score), headline: prosodyHeadline(prosody.score), advice: prosodyAdvice(prosody) };
      }
      return feedback;
    }

    // No sound check: judge by what the browser heard.
    if (spoken.length === 0) return { kind: 'sound', outcome: 'wrong', score: null, scored: false, heard: '', unheard: true, found: [], note: attempt.note };
    const matched = spoken.includes(target.toLowerCase());
    return { kind: 'sound', outcome: matched ? 'clear' : 'wrong', score: null, scored: false, heard: matched ? '' : spoken.join(' '), unheard: false, found: [], note: attempt.note };
  }

  #judgeTalk(attempt) {
    const text = String(attempt.transcript || '').trim();
    const words = tokens(text).length;
    if (words < MIN_TALK_WORDS) return { kind: 'talk', outcome: 'short', counted: false, words };
    const found = fillersIn(text);
    const per100 = Math.round((found.length / words) * 1000) / 10;
    const outcome = found.length === 0 || per100 <= FILLER_PASS_PER_100 ? 'clear' : 'wrong';
    return { kind: 'talk', outcome, score: null, scored: false, words, count: found.length, per100, counts: fillerCounts(found), segments: segments(text), note: attempt.note };
  }

  // ---- Moving on -------------------------------------------------------------------------------------------------

  /** Leaves the finished step for the next one. */
  advance() {
    this.repState.done = true;
    this.feedback = null;
    if (this.rep + 1 < this.repCount) {
      this.rep += 1;
    } else if (this.index + 1 < this.drills.length) {
      this.index += 1;
      this.rep = 0;
    } else {
      this.finished = true;
    }
  }

  /** Clears the feedback so the same step can be tried again. */
  retry() { this.feedback = null; }

  // ---- Results ---------------------------------------------------------------------------------------------------

  drillResult(i) {
    const reps = this.state[i].reps;
    const passed = reps.every((rep) => rep.clear);
    const scores = reps.map((rep) => rep.best).filter((best) => best != null);
    const score = scores.length ? Math.round(scores.reduce((a, b) => a + b, 0) / scores.length) : null;
    return { label: this.drills[i].label, kind: this.drills[i].kind, passed, score, started: reps.some((rep) => rep.tries > 0) };
  }

  summary() {
    const rows = this.drills.map((_, i) => this.drillResult(i));
    const passed = rows.filter((row) => row.passed).length;
    const scored = rows.filter((row) => row.score != null);
    const average = scored.length ? Math.round(scored.reduce((a, row) => a + row.score, 0) / scored.length) : null;
    return { rows, passed, total: rows.length, average, failed: this.drills.filter((_, i) => !rows[i].passed) };
  }
}

export { PASS_MARK };

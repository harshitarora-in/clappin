// Runs one coaching session: an overview, then for each drill a short lesson, a few tries and a recap, then a summary.
// A port of the Mac app's SessionRunner, so both behave the same: two misses and the answer is shown, 75 is a pass,
// and a pass can be improved. It holds the rules only. Recording and drawing live elsewhere, so it can be tested alone.

import { PASS_MARK, tokens, findWord, judgeScored, insights, headline, prosodyAdvice, prosodyHeadline, fillersIn, matches, vocabJudge, fillerLesson } from './coach.js';
import { enough, review } from './delivery.js';

export const MISSES_BEFORE_ANSWER = 2;

export class Runner {
  /**
   * @param drills   from plan.js
   * @param options  content: the shared lessons, vocab and words; title; isDaily; onEvent
   */
  constructor(drills, { content, title = "Today's session", isDaily = true, onEvent = () => {} } = {}) {
    this.drills = drills;
    this.content = content;
    this.title = title;
    this.isDaily = isDaily;
    this.onEvent = onEvent;

    this.step = { type: 'overview', index: 0 };
    this.phase = { type: 'lesson', index: 0 };
    this.reps = [];
    this.feedback = { type: 'none' };
    this.misses = 0;
    this.revealed = false;
    this.repDone = false;
    this.improving = false;
    this.best = null;
    this.passed = new Set();
    this.score = {}; // drill id -> { right, of }
    this.drillScore = {}; // drill id -> average clarity
    this.lastDelivery = null;
    this.repBest = {};
    this.matched = 0;
  }

  // ---- Where we are ---------------------------------------------------------------------------------------------

  get drill() { return this.step.type === 'drill' ? this.drills[this.step.index] : null; }
  get rep() { return this.phase.type === 'rep' ? this.reps[this.phase.index] : null; }
  get repNumber() { return this.phase.type === 'rep' ? this.phase.index + 1 : 0; }
  get isLastDrill() { return this.step.type !== 'drill' || this.step.index + 1 >= this.drills.length; }
  get acceptsSpeech() { return this.rep != null; }
  get triesLeft() { return Math.max(0, MISSES_BEFORE_ANSWER - this.misses); }
  get wantsDelivery() { return this.rep != null && this.drill.type === 'delivery'; }

  /** The lesson for a drill: curated for grammar, generic for fillers. */
  lesson(drill) {
    if (drill.type === 'fix') return this.content.lessons[drill.key];
    if (drill.type === 'filler') return fillerLesson(drill.word);
    return null;
  }

  get canAdvance() {
    if (this.phase.type === 'rep') return this.repDone || this.revealed;
    return true;
  }

  /** The try passed and a higher score is possible. Only offered when the sound check scored it. */
  get canImprove() {
    return this.repDone && !this.improving && this.drill?.type === 'say' && this.best != null && this.best < 95;
  }

  /** The last try didn't pass and the speaker can go again. */
  get needsRetry() {
    if (!this.rep || this.repDone) return false;
    const f = this.feedback;
    if (f.type === 'nothing' || f.type === 'tooShort') return true;
    if (f.type === 'heard') return !f.passed;
    return f.type === 'sound' || f.type === 'vocab';
  }

  // ---- Moving through ---------------------------------------------------------------------------------------------

  start() {
    this.step = this.drills.length ? { type: 'drill', index: 0 } : { type: 'summary', index: 0 };
    this.#enterDrill();
    this.onEvent({ type: 'started' });
  }

  /** Moves forward: from the lesson into the tries, between tries, into the recap, then to the next drill. */
  next() {
    if (!this.canAdvance) return;
    if (this.phase.type === 'lesson') return this.#beginPractice();
    if (this.phase.type === 'rep') {
      if (this.phase.index + 1 < this.reps.length) {
        this.phase = { type: 'rep', index: this.phase.index + 1 };
        return this.#resetRep();
      }
      return this.#finishDrill();
    }
    this.#moveOn();
  }

  /** Leaves the current drill without finishing it. */
  skip() {
    if (this.step.type === 'drill') this.#moveOn();
  }

  /** Clears the last result so the card is ready again. Misses are kept, so the answer still shows after two. */
  tryAgain() {
    if (this.rep && !this.repDone) this.feedback = { type: 'none' };
  }

  /** Goes again after a pass, for a higher score. The earlier pass still counts. */
  improve() {
    if (!this.canImprove) return;
    this.improving = true;
    this.feedback = { type: 'none' };
  }

  /** Lets the speaker try the same exercise again, for a delivery talk. */
  retry() {
    if (!this.rep) return;
    if (this.repDone) this.matched = Math.max(0, this.matched - 1);
    this.#resetRep();
  }

  beginHold() {
    if (this.rep && (!this.repDone || this.improving)) this.feedback = { type: 'listening' };
  }

  endHold() {
    if (this.feedback.type === 'listening') this.feedback = { type: 'checking' };
  }

  // ---- Judging a try ----------------------------------------------------------------------------------------------

  /**
   * @param attempt  { transcript, azure?: the sound check's result, delivery?: stats from delivery.js, tooShort?, note? }
   */
  receive(attempt) {
    const { drill, rep } = this;
    if (!drill || !rep || (this.repDone && !this.improving)) return;
    const text = String(attempt.transcript || '').trim();

    if (drill.type === 'delivery') {
      if (attempt.tooShort || !enough(attempt.delivery)) return this.#set({ type: 'tooShort' });
    } else if (attempt.tooShort || (!text && !attempt.azure)) {
      return this.#set({ type: 'nothing' });
    }

    switch (drill.type) {
      case 'fix':
        if (matches(text, rep.target)) {
          this.matched++;
          this.repDone = true;
          this.#set({ type: 'heard', heard: text, passed: true });
        } else {
          this.#miss();
          this.#set({ type: 'heard', heard: text, passed: false });
        }
        break;
      case 'filler': {
        const found = fillersIn(text);
        const count = found.filter((f) => f.word === drill.word.toLowerCase()).length;
        this.matched++;
        this.repDone = true;
        this.#set({ type: 'filler', heard: text, count, words: tokens(text).length, found });
        break;
      }
      case 'say':
        this.#judgeSound(text, attempt);
        break;
      case 'vocab': {
        const entry = this.content.vocab.find((v) => v.word === drill.word);
        const outcome = vocabJudge(text, entry, rep.target);
        if (outcome.kind === 'missed') this.#miss();
        else {
          this.matched++;
          this.repDone = true;
        }
        this.#set({ type: 'vocab', heard: text, outcome });
        break;
      }
      case 'delivery': {
        const stats = { ...attempt.delivery, words: tokens(text).length };
        this.lastDelivery = stats;
        this.matched++;
        this.repDone = true;
        this.#set({ type: 'delivery', stats, findings: review(stats) });
        break;
      }
      default:
    }
    this.onEvent({ type: 'try', drill, rep, feedback: this.feedback });
  }

  #judgeSound(text, attempt) {
    const word = this.rep.focus || this.rep.target;
    let detail = attempt.azure ? findWord(attempt.azure, word) : null;
    let spoken = text;
    // What was heard comes from the sound check only, never from the browser's text, so the two can't disagree.
    if (attempt.azure && !detail) {
      const said = String(attempt.azure.recognized || '').trim();
      const heardWord = tokens(said).join(' ');
      const targetWord = tokens(word).join(' ');
      spoken = !heardWord || heardWord === targetWord ? '' : said;
    }
    const scored = Boolean(attempt.azure);
    const outcome = scored ? judgeScored(detail) : tokens(text).includes(tokens(word)[0]) ? 'clear' : 'wrong';

    let score = null;
    if (detail) {
      score = Math.round(detail.accuracy);
      const index = this.phase.index;
      this.repBest[index] = Math.max(this.repBest[index] ?? 0, score);
      this.best = this.repBest[index];
    }
    const found = detail ? insights(detail, this.content.sounds) : [];
    // The right sounds aren't enough: the weight has to fall on the right beat too.
    const stress = attempt.stress || null;
    const stressOK = !stress || (stress.verdict !== 'wrong' && stress.verdict !== 'flat');
    const feedback = { type: 'sound', heard: scored ? spoken : outcome === 'clear' ? '' : text, outcome, scored, detail, score, found, headline: detail ? headline(score, found) : '', note: attempt.note, stress };
    const prosody = attempt.azure?.prosody;
    if (this.phase.index === 1 && (prosody || attempt.emphasis)) {
      feedback.rhythm = {
        score: prosody ? Math.round(prosody.score) : null,
        headline: prosody ? prosodyHeadline(prosody.score) : '',
        advice: prosody ? prosodyAdvice(prosody) : [],
        emphasis: attempt.emphasis || null,
      };
    }
    this.#set(feedback);

    if (this.improving) {
      // Going again for a better score. The pass already counts, so a worse try doesn't undo it.
      this.improving = false;
      return;
    }
    if (outcome === 'clear' && stressOK) {
      this.matched++;
      this.repDone = true;
    } else {
      this.#miss();
    }
  }

  // ---- Internals --------------------------------------------------------------------------------------------------

  #set(feedback) { this.feedback = feedback; }

  #miss() {
    this.misses++;
    if (this.misses >= MISSES_BEFORE_ANSWER) this.revealed = true;
  }

  #enterDrill() {
    this.phase = { type: 'lesson', index: 0 };
    this.reps = [];
    this.repBest = {};
    this.matched = 0;
    this.#resetRep();
  }

  #beginPractice() {
    this.reps = this.#buildReps(this.drill);
    this.repBest = {};
    this.matched = 0;
    if (!this.reps.length) return this.#finishDrill();
    this.phase = { type: 'rep', index: 0 };
    this.#resetRep();
  }

  #finishDrill() {
    const { drill } = this;
    this.score[drill.id] = { right: this.matched, of: this.reps.length };
    if (drill.type === 'say' && this.reps.length && Object.keys(this.repBest).length === this.reps.length) {
      // Pronunciation is judged on clarity: the average best score over the tries must reach the pass mark.
      const average = Math.floor(Object.values(this.repBest).reduce((a, b) => a + b, 0) / this.reps.length);
      this.drillScore[drill.id] = average;
      if (average >= PASS_MARK) this.passed.add(drill.id);
    } else if (this.matched > 0 && this.matched * 100 >= PASS_MARK * Math.max(this.reps.length, 1)) {
      this.passed.add(drill.id);
    }
    this.phase = { type: 'recap', index: 0 };
    this.feedback = { type: 'none' };
    this.onEvent({ type: 'drillFinished', id: drill.id, passed: this.passed.has(drill.id) });
  }

  #moveOn() {
    const index = this.step.index;
    this.step = index + 1 < this.drills.length ? { type: 'drill', index: index + 1 } : { type: 'summary', index: 0 };
    this.#enterDrill();
    if (this.step.type === 'summary') this.onEvent({ type: 'summary' });
  }

  #resetRep() {
    this.misses = 0;
    this.revealed = false;
    this.repDone = false;
    this.improving = false;
    this.best = this.phase.type === 'rep' ? (this.repBest[this.phase.index] ?? null) : null;
    this.feedback = { type: 'none' };
  }

  #buildReps(drill) {
    switch (drill.type) {
      case 'fix': {
        const lesson = this.content.lessons[drill.key];
        const reps = [];
        if (lesson.examples[0]) reps.push({ target: lesson.examples[0].right, said: lesson.examples[0].wrong, label: 'Try this one' });
        for (const sentence of lesson.practice.slice(0, 2)) reps.push({ target: sentence, said: null, label: 'Another one' });
        return reps;
      }
      case 'filler':
        return [{ target: '', said: null, label: 'Talk' }];
      case 'say':
        return [
          { target: drill.word.word, said: null, label: 'The word', focus: drill.word.word },
          { target: drill.word.sentence, said: null, label: 'In a sentence', focus: drill.word.word },
        ];
      case 'vocab': {
        const entry = this.content.vocab.find((v) => v.word === drill.word);
        return [
          { target: drill.sample, said: null, label: 'Try this one', focus: drill.word },
          ...entry.clozes.slice(1, 3).map((target) => ({ target, said: null, label: 'Another one', focus: drill.word })),
        ];
      }
      case 'delivery':
        return [{ target: drill.topic, said: null, label: 'Talk' }];
      default:
        return [];
    }
  }

  // ---- Summary ----------------------------------------------------------------------------------------------------

  get summary() {
    const total = this.drills.length;
    const done = this.drills.filter((d) => this.passed.has(d.id)).length;
    return { total, done, missed: this.drills.filter((d) => !this.passed.has(d.id)) };
  }
}

// Wires the page together: loads the content, decides which screen to show, records tries and hands them to the runner.

import { Capture, MicError, support, holdKey, recognitionProblem, WORD_SECONDS, TALK_SECONDS } from './capture.js';
import { speak, stopSpeaking } from './speak.js';
import { loadContent, loadStatus } from './content.js';
import { profile, daily, log, days, lessons, seedSample, importTranscript, parseTranscript, saidText, SAMPLE_TRANSCRIPT } from './store.js';
import { dailyDrills, practiceList, sessionOffer, fillerDrill, fixDrill, sayDrill } from './plan.js';
import { Runner } from './runner.js';
import { analyze, paceOf } from './delivery.js';
import { measure } from './stress.js';
import { mergeLessons, readyPatterns, needingLessons, unchecked, MIN_WORDS_FOR_SLIPS } from './insights.js';
import { MIN_SENTENCE_WORDS } from './stats.js';
import { celebrate } from './celebrate.js';
import { fillersIn, fillerCounts, tokens } from './coach.js';
import { onboardingView, STEPS, stepIndex, canContinue, ACCENT_SAMPLE } from './onboarding.js';
import { shellView, guideSteps, captureLine } from './shell.js';
import { sessionView, feedbackHtml, holdLabel, stage } from './sessionview.js';
import { needsChrome } from './ui.js';
import { SHORTCUTS, customShortcut, RESERVED } from './shortcuts.js';

const root = document.getElementById('app');

const app = {
  content: null,
  status: { soundCheck: false, limits: null },
  profile: profile.get(),
  route: 'today',
  runner: null,
  offer: null,
  practice: [],
  mic: 'unknown', // unknown | granted | denied | unavailable
  canRecognize: support.recognition,
  canRecordFor: () => false,
  recording: false,
  busy: false,
  liveText: '',
  holdNote: '',
  ready: false,
  tryit: { text: '', listening: false, note: '' },
  recordingKey: false,
  wrapTidy: null, // the sentence in the Daily Wrap-up that is being tidied, or failed to be
  canCapture: false, // this browser can listen outside a session and write down what it hears
  capture: { state: 'idle', note: '', said: '' }, // idle | listening | busy | saved | note
  slips: { busy: false, note: '' }, // the coach reading the day's sentences for grammar and wording slips
  writing: new Set(), // slip patterns whose lesson is being written
  pasting: false, // the paste box in Settings > Demo data
  pasted: '',
  demoNote: '',
};

const capture = new Capture({
  onLimit: () => endTry(),
  onText: (text) => { app.liveText = text; paintLive(); },
  onReady: () => { app.ready = true; paint(); },
});
let detachKey = null;
let holdMode = null; // 'key' | 'pointer' | 'toggle': how the current try was started, so it ends the same way
let holding = false; // the speaker wants to be recording, even if the microphone is still opening

const update = (change) => {
  profile.set(change);
  app.profile = profile.get();
};

// ---- Loading -----------------------------------------------------------------------------------------------------

// The loading GIF stays up for at least this long, so a fast load doesn't flash it.
const PRELOAD_MS = 900;
const pause = (ms) => new Promise((done) => setTimeout(done, ms));

async function load() {
  const [[content, status]] = await Promise.all([Promise.all([loadContent(), loadStatus()]), pause(PRELOAD_MS)]);
  app.content = content;
  app.status = status;
  app.canRecordFor = (drill) => support.recorder && (drill.type === 'delivery' || status.soundCheck || support.recognition);
  app.canCapture = support.recorder && support.recognition && !needsChrome();
  try {
    const permission = await navigator.permissions?.query({ name: 'microphone' });
    if (permission?.state === 'granted') app.mic = 'granted';
    if (permission) permission.onchange = () => { app.mic = permission.state === 'granted' ? 'granted' : permission.state === 'denied' ? 'denied' : 'unknown'; };
  } catch {
    /* some browsers can't be asked: the first recording will find out */
  }
  bindKey();
  render();
}

function refreshPlan() {
  // Lessons the coach wrote for the speaker's own slips sit next to the built-in ones, and come first.
  mergeLessons(app.content, lessons.all());
  const personal = readyPatterns(log.all(), app.content);
  app.todays = dailyDrills(app.content, app.profile.goals, new Date(), personal);
  app.offer = sessionOffer(app.todays, daily.get());
  app.practice = practiceList(app.content, new Date(), personal);
}

// ---- Screens -----------------------------------------------------------------------------------------------------

function view() {
  if (!app.profile.onboarded) return 'onboarding';
  return app.runner ? 'session' : 'shell';
}

function render(scroll = true) {
  refreshPlan();
  const current = view();
  root.innerHTML = { onboarding: onboardingView, session: sessionView, shell: shellView }[current](app);
  root.dataset.view = current;
  if (scroll) window.scrollTo({ top: 0 });
  if (current === 'onboarding' && STEPS[app.profile.step].id === 'name') {
    const input = root.querySelector('#name-input');
    input?.focus();
    input?.setSelectionRange(input.value.length, input.value.length);
  }
}

/** Redraws just the stage, so the rail and scroll position stay put. */
function renderStage(scroll = false) {
  const el = root.querySelector('#stage');
  if (!el) return render(scroll);
  el.innerHTML = stage(app);
  if (scroll) window.scrollTo({ top: 0 });
}

// ---- Sessions ----------------------------------------------------------------------------------------------------

function startRunner(drills, { title = "Today's session", isDaily = true } = {}) {
  leaveSession();
  const runner = new Runner(drills, {
    content: app.content,
    title,
    isDaily,
    onEvent: (event) => onRunnerEvent(runner, event),
  });
  app.runner = runner;
  if (!isDaily) runner.start();
  render();
}

function onRunnerEvent(runner, event) {
  if (event.type === 'started' && runner.isDaily) daily.update((d) => { d.started = true; d.finished = false; });
  if (event.type === 'drillFinished') {
    const drill = runner.drills.find((d) => d.id === event.id);
    if (event.passed) daily.update((d) => { if (!d.passed.includes(event.id)) d.passed.push(event.id); });
    if (event.passed) days.add();
    log.add({ type: 'drill', id: event.id, title: drill.title, kind: drill.type, key: drill.key, passed: event.passed });
  }
  if (event.type === 'summary' && runner.isDaily) daily.update((d) => { d.finished = true; });
}

function leaveSession() {
  capture.abort();
  capture.close();
  stopSpeaking();
  app.runner = null;
  app.recording = false;
  app.busy = false;
  app.liveText = '';
  app.holdNote = '';
  holding = false;
}

// ---- Recording a try ---------------------------------------------------------------------------------------------

/** What the speaker is doing right now that listens: the shortcut test, or a try in a session. */
function context() {
  if (!app.profile.onboarded) return STEPS[app.profile.step].id === 'tryit' ? 'tryit' : null;
  if (app.runner) return app.runner.acceptsSpeech ? 'session' : null;
  return app.canCapture ? 'capture' : null; // outside a session: capture a sentence for the Wrap-up
}

/** Redraws the capture bar's words without replacing the button, which may be held. */
function paintCapture() {
  const bar = root.querySelector('#capture-bar');
  if (!bar) return;
  bar.dataset.state = app.capture.state;
  const button = bar.querySelector('[data-hold]');
  if (button) {
    button.classList.toggle('on', app.recording);
    button.disabled = app.busy;
    button.querySelector('#cap-label').textContent = app.recording ? 'Listening\u2026 let go to save' : 'Hold to capture';
  }
  const line = bar.querySelector('#capture-text');
  if (line) line.textContent = captureLine(app);
}

const isTalk = () => app.runner && ['filler', 'delivery'].includes(app.runner.drill?.type);

/** Updates the button and the feedback without redrawing, so a held button is not replaced while it is pressed. */
function paint() {
  const ctx = context();
  if (ctx === 'capture') return paintCapture();
  if (ctx === 'session') {
    const fb = root.querySelector('#fb');
    if (fb) fb.innerHTML = feedbackHtml(app);
    const button = root.querySelector('[data-hold]');
    if (button) {
      button.classList.toggle('on', app.recording);
      button.disabled = app.busy;
      button.querySelector('#hold-label').textContent = holdLabel(app);
    }
  } else if (ctx === 'tryit') {
    const box = root.querySelector('#tryit-box');
    if (box) {
      box.classList.toggle('live', app.tryit.listening);
      box.textContent = app.tryit.text || (app.tryit.listening ? 'Listening\u2026' : app.tryit.note || 'Your words will appear here.');
    }
    const button = root.querySelector('[data-hold]');
    if (button) {
      button.classList.toggle('on', app.recording);
      button.querySelector('#hold-label').textContent = app.recording ? 'Tap to stop' : 'Or tap here to talk';
    }
  }
}

function paintLive() {
  const ctx = context();
  if (ctx === 'capture') {
    const line = root.querySelector('#capture-text');
    if (line) line.textContent = app.liveText || 'Listening\u2026';
    return;
  }
  if (ctx === 'session') {
    const live = root.querySelector('#live');
    if (live) live.textContent = app.liveText;
  } else if (ctx === 'tryit') {
    const box = root.querySelector('#tryit-box');
    if (box && app.tryit.listening) box.textContent = app.liveText || 'Listening\u2026';
  }
}

async function beginTry(mode) {
  const ctx = context();
  if (!ctx || app.recording || app.busy) return;
  if (ctx === 'session') {
    const r = app.runner;
    if (r.revealed || (r.repDone && !r.improving) || !app.canRecordFor(r.drill)) return;
  }
  // The shortcut must not start listening while someone is typing in a box.
  if (ctx === 'capture' && document.activeElement?.matches?.('input, textarea, select, [contenteditable]')) return;
  holding = true;
  holdMode = mode;
  stopSpeaking();
  app.holdNote = '';
  try {
    await capture.open();
    app.mic = 'granted';
  } catch (error) {
    holding = false;
    app.mic = error instanceof MicError && error.code === 'denied' ? 'denied' : 'unavailable';
    app.holdNote = error instanceof MicError ? error.message : 'The microphone could not be opened.';
    if (ctx === 'tryit') app.tryit.note = app.holdNote;
    if (ctx === 'capture') app.capture = { state: 'note', note: app.holdNote, said: '' };
    return ctx === 'session' ? renderStage() : paint();
  }
  if (!holding) {
    // They let go while the permission prompt was open.
    app.holdNote = 'Microphone ready. Hold the button again and speak.';
    if (ctx === 'capture') app.capture = { state: 'note', note: app.holdNote, said: '' };
    return ctx === 'session' ? renderStage() : (ctx === 'tryit' && (app.tryit.note = app.holdNote), paint());
  }
  app.ready = false;
  capture.start({ maxSeconds: ctx === 'session' && isTalk() ? TALK_SECONDS : ctx === 'tryit' ? 20 : ctx === 'capture' ? TALK_SECONDS : WORD_SECONDS });
  app.recording = true;
  app.liveText = '';
  if (ctx === 'session') app.runner.beginHold();
  else if (ctx === 'capture') app.capture = { state: 'listening', note: '', said: '' };
  else Object.assign(app.tryit, { listening: true, text: '', note: '' });
  paint();
}

async function endTry() {
  holding = false;
  if (!app.recording) return;
  app.recording = false;
  app.busy = true;
  const ctx = context();
  const runner = app.runner;
  if (ctx === 'session') runner.endHold();
  else if (ctx === 'capture') app.capture = { state: 'busy', note: '', said: '' };
  else app.tryit.listening = false;
  paint();
  const take = await capture.stop();
  app.busy = false;

  if (ctx === 'capture') return finishCapture(take);

  if (ctx === 'tryit') {
    Object.assign(app.tryit, {
      listening: false,
      text: take.transcript,
      note: take.tooShort ? 'That was too short. Hold it a little longer.' : take.transcript ? '' : recognitionProblem(take.error) ? recognitionProblem(take.error) : support.recognition ? "I heard you, but couldn't make out words. Try again, a little louder." : "I recorded you. This browser can't write the words live, but your shortcut works.",
    });
    if (!take.tooShort) update({ shortcutTested: true });
    return render(false);
  }
  if (app.runner !== runner) return; // they left while it was being checked
  const attempt = await attemptFrom(runner, take);
  if (app.runner !== runner) return;
  // If the browser could not listen at all, say so, instead of asking for a louder voice.
  const problem = !take.transcript && !attempt.azure ? recognitionProblem(take.error) : null;
  app.holdNote = problem || '';
  runner.receive(attempt);
  noteAttempt(runner, attempt, take);
  renderStage();
  root.querySelector('#fb')?.scrollIntoView({ block: 'nearest', behavior: 'smooth' });
}

/**
 * Keeps one sentence said outside a session, so the Daily Wrap-up covers everything said while Clappin is open.
 * Fewer than three words is not a sentence, so it is not kept, and the speaker is told why.
 */
function finishCapture(take) {
  const text = take.transcript || '';
  const words = tokens(text).length;
  const note = (message) => { app.capture = { state: 'note', note: message, said: '' }; };
  if (take.tooShort) note('That was too short. Hold it a little longer and say a sentence.');
  else if (!words) note(recognitionProblem(take.error) || "I heard you, but couldn't make out words. Try again, a little louder.");
  else if (words < MIN_SENTENCE_WORDS) note(`I only caught \u201C${saidText(text)}\u201D. Say a full sentence, three words or more, so it counts for your Wrap-up.`);
  else {
    const seconds = Math.round(take.seconds || 0);
    const entry = { type: 'try', kind: 'capture', words, seconds, said: saidText(text) };
    const found = fillersIn(text);
    if (found.length) entry.fillers = Object.fromEntries(fillerCounts(found));
    if (words >= 12 && seconds >= 5) entry.pace = Math.round((words / seconds) * 60);
    const saved = log.add(entry);
    app.capture = { state: 'saved', note: '', said: entry.said };
    readSentence(saved.at);
  }
  if (!app.runner) render(false);
}

// ---- The coach: slips in what was said, and lessons for the ones that repeat -------------------------------------

const slipsChecking = new Set();
const lessonFailedAt = new Map();
const RETRY_AFTER_MS = 5 * 60_000;

async function postJson(path, payload) {
  const response = await fetch(path, { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(payload) });
  return { ok: response.ok, body: await response.json().catch(() => ({})) };
}

const limitedBy = (body) => ['visitor_hourly', 'daily_total', 'quota', 'token_hourly'].includes(body?.error);

/** Asks the coach for the grammar and wording slips in one saved sentence. Returns whether it was answered. */
async function checkSlips(at) {
  if (!app.status.coach || slipsChecking.has(at)) return false;
  const entry = log.all().find((e) => e.at === at);
  if (!entry?.said || entry.issues || (entry.words || 0) < MIN_WORDS_FOR_SLIPS) return false;
  slipsChecking.add(at);
  try {
    const { ok, body } = await postJson('/api/issues', { said: entry.said, cleaned: entry.cleaned });
    if (ok && Array.isArray(body.issues)) {
      log.update(at, { issues: body.issues });
      return true;
    }
    app.slips.note = limitedBy(body) ? 'The coach has reached its limit for now, so some sentences are not checked yet. Try again later.' : 'The coach could not be reached just now. Try again in a little while.';
  } catch {
    app.slips.note = 'The coach could not be reached just now. Try again in a little while.';
  } finally {
    slipsChecking.delete(at);
  }
  return false;
}

/** Writes a lesson for each repeated slip that has none yet, so it can be practised like a built-in one. */
async function prepareLessons() {
  if (!app.status.coach) return;
  const wanted = needingLessons(log.all(), app.content).filter((p) => !app.writing.has(p.key) && !(lessonFailedAt.get(p.key) > Date.now() - RETRY_AFTER_MS));
  if (!wanted.length) return;
  for (const p of wanted) app.writing.add(p.key);
  refreshCoachViews();
  await Promise.all(
    wanted.map(async (p) => {
      try {
        const { ok, body } = await postJson('/api/lesson', { title: p.title, kind: p.kind, examples: p.examples.map(({ said, better }) => ({ said, better })) });
        if (ok && body.lesson) lessons.set(p.key, { title: p.title, kind: p.kind, ...body.lesson });
        else {
          lessonFailedAt.set(p.key, Date.now());
          if (limitedBy(body)) app.slips.note = 'The coach has reached its limit for now. Your lessons will be written later.';
        }
      } catch {
        lessonFailedAt.set(p.key, Date.now());
      } finally {
        app.writing.delete(p.key);
      }
    }),
  );
  refreshCoachViews();
}

/** After a sentence is saved: look for slips in it, then write a lesson if one is now repeating. */
async function readSentence(at) {
  if (await checkSlips(at)) await prepareLessons();
  refreshCoachViews();
}

/** The Wrap-up button: reads every sentence of today that has not been read yet. */
async function readToday() {
  if (app.slips.busy) return;
  const waiting = unchecked(log.today()).slice(0, 8);
  if (!waiting.length) return;
  app.slips = { busy: true, note: '' };
  render(false);
  let answered = 0;
  for (const entry of waiting) if (await checkSlips(entry.at)) answered++;
  app.slips.busy = false;
  if (!answered && !app.slips.note) app.slips.note = 'The coach could not read those sentences just now.';
  render(false);
  await prepareLessons();
}

/** Redraws the screens that show slips and lessons, unless the speaker is in the middle of something. */
function refreshCoachViews() {
  if (app.runner || app.recording || app.busy || !app.profile.onboarded) return;
  render(false);
}

/** Turns a recording into what the runner judges: the sound check's scores when there are any, the transcript otherwise. */
async function attemptFrom(runner, take) {
  if (take.tooShort) return { tooShort: true };
  const { drill, rep } = runner;
  const attempt = { transcript: take.transcript };
  if (drill.type === 'delivery') {
    attempt.delivery = take.samples ? analyze(take.samples) : null;
    return attempt;
  }
  if (drill.type !== 'say' || !rep.target || !app.status.soundCheck || !take.wav) return attempt;
  try {
    const response = await fetch(`/api/assess?reference=${encodeURIComponent(rep.target)}`, { method: 'POST', headers: { 'Content-Type': 'audio/wav' }, body: take.wav });
    const body = await response.json();
    if (body.error === 'no_speech') return { ...attempt, azure: { recognized: '', accuracy: 0, completeness: 0, words: [], prosody: null } };
    if (!response.ok) throw new Error(body.error || 'failed');
    return { ...attempt, azure: body, ...measure(take.samples, body, { focus: rep.focus || rep.target, respelling: drill.word?.respelling, sentence: /\s/.test(rep.target.trim()) }) };
  } catch (error) {
    const limited = ['visitor_hourly', 'daily_total', 'quota'].includes(error.message);
    attempt.note = limited ? 'The sound check has reached its limit for now, so this was judged from what your browser heard.' : 'The sound check could not be reached, so this was judged from what your browser heard.';
    return attempt;
  }
}

/** Remembers a spoken try for the Progress screen. Typed text is not counted as speaking. */
function noteAttempt(runner, attempt, take) {
  if (attempt.typed || attempt.tooShort) return;
  const { drill, rep, feedback: f } = runner;
  const text = attempt.transcript || '';
  const words = tokens(text).length;
  const seconds = Math.round(take?.seconds || 0);
  if (!words && f.type !== 'delivery') return;
  const entry = { type: 'try', kind: drill.type, words, seconds };
  const found = fillersIn(text);
  if (found.length) entry.fillers = Object.fromEntries(fillerCounts(found));
  const pace = f.type === 'delivery' ? paceOf(f.stats) : words >= 12 && seconds >= 5 && ['filler'].includes(drill.type) ? (words / seconds) * 60 : null;
  if (pace) entry.pace = Math.round(pace);
  // Three words or more count as a sentence for the Daily Wrap-up. A single practice word does not.
  if (words >= MIN_SENTENCE_WORDS) entry.said = saidText(text);
  const saved = log.add(entry);
  // What you say freely in a talk is checked for grammar and wording slips. Drills that read a sentence aloud are not.
  if (entry.said && ['filler', 'delivery'].includes(drill.type)) readSentence(saved.at);
  if (f.type === 'sound' && f.detail) log.add({ type: 'clarity', word: rep.focus || rep.target, score: f.score });
}

// ---- Keys and pointers -------------------------------------------------------------------------------------------

function bindKey() {
  detachKey?.();
  detachKey = holdKey({ code: app.profile.shortcut.code, onDown: () => beginTry('key'), onUp: () => holdMode === 'key' && endTry() });
}

root.addEventListener('pointerdown', (event) => {
  const button = event.target.closest('[data-hold]');
  if (!button || button.disabled) return;
  event.preventDefault();
  if (button.hasAttribute('data-toggle')) return app.recording ? endTry() : beginTry('toggle');
  beginTry('pointer');
});
window.addEventListener('pointerup', () => holding && holdMode === 'pointer' && endTry());
window.addEventListener('pointercancel', () => holding && holdMode === 'pointer' && endTry());

// Recording a key of the speaker's own.
window.addEventListener(
  'keydown',
  (event) => {
    if (!app.recordingKey) return;
    event.preventDefault();
    event.stopPropagation();
    app.recordingKey = false;
    if (event.code !== 'Escape' && !RESERVED.has(event.code)) {
      update({ shortcut: SHORTCUTS.find((s) => s.code === event.code) || customShortcut(event), shortcutTested: false });
      bindKey();
    }
    render(false);
  },
  true,
);

// ---- Clicks ------------------------------------------------------------------------------------------------------

function stepTo(id) {
  update({ step: stepIndex(id) });
  render();
}

const toggleGoal = (id, redraw) => {
  const goals = [...app.profile.goals];
  const at = goals.indexOf(id);
  if (at >= 0) goals.splice(at, 1);
  else if (goals.length < 3) goals.push(id);
  update({ goals });
  redraw();
};

async function allowMic() {
  try {
    await capture.open();
    app.mic = 'granted';
  } catch (error) {
    app.mic = error instanceof MicError && error.code === 'denied' ? 'denied' : 'unavailable';
  }
  capture.close(); // the permission stays; the recording light goes out until a try needs it
  render(false);
}

function workDrill(target) {
  const { drill, key, word } = target.dataset;
  if (drill === 'filler') return fillerDrill(word);
  if (drill === 'fix') return app.content.lessons[key] ? fixDrill(app.content, key) : null;
  if (drill === 'say') {
    const entry = app.content.words.find((w) => w.word === word);
    return entry ? sayDrill(entry) : null;
  }
  return null;
}

root.addEventListener('click', (event) => {
  const target = event.target.closest('[data-action]');
  if (!target) return;
  const { action, id } = target.dataset;
  const r = app.runner;

  switch (action) {
    // Onboarding
    case 'ob-next': {
      if (!canContinue(app)) return;
      capture.abort();
      return update({ step: Math.min(STEPS.length - 1, app.profile.step + 1) }), render();
    }
    case 'ob-back': return update({ step: Math.max(0, app.profile.step - 1) }), render();
    case 'ob-edit': return stepTo(target.dataset.step);
    case 'ob-finish':
      capture.close();
      update({ onboarded: true });
      app.route = 'today';
      render();
      return celebrate();
    case 'demo-start': // sample data fills the boards. Practice is still live: your voice, real scores
      update({ name: 'Guest', goals: ['lead', 'accuracy'], onboarded: true, step: 0 });
      seedSample();
      app.demoNote = 'Added two weeks of sample practice. Remove it any time in Settings.';
      app.route = 'today';
      return render();
    case 'goal': return toggleGoal(id, () => render(false));
    case 'accent': return update({ accent: id }), render(false);
    case 'hear-accent': return speak(ACCENT_SAMPLE, { accent: id });
    case 'shortcut': {
      const chosen = SHORTCUTS.find((s) => s.code === target.dataset.code);
      update({ shortcut: chosen, shortcutTested: false });
      bindKey();
      return render(false);
    }
    case 'record-key': app.recordingKey = true; return render(false);
    case 'allow-mic': return allowMic();

    // Settings
    case 'accent-set': return update({ accent: id }), render(false);
    case 'goal-set': return toggleGoal(id, () => render(false));
    case 'shortcut-set': update({ shortcut: SHORTCUTS.find((s) => s.code === target.dataset.code) || app.profile.shortcut, shortcutTested: false }); bindKey(); return render(false);
    case 'record-key-settings': app.recordingKey = true; return render(false);
    case 'reset':
      if (!confirm('Clear your name, goals and practice history from this browser?')) return;
      profile.reset();
      app.profile = profile.get();
      app.route = 'today';
      bindKey();
      return render();

    // The shell
    case 'route': app.route = id; return render();
    case 'demo-settings': app.route = 'settings'; render(); return document.getElementById('demo-data')?.scrollIntoView({ block: 'start' });
    case 'start-daily': return startRunner(app.offer.drills, { isDaily: true });
    case 'practise': {
      const drill = app.practice.find((d) => d.id === id);
      return drill && startRunner([drill], { title: 'Practice', isDaily: false });
    }
    case 'work': {
      const drill = workDrill(target);
      return drill && startRunner([drill], { title: 'Practice', isDaily: false });
    }
    case 'seed-sample': seedSample(); app.demoNote = 'Added two weeks of sample practice. See it under Progress.'; return render(false);
    case 'clear-sample': log.clearDemo(); app.demoNote = 'Demo data removed.'; return render(false);
    case 'delete-log':
      if (!confirm('Delete every practice entry from this browser? This cannot be undone.')) return;
      log.clearAll();
      app.demoNote = '';
      return render(false);
    case 'guide-hide': update({ guideHidden: true }); return render(false);
    case 'guide-show': update({ guideHidden: false }); return render(false);
    case 'guide-go': {
      const step = guideSteps(app.profile).find((s) => s.id === id);
      if (!step) return;
      if (step.go) { app.route = step.go; return render(); }
      return startRunner(app.offer.drills, { isDaily: true });
    }
    case 'rerun-onboarding': update({ onboarded: false, step: 0, shortcutTested: false }); return render();
    case 'choose-file': return document.getElementById('demo-file')?.click();
    case 'paste-open': app.pasting = true; return render(false);
    case 'paste-close': app.pasting = false; return render(false);
    case 'paste-sample': app.pasted = SAMPLE_TRANSCRIPT; return render(false);
    case 'paste-add': {
      const added = importTranscript(app.pasted);
      app.pasting = false;
      app.pasted = '';
      app.demoNote = added ? `Added ${added} ${added === 1 ? 'entry' : 'entries'} from today. See them under Progress.` : 'Nothing to add. Try a longer text.';
      return render(false);
    }
    case 'wrap-sample': {
      const added = importTranscript(SAMPLE_TRANSCRIPT);
      app.demoNote = `Added ${added} sample ${added === 1 ? 'entry' : 'entries'} from today. Remove them any time in Settings.`;
      return render(false);
    }
    case 'wrap-tidy': return tidySentence(target.dataset.at);
    case 'find-slips': return readToday();
    case 'hear': return speak(target.dataset.say, { accent: app.profile.accent, slow: Boolean(target.dataset.slow) });

    // In a session
    case 'runner-start': r.start(); return renderSessionAll();
    case 'runner-next': r.next(); return renderSessionAll();
    case 'skip-drill': r.skip(); return renderSessionAll();
    case 'tidy': return tidyUp();
    case 'runner-retry': r.retry(); return renderStage();
    case 'improve': r.improve(); return renderStage();
    case 'retry-drill': {
      const drill = r.drills.find((d) => d.id === id);
      return drill && startRunner([drill], { title: 'Practice', isDaily: false });
    }
    case 'retry-missed': return startRunner(r.summary.missed, { title: r.title, isDaily: r.isDaily });
    case 'session-done':
    case 'exit-session': leaveSession(); app.route = 'today'; return render();
    default:
  }
});

/** The rail and the stage both change when the session moves on. */
function renderSessionAll() {
  render();
}

/** Asks the server for a cleaner way to say what the speaker just said. Shown under that try only. */
async function tidyUp() {
  const heard = app.runner?.feedback?.heard;
  if (!heard) return;
  app.tidy = { source: heard, state: 'busy' };
  renderSessionAll();
  try {
    const response = await fetch('/api/cleanup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text: heard }),
    });
    const body = await response.json().catch(() => ({}));
    app.tidy = response.ok && body.text
      ? { source: heard, state: 'done', text: body.text }
      : { source: heard, state: 'error', message: body.message || 'Tidying up is not available right now.' };
  } catch {
    app.tidy = { source: heard, state: 'error', message: 'Could not reach Clappin. Check your connection and try again.' };
  }
  renderSessionAll();
}

/** Asks the server to tidy one sentence of today's Wrap-up, and keeps the answer with that sentence. */
async function tidySentence(at) {
  const entry = log.all().find((e) => e.at === at);
  if (!entry?.said || app.wrapTidy?.state === 'busy') return;
  app.wrapTidy = { at, state: 'busy' };
  render(false);
  try {
    const response = await fetch('/api/cleanup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text: entry.said }),
    });
    const body = await response.json().catch(() => ({}));
    if (response.ok && body.text) {
      log.update(at, { cleaned: saidText(body.text) });
      app.wrapTidy = null;
    } else {
      app.wrapTidy = { at, state: 'error', message: body.message || 'Tidying up is not available right now.' };
    }
  } catch {
    app.wrapTidy = { at, state: 'error', message: 'Could not reach Clappin. Check your connection and try again.' };
  }
  if (app.route === 'wrapup' && !app.runner) render(false);
}

root.addEventListener('input', (event) => {
  const el = event.target;
  if (el.id === 'paste-text') {
    app.pasted = el.value;
    const add = root.querySelector('[data-action="paste-add"]');
    const count = parseTranscript(app.pasted).length;
    if (add) {
      add.disabled = !count;
      add.textContent = count ? `Add ${count} ${count === 1 ? 'entry' : 'entries'}` : 'Add';
    }
  }
  if (el.id === 'name-input' || el.id === 'settings-name') {
    update({ name: el.value });
    const next = root.querySelector('[data-continue]');
    if (next) next.disabled = !canContinue(app);
    const hello = root.querySelector('.bubble strong');
    if (hello && el.id === 'name-input') hello.textContent = el.value.trim() ? `Nice to meet you, ${el.value.trim()}.` : 'Nice to meet you.';
  }
  if (el.id === 'custom-goal') {
    update({ customGoal: el.value });
    const next = root.querySelector('[data-continue]');
    if (next) next.disabled = !canContinue(app);
  }
});

root.addEventListener('change', async (event) => {
  if (event.target.id !== 'demo-file') return;
  const file = event.target.files?.[0];
  if (!file) return;
  if (file.size > 1_000_000) app.demoNote = 'That file is too big. Try one under 1 MB.';
  else {
    try {
      const added = importTranscript(await file.text());
      app.demoNote = added ? `Added ${added} ${added === 1 ? 'entry' : 'entries'} from ${file.name}. See them under Progress.` : 'No text found in that file.';
    } catch {
      app.demoNote = 'That file could not be read as text.';
    }
  }
  render(false);
});

root.addEventListener('keydown', (event) => {
  if (event.key === 'Enter' && event.target.id === 'name-input' && canContinue(app)) {
    update({ step: app.profile.step + 1 });
    render();
  }
  if ((event.key === 'Enter' || event.key === ' ') && event.target.matches?.('.accent[data-action]')) {
    event.preventDefault();
    event.target.click();
  }
});

root.addEventListener('submit', (event) => {
  if (event.target.dataset.form !== 'typed') return;
  event.preventDefault();
  const text = String(new FormData(event.target).get('text') || '');
  app.runner.receive({ transcript: text, typed: true });
  renderStage();
});

load().catch(() => {
  root.innerHTML = '<main class="load-fail"><h1>Clappin could not load its content.</h1><p>Refresh the page to try again.</p></main>';
});

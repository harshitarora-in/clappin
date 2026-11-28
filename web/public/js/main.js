// Wires the page together: loads the content, runs a session, records tries, and draws the screens.

import { Session } from './session.js';
import { Capture, MicError, support, holdRightCommand } from './capture.js';
import { speak, stopSpeaking } from './speak.js';
import { demoAttempt } from './demo.js';
import { prefs, history } from './store.js';
import { homeView, sessionView, summaryView, holdLabel } from './views.js';

const WORDS_PER_SESSION = 4;
const root = document.getElementById('app');

const app = {
  screen: 'home',
  mode: 'live', // live | demo
  words: [],
  sounds: {},
  soundCheck: false, // whether the server has a sound-check key
  canListen: support.recorder && (support.recognition || false),
  accent: prefs.get().accent,
  history: history.all(),
  session: null,
  summary: null,
  recording: false,
  busy: false,
  status: '',
};

const capture = new Capture({ onLimit: () => endTry() });
let detachKeys = null;
let holding = false; // the speaker wants to be recording, even if the microphone is still opening

// ---- Loading -----------------------------------------------------------------------------------------------------

async function load() {
  const [words, sounds, status] = await Promise.all([
    fetch('/shared/words.json').then((r) => r.json()),
    fetch('/shared/sounds.json').then((r) => r.json()),
    fetch('/api/status').then((r) => r.json()).catch(() => ({ soundCheck: { configured: false } })),
  ]);
  app.words = words;
  app.sounds = sounds;
  app.soundCheck = Boolean(status.soundCheck?.configured);
  // With the sound check on, a recording alone is enough. Without it, the browser has to write down what it heard.
  app.canListen = support.recorder && (app.soundCheck || support.recognition);
  render();
}

// ---- Screens -----------------------------------------------------------------------------------------------------

function render() {
  const view = app.screen === 'session' ? sessionView(app) : app.screen === 'summary' ? summaryView(app) : homeView(app);
  root.innerHTML = view;
  root.dataset.screen = app.screen;
  window.scrollTo({ top: 0 });
}

/** Today's words: the same four all day, a new four tomorrow. */
function todaysWords() {
  const day = Math.floor(Date.now() / 86_400_000);
  let seed = day * 2654435761;
  const random = () => {
    seed = (seed + 0x6d2b79f5) | 0;
    let t = Math.imul(seed ^ (seed >>> 15), 1 | seed);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
  const pool = [...app.words];
  for (let i = pool.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1));
    [pool[i], pool[j]] = [pool[j], pool[i]];
  }
  return pool.slice(0, WORDS_PER_SESSION);
}

function startSession(mode, words = todaysWords(), talk = true) {
  app.mode = mode;
  app.session = new Session(words, { sounds: app.sounds, scored: mode === 'demo' || app.soundCheck, talk });
  app.screen = 'session';
  app.status = '';
  app.recording = false;
  app.busy = false;
  detachKeys?.();
  detachKeys = holdRightCommand({ onDown: beginTry, onUp: endTry });
  render();
}

function leaveSession() {
  capture.abort();
  capture.close();
  stopSpeaking();
  detachKeys?.();
  detachKeys = null;
  holding = false;
  app.recording = false;
  app.busy = false;
}

function finish() {
  leaveSession();
  app.summary = app.session.summary();
  history.add({ passed: app.summary.passed, total: app.summary.total, average: app.summary.average, demo: app.mode === 'demo' });
  app.history = history.all();
  app.screen = 'summary';
  render();
}

// ---- Recording a try ---------------------------------------------------------------------------------------------

/** Updates the button and status without redrawing, so the held button is not replaced while it is pressed. */
function paintRecording() {
  const button = root.querySelector('[data-hold]');
  if (button) {
    button.classList.toggle('on', app.recording);
    button.disabled = app.busy;
    root.querySelector('#hold-label').textContent = holdLabel(app);
  }
  const status = root.querySelector('#status');
  if (status) status.textContent = app.status;
}

async function beginTry() {
  if (app.screen !== 'session' || app.mode === 'demo' || app.recording || app.busy || !app.canListen) return;
  holding = true;
  stopSpeaking();
  if (app.session.feedback) {
    app.session.retry();
    render();
  }
  try {
    await capture.open();
  } catch (error) {
    holding = false;
    app.status = error instanceof MicError ? error.message : 'The microphone could not be opened.';
    paintRecording();
    return;
  }
  if (!holding) {
    // They let go while the permission prompt was open.
    app.status = 'Microphone ready. Hold the button again and speak.';
    paintRecording();
    return;
  }
  capture.start();
  app.recording = true;
  app.status = '';
  paintRecording();
}

async function endTry() {
  holding = false;
  if (!app.recording) return;
  app.recording = false;
  app.busy = true;
  app.status = app.soundCheck && app.session.reference ? 'Checking your sounds\u2026' : 'Checking\u2026';
  paintRecording();
  const take = await capture.stop();
  const attempt = await attemptFrom(take);
  app.busy = false;
  app.status = '';
  app.session.submit(attempt);
  render();
}

/** Turns a recording into what the session judges: the sound check's scores when available, the transcript otherwise. */
async function attemptFrom(take) {
  if (take.tooShort) return { tooShort: true };
  const attempt = { transcript: take.transcript };
  const reference = app.session.reference;
  if (!reference || !app.soundCheck || !take.wav) return attempt;
  try {
    const response = await fetch(`/api/assess?reference=${encodeURIComponent(reference)}`, { method: 'POST', headers: { 'Content-Type': 'audio/wav' }, body: take.wav });
    const body = await response.json();
    if (body.error === 'no_speech') return { ...attempt, azure: { recognized: '', accuracy: 0, completeness: 0, words: [], prosody: null } };
    if (!response.ok) throw new Error(body.error || 'failed');
    return { ...attempt, azure: body };
  } catch (error) {
    const limited = ['visitor_hourly', 'daily_total', 'quota'].includes(error.message);
    attempt.note = limited
      ? 'The sound check has reached its limit for now, so this was judged from what your browser heard.'
      : 'The sound check could not be reached, so this was judged from what your browser heard.';
    return attempt;
  }
}

// ---- Events ------------------------------------------------------------------------------------------------------

root.addEventListener('pointerdown', (event) => {
  const button = event.target.closest('[data-hold]');
  if (!button || button.disabled) return;
  event.preventDefault();
  if (button.hasAttribute('data-toggle')) {
    // Talking for twenty seconds: tap to start, tap to stop.
    app.recording ? endTry() : beginTry();
    return;
  }
  beginTry();
});
window.addEventListener('pointerup', () => {
  if (holding && !root.querySelector('[data-toggle]')) endTry();
});
window.addEventListener('pointercancel', () => holding && !root.querySelector('[data-toggle]') && endTry());

root.addEventListener('click', (event) => {
  const target = event.target.closest('[data-action]');
  if (!target) return;
  const action = target.dataset.action;
  const session = app.session;

  switch (action) {
    case 'start-live': return startSession('live');
    case 'start-demo': return startSession('demo');
    case 'to-mac': event.preventDefault(); return document.getElementById('mac')?.scrollIntoView({ behavior: 'smooth' });
    case 'accent': prefs.set({ accent: target.dataset.id }); app.accent = target.dataset.id; return render();
    case 'clear-history': history.clear(); app.history = []; return render();
    case 'hear': return speak(target.dataset.say, { accent: app.accent, slow: Boolean(target.dataset.slow) });
    case 'demo-try':
      session.submit(demoAttempt(session));
      return render();
    case 'retry': session.retry(); app.status = ''; return render();
    case 'next':
      session.advance();
      return session.finished ? finish() : render();
    case 'exit': leaveSession(); app.screen = 'home'; return render();
    case 'home': app.screen = 'home'; return render();
    case 'again-failed': {
      const failed = app.summary.failed;
      return startSession(
        app.mode,
        failed.filter((drill) => drill.kind === 'say').map((drill) => drill.word),
        failed.some((drill) => drill.kind === 'talk'),
      );
    }
    default:
  }
});

root.addEventListener('submit', (event) => {
  if (event.target.dataset.form !== 'typed') return;
  event.preventDefault();
  const text = new FormData(event.target).get('text');
  app.session.submit({ transcript: String(text || '') });
  render();
});

load().catch(() => {
  root.innerHTML = '<main class="home"><section class="card"><h1>Clappin could not load its content.</h1><p>Refresh the page to try again.</p></section></main>';
});

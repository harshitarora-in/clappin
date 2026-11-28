// What the page looks like. Every function here takes the app state and returns HTML. No listeners, no state changes.

import { PASS_MARK } from './coach.js';
import { ACCENTS } from './speak.js';
import { FILLER_PASS_PER_100 } from './session.js';

export const MAC_DOWNLOAD_URL = 'https://github.com/harshitarora-in/clappin/releases/latest';
export const REPO_URL = 'https://github.com/harshitarora-in/clappin';

const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
export const esc = (text) => String(text ?? '').replace(/[&<>"']/g, (c) => ESC[c]);

const quote = (text) => `\u201C${esc(text)}\u201D`;

/** "par-TIK-yuh-ler-lee": the beat to push is in capitals, so it is shown bold. */
function respelling(text) {
  return text
    .split('-')
    .map((part) => (part === part.toUpperCase() && /[A-Z]/.test(part) ? `<b>${esc(part.toLowerCase())}</b>` : esc(part)))
    .join('<span class="dash">\u00B7</span>');
}

/** The sentence with the word being practised marked. */
function sentenceWith(sentence, word) {
  const at = sentence.toLowerCase().indexOf(word.toLowerCase());
  if (at < 0) return esc(sentence);
  return `${esc(sentence.slice(0, at))}<mark>${esc(sentence.slice(at, at + word.length))}</mark>${esc(sentence.slice(at + word.length))}`;
}

const icon = {
  mic: '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3"/></svg>',
  speaker: '<svg viewBox="0 0 24 24" width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M4 9v6h4l5 4V5L8 9H4z"/><path d="M16.5 8.5a5 5 0 0 1 0 7"/></svg>',
  check: '<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M5 12.5l4.5 4.5L19 7.5"/></svg>',
  cross: '<svg viewBox="0 0 24 24" width="16" height="16" fill="none" stroke="currentColor" stroke-width="3" stroke-linecap="round" aria-hidden="true"><path d="M6 6l12 12M18 6L6 18"/></svg>',
};

const wordmark = '<img class="wordmark" src="/img/logo-wordmark.png" alt="Clappin" width="132">';

// ---- Pieces ------------------------------------------------------------------------------------------------------

function meter(score, label = 'Clarity') {
  return `
    <div class="meter-row">
      <div class="meter-head"><span>${label}</span><strong>${score}<small> / 100</small></strong></div>
      <div class="meter" role="img" aria-label="${label} ${score} out of 100, pass mark ${PASS_MARK}">
        <div class="meter-fill ${score >= PASS_MARK ? 'pass' : 'short'}" style="width:${Math.max(2, score)}%"></div>
        <span class="meter-mark" style="left:${PASS_MARK}%"></span>
      </div>
      <div class="meter-foot"><span style="left:${PASS_MARK}%">Pass ${PASS_MARK}</span></div>
    </div>`;
}

function insightCards(found) {
  return found
    .map(
      (item) => `
      <div class="insight">
        <div class="insight-top"><strong>${esc(item.sound)}</strong><span class="level level-${item.level}">${esc(item.label)}</span></div>
        <p class="muted">${esc(item.place[0].toUpperCase() + item.place.slice(1))}.</p>
        <p>${esc(item.how)}</p>
        <button class="link" data-action="hear" data-say="${esc(item.example)}">${icon.speaker} Hear \u201C${esc(item.example)}\u201D</button>
      </div>`,
    )
    .join('');
}

function rhythmCard(rhythm) {
  return `
    <div class="rhythm">
      ${meter(rhythm.score, 'Rhythm')}
      <p><strong>${esc(rhythm.headline)}</strong></p>
      ${rhythm.advice.map((line) => `<p>${esc(line)}</p>`).join('')}
    </div>`;
}

const notice = (text) => (text ? `<p class="note">${esc(text)}</p>` : '');

// ---- Feedback ----------------------------------------------------------------------------------------------------

function soundFeedback(app, fb) {
  const { session } = app;
  const word = session.targetWord;
  if (fb.outcome === 'wrong' && (fb.unheard || fb.heard)) {
    const body = fb.unheard
      ? `<p><strong>I couldn\u2019t make that word out.</strong></p><p>Say it a little slower and a bit closer to the mic.</p>`
      : `<p><strong>That was a different word.</strong></p><p>I heard ${quote(fb.heard)}. The word is ${quote(word)}.</p>`;
    return `<div class="card feedback bad">${body}${notice(fb.note)}</div>`;
  }
  const verdict = { clear: ['Clear', 'good'], unsure: ['Close', 'warn'], wrong: ['Not quite', 'bad'] }[fb.outcome];
  if (!fb.scored) {
    return `<div class="card feedback ${verdict[1]}"><p><strong>${verdict[0]}.</strong> ${fb.outcome === 'clear' ? 'I heard the word clearly.' : ''}</p>${notice(fb.note)}</div>`;
  }
  const extra = fb.alreadyPassed && fb.best > fb.score ? `<p class="muted">Your best stays at ${fb.best}.</p>` : '';
  return `
    <div class="card feedback ${verdict[1]}">
      <div class="verdict"><span class="badge ${verdict[1]}">${verdict[0]}</span></div>
      ${meter(fb.score)}
      <p><strong>${esc(fb.headline)}</strong></p>
      ${fb.found.length ? `<div class="insights">${insightCards(fb.found)}</div>` : ''}
      ${fb.rhythm ? rhythmCard(fb.rhythm) : ''}
      ${extra}
      ${notice(fb.note)}
    </div>`;
}

function talkFeedback(fb) {
  const pass = fb.outcome === 'clear';
  const counts = fb.counts.map(([word, n]) => `<span class="chip">${esc(word)} \u00D7 ${n}</span>`).join('');
  const text = fb.segments.map((s) => (s.filler ? `<mark>${esc(s.text)}</mark>` : esc(s.text))).join('');
  return `
    <div class="card feedback ${pass ? 'good' : 'warn'}">
      <div class="verdict"><span class="badge ${pass ? 'good' : 'warn'}">${pass ? 'Clean' : 'Fillers found'}</span></div>
      <p class="transcript">${text}</p>
      <p><strong>${fb.count === 0 ? 'No filler words.' : `${fb.count} filler ${fb.count === 1 ? 'word' : 'words'} in ${fb.words} words (${fb.per100} per 100).`}</strong>
         ${pass ? '' : `A pass is ${FILLER_PASS_PER_100} or fewer per 100 words. Pause quietly instead of filling the gap.`}</p>
      ${counts ? `<div class="chips">${counts}</div>` : ''}
      ${notice(fb.note)}
    </div>`;
}

function revealCard(app) {
  const { drill } = app.session;
  const entry = drill.word;
  return `
    <div class="card feedback reveal">
      <p><strong>Here is how it goes.</strong></p>
      <p class="respell">${respelling(entry.respelling)}</p>
      <p>${esc(entry.tip)}</p>
      <button class="link" data-action="hear" data-say="${esc(entry.word)}" data-slow="1">${icon.speaker} Hear it slowly</button>
    </div>`;
}

function feedbackView(app) {
  const fb = app.session.feedback;
  if (!fb) return '';
  if (fb.outcome === 'short') {
    return `<div class="card feedback warn"><p><strong>That was too short.</strong></p><p>Hold the button (or Right \u2318) for the whole time you speak, then let go.</p></div>`;
  }
  const body = fb.kind === 'talk' ? talkFeedback(fb) : soundFeedback(app, fb);
  const reveal = fb.reveal && fb.kind === 'sound' ? revealCard(app) : '';
  const last = app.session.index === app.session.drills.length - 1 && app.session.rep === app.session.repCount - 1;
  const next = `<button class="btn primary" data-action="next">${last ? 'See results' : 'Next'}</button>`;
  const actions = fb.canContinue
    ? `${next}${fb.canImprove ? '<button class="btn ghost" data-action="retry">Try for a higher score</button>' : ''}${fb.reveal && !fb.alreadyPassed ? '<button class="btn ghost" data-action="retry">One more try</button>' : ''}`
    : ''; // the record button below says "try again" and starts the next try itself
  return `<div class="feedback-wrap" aria-live="polite">${body}${reveal}<div class="actions">${actions}</div></div>`;
}

// ---- Capture -----------------------------------------------------------------------------------------------------

function capturePanel(app) {
  const talk = app.session.drill.kind === 'talk';
  if (app.mode === 'demo') {
    return `
      <div class="capture">
        <button class="hold demo" data-action="demo-try">${icon.mic}<span>${app.session.feedback ? 'Play the next try' : 'Play a scripted try'}</span></button>
        <p class="hint">Demo: the scores are examples, not your voice.</p>
      </div>`;
  }
  if (!app.canListen) {
    return `
      <div class="capture">
        <p class="note">This browser can\u2019t listen. Open Clappin in Chrome or Edge, or watch the demo.</p>
        <button class="btn ghost" data-action="start-demo">Watch the demo</button>
        ${talk ? typedBox() : ''}
      </div>`;
  }
  return `
    <div class="capture">
      <button class="hold ${app.recording ? 'on' : ''}" data-hold ${talk ? 'data-toggle' : ''} ${app.busy ? 'disabled' : ''}>
        ${icon.mic}<span id="hold-label">${holdLabel(app)}</span>
      </button>
      <p class="hint" id="hint">${talk ? 'Tap to start, tap again to stop. Right \u2318 also works (hold it).' : 'Hold the button, say it, then let go. You can also hold Right \u2318.'}</p>
      <p class="status" id="status" aria-live="polite">${app.status || ''}</p>
      ${talk ? `<details class="typed"><summary>Can\u2019t use the mic? Type instead</summary>${typedBox()}</details>` : ''}
    </div>`;
}

export function holdLabel(app) {
  const talk = app.session.drill.kind === 'talk';
  if (app.busy) return 'Checking\u2026';
  if (app.recording) return talk ? 'Tap to stop' : 'Listening\u2026 let go when done';
  if (app.session.feedback) return talk ? 'Tap to try again' : 'Hold to try again';
  return talk ? 'Tap to start talking' : 'Hold to speak';
}

function typedBox() {
  return `<form class="typed-form" data-form="typed"><textarea name="text" rows="3" placeholder="Type what you would say, in about 20 seconds\u2026" aria-label="Type your answer"></textarea><button class="btn ghost" type="submit">Check my text</button></form>`;
}

// ---- Screens -----------------------------------------------------------------------------------------------------

function macCard() {
  return `
    <section class="card mac" id="mac">
      <div class="mac-copy">
        <h2>Want Clappin everywhere on your Mac?</h2>
        <p>The Mac app lives in your menu bar. Hold Right \u2318 in <em>any</em> app to dictate, and it coaches your speaking as you work. This web version only listens while this tab is in front.</p>
        <a class="btn primary" href="${MAC_DOWNLOAD_URL}" target="_blank" rel="noopener">Download for Mac</a>
        <details>
          <summary>First time opening it?</summary>
          <ol>
            <li>Open the downloaded app. macOS may say it can\u2019t check it for malware, because this is an early build.</li>
            <li>Open <strong>System Settings \u2192 Privacy &amp; Security</strong>, scroll down and choose <strong>Open Anyway</strong>.</li>
            <li>Allow the Microphone, Speech Recognition and Input Monitoring prompts so Right \u2318 works everywhere.</li>
          </ol>
        </details>
      </div>
      <img src="/img/app-icon.png" alt="" width="96" height="96" class="mac-icon">
    </section>`;
}

function chip(label, state, text) {
  return `<div class="status-chip ${state}"><span class="dot"></span><div><strong>${esc(label)}</strong><span>${esc(text)}</span></div></div>`;
}

export function homeView(app) {
  const sound = app.soundCheck;
  const listens = app.canListen;
  const accents = ACCENTS.map((a) => `<button class="seg ${app.accent === a.id ? 'on' : ''}" data-action="accent" data-id="${a.id}">${a.label}</button>`).join('');
  const past = app.history
    .slice(0, 5)
    .map((h) => `<li><span>${new Date(h.at).toLocaleDateString(undefined, { day: 'numeric', month: 'short' })}</span><span>${h.passed} of ${h.total} passed${h.average != null ? ` \u00B7 clarity ${h.average}` : ''}</span>${h.demo ? '<span class="chip">demo</span>' : ''}</li>`)
    .join('');

  return `
    <header class="top">${wordmark}<a class="btn small ghost" href="#mac" data-action="to-mac">Get the Mac app</a></header>
    <main class="home">
      <section class="hero">
        <div class="hero-copy">
          <p class="kicker">Speaking coach</p>
          <h1>Practise out loud. Know exactly which sound to fix.</h1>
          <p class="lead">Say a tricky word, then a sentence. Clappin scores it sound by sound, tells you where to put your tongue, and checks you are not filling pauses with \u201Cum\u201D.</p>
          <div class="cta">
            <button class="btn primary big" data-action="start-live">Start today\u2019s practice</button>
            <button class="btn ghost big" data-action="start-demo">Try the demo</button>
          </div>
          <p class="hint">${listens ? 'Hold the button, or hold Right \u2318 while this tab is in front.' : 'This browser can\u2019t listen. The demo works anywhere. For live practice, use Chrome or Edge.'}</p>
        </div>
        <img class="hero-art" src="/img/clapp-coach.png" alt="Clapp, the Clappin coach" width="300" height="300">
      </section>

      <section class="status-row" aria-label="What is set up">
        ${chip('Microphone and listening', listens ? 'ok' : 'off', listens ? 'Ready in this browser' : 'Not supported here. Use Chrome or Edge')}
        ${chip('Sound-by-sound check', sound ? 'ok' : 'off', sound ? 'On: scored sound by sound' : 'Key not set: scoring from what your browser heard')}
        ${chip('Privacy', 'ok', 'Audio is only recorded while you hold the key. Nothing is stored.')}
      </section>

      <section class="steps" aria-label="How it works">
        <div class="card step"><span class="num">1</span><h3>Hear it</h3><p>Listen to the word in an Indian, American or British voice, with the beat to push marked.</p></div>
        <div class="card step"><span class="num">2</span><h3>Say it</h3><p>Say the word, then a sentence with it. Each try gets a clarity score out of 100.</p></div>
        <div class="card step"><span class="num">3</span><h3>Fix it</h3><p>Get the one or two sounds that cost you most, and how to make them. 75 passes.</p></div>
      </section>

      <section class="card prefs">
        <div><h3>Voice for \u201CHear it\u201D</h3><p class="muted">Pick the accent you want to learn from.</p></div>
        <div class="segs" role="group" aria-label="Accent">${accents}</div>
      </section>

      ${past ? `<section class="card past"><h3>Recent practice</h3><ul>${past}</ul><button class="link" data-action="clear-history">Clear</button></section>` : ''}

      ${macCard()}
    </main>
    <footer class="foot"><span>Clappin \u00B7 built for the India Runs on Voice hackathon</span><a href="${REPO_URL}" target="_blank" rel="noopener">Source</a></footer>`;
}

function railView(app) {
  const { session } = app;
  return session.drills
    .map((drill, i) => {
      const state = i < session.index ? (session.drillResult(i).passed ? 'done' : 'missed') : i === session.index ? 'now' : 'todo';
      return `<li class="rail-item ${state}"><span class="rail-dot">${state === 'done' ? icon.check : state === 'missed' ? icon.cross : i + 1}</span><span class="rail-label">${esc(drill.label)}</span></li>`;
    })
    .join('');
}

export function sessionView(app) {
  const { session } = app;
  const drill = session.drill;
  const talk = drill.kind === 'talk';
  const stepText = talk ? 'Talk' : session.rep === 0 ? 'Say the word' : 'Say it in a sentence';

  const stage = talk
    ? `<h2 class="prompt">${esc(session.target)}</h2>`
    : session.rep === 0
      ? `<h2 class="word">${esc(drill.word.word)}</h2>
         <p class="respell">${respelling(drill.word.respelling)}</p>
         <p class="tip">${esc(drill.word.tip)}</p>
         <div class="hear"><button class="btn ghost small" data-action="hear" data-say="${esc(drill.word.word)}">${icon.speaker} Hear it</button><button class="btn ghost small" data-action="hear" data-say="${esc(drill.word.word)}" data-slow="1">Slowly</button></div>`
      : `<p class="sentence">${sentenceWith(drill.word.sentence, drill.word.word)}</p>
         <div class="hear"><button class="btn ghost small" data-action="hear" data-say="${esc(drill.word.sentence)}">${icon.speaker} Hear it</button></div>`;

  return `
    <div class="session">
      <header class="session-top">
        <button class="btn ghost small" data-action="exit">\u2190 Exit</button>
        ${wordmark}
        ${app.mode === 'demo' ? '<span class="chip demo-chip">Demo</span>' : '<span></span>'}
      </header>
      <ol class="rail">${railView(app)}</ol>
      <main class="stage card">
        <p class="stage-tag"><span class="pill">${talk ? 'No fillers' : 'Pronunciation'}</span><span class="step-text">${stepText}</span></p>
        ${stage}
        ${feedbackView(app)}
        ${session.feedback?.canContinue ? '' : capturePanel(app)}
      </main>
    </div>`;
}

export function summaryView(app) {
  const summary = app.summary;
  const all = summary.passed === summary.total;
  const headline = all ? 'Every drill passed. Nicely done.' : summary.passed === 0 ? 'Not yet, and that is what practice is for.' : `${summary.passed} of ${summary.total} drills passed.`;
  const rows = summary.rows
    .map((row) => `<li class="${row.passed ? 'pass' : 'fail'}"><span class="mark">${row.passed ? icon.check : icon.cross}</span><span class="name">${esc(row.label)}</span><span class="score">${row.score != null ? `${row.score}` : row.kind === 'talk' ? (row.passed ? 'Clean' : 'Fillers') : row.passed ? 'Clear' : 'Missed'}</span></li>`)
    .join('');
  return `
    <header class="top">${wordmark}<span></span></header>
    <main class="summary">
      <section class="card summary-card">
        <img src="/img/${all ? 'clapp-achiever' : 'clapp-listening'}.png" alt="" width="180" height="180" class="summary-art">
        <p class="kicker">${app.mode === 'demo' ? 'Demo summary' : 'Session summary'}</p>
        <h1>${headline}</h1>
        ${summary.average != null ? `<p class="lead">Average clarity ${summary.average} out of 100. The pass mark is ${PASS_MARK}.</p>` : ''}
        <ul class="results">${rows}</ul>
        <div class="actions center">
          ${all ? '' : '<button class="btn primary big" data-action="again-failed">Try again</button>'}
          <button class="btn ${all ? 'primary' : 'ghost'} big" data-action="home">${all ? 'Done' : 'Back home'}</button>
        </div>
      </section>
      ${macCard()}
    </main>`;
}

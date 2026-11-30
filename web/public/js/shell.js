// The app around the sessions: the sidebar and the Today, Practice, Progress and Settings screens.

import { GOALS, goalById, detail } from './plan.js';
import { patternsOf, unchecked } from './insights.js';
import { ACCENTS } from './speak.js';
import { perDay, topFillers, whatToWork, streak, dayStats, clock } from './stats.js';
import { segments } from './coach.js';
import * as charts from './charts.js';
import { esc, img, icon, wordmark, shortcutKeycap, MAC_DOWNLOAD_URL, REPO_URL, plural, chromeCue } from './ui.js';
import { SHORTCUTS } from './shortcuts.js';
import { log, daily, demoTotals, parseTranscript, practisedDays } from './store.js';

export const ROUTES = [
  { id: 'today', label: 'Today', icon: 'icon-daily-plan' },
  { id: 'wrapup', label: 'Wrap-up', title: 'Daily Wrap-up', icon: 'icon-feedback' },
  { id: 'practice', label: 'Practice', icon: 'icon-practice' },
  { id: 'progress', label: 'Progress', icon: 'icon-progress' },
  { id: 'settings', label: 'Settings', icon: 'icon-settings' },
];

const greeting = (date = new Date()) => (date.getHours() < 12 ? 'Good morning' : date.getHours() < 18 ? 'Good afternoon' : 'Good evening');

// ---- Frame -------------------------------------------------------------------------------------------------------

function sidebar(app) {
  const nav = ROUTES.map(
    (r) => `<button class="nav ${app.route === r.id ? 'on' : ''}" data-action="route" data-id="${r.id}" ${app.route === r.id ? 'aria-current="page"' : ''}><span class="nav-icon">${img(r.icon, { width: 22 })}</span>${r.label}</button>`,
  ).join('');
  const ready = app.mic === 'granted';
  return `
    <aside class="side">
      <div class="side-logo">${wordmark()}</div>
      <nav class="side-nav" aria-label="Main">${nav}</nav>
      <div class="side-foot">
        <div class="mic-card"><i class="${ready ? 'green' : 'amber'}"></i><div><strong>${ready ? 'Ready to listen' : 'Set up needed'}</strong><span>${ready ? (app.canCapture ? `Hold ${esc(app.profile.shortcut.label)} to capture` : `Hold ${esc(app.profile.shortcut.label)} in a session`) : 'Needs the microphone'}</span></div></div>
        <a class="side-link" href="${MAC_DOWNLOAD_URL}" target="_blank" rel="noopener">Get the Mac app</a>
        <small>Clappin on the web</small>
      </div>
    </aside>`;
}

function topbar(app, title) {
  const { offer } = app;
  return `
    <header class="topbar">
      <h1>${title}</h1>
      <button class="session-pill" data-action="start-daily" aria-label="${esc(offer.button)}">
        ${img('clapp-listening', { width: 34 })}
        <span><strong>Today's session</strong><small>${esc(offer.shortButton)} \u00B7 ${offer.total} things</small></span>
      </button>
    </header>`;
}

/** What the capture bar says, from where the last hold got to. */
export function captureLine(app) {
  const c = app.capture || { state: 'idle' };
  switch (c.state) {
    case 'listening': return app.liveText || 'Listening\u2026';
    case 'busy': return 'Saving\u2026';
    case 'saved': return `Saved to today\u2019s Wrap-up: \u201C${c.said.length > 90 ? `${c.said.slice(0, 90)}\u2026` : c.said}\u201D`;
    case 'note': return c.note;
    default: return `Hold ${app.profile.shortcut.label} anywhere in Clappin, or hold this button. What you say goes into today\u2019s Wrap-up while this tab is open.`;
  }
}

/** The always-there way to say something outside a session, so the Wrap-up covers more than sessions. */
function captureBar(app) {
  if (!app.canCapture) return '';
  const c = app.capture || { state: 'idle' };
  return `
    <div class="capture-bar" id="capture-bar" data-state="${c.state}" role="region" aria-label="Capture a sentence for your Wrap-up">
      <button class="cap-btn ${app.recording ? 'on' : ''}" data-hold ${app.busy ? 'disabled' : ''} aria-label="Hold to capture what you say"><i class="rec-dot"></i><span id="cap-label">${app.recording ? 'Listening\u2026 let go to save' : 'Hold to capture'}</span></button>
      <p id="capture-text" aria-live="polite">${esc(captureLine(app))}</p>
    </div>`;
}

/** Tells anyone looking (a judge, a teammate) that what is on screen is sample data, and where to remove it. */
export function demoNotice(app) {
  const entries = log.demoCount();
  if (!entries) return '';
  return `<div class="demo-banner" role="note">
    <span><strong>Right now, this contains demo data.</strong> ${entries} sample ${plural(entries, 'entry', 'entries')} on the boards, not your voice. Your own practice is live and counts as real.</span>
    <button class="link-btn light" data-action="demo-settings">Remove or reset in Settings</button>
  </div>`;
}

export function shellView(app) {
  const views = { today, wrapup, practice, progress, settings };
  const route = ROUTES.find((r) => r.id === app.route);
  const title = route.title || route.label;
  return `
    <div class="shell">
      ${sidebar(app)}
      <div class="main-col">
        ${topbar(app, title)}
        <main class="content route-${app.route}">${app.route === 'settings' ? '' : demoNotice(app)}${views[app.route](app)}</main>
      ${captureBar(app)}
      </div>
    </div>`;
}

// ---- Shared cards ------------------------------------------------------------------------------------------------

function sessionCard(app) {
  const { offer } = app;
  return `
    <section class="session-card">
      <div>
        <small>Today's session</small>
        <h2>${esc(offer.headline)}</h2>
        <p>${esc(offer.detail)}</p>
      </div>
      <button class="btn amber big" data-action="start-daily">${esc(offer.kind === 'start' ? 'Start session' : offer.button)}</button>
    </section>`;
}

function macCard() {
  return `
    <section class="mac-card" id="mac">
      <div>
        <h2>Want Clappin everywhere on your Mac?</h2>
        <p>The Mac app lives in your menu bar. Hold your shortcut in <em>any</em> app to dictate, and it coaches your speaking as you work. This web version listens only while this tab is open and in front.</p>
        <a class="btn primary" href="${MAC_DOWNLOAD_URL}" target="_blank" rel="noopener">Download for Mac</a>
        <details>
          <summary>First time opening it?</summary>
          <ol>
            <li>Open the downloaded app. macOS may say it can't check it for malware, because this is an early build.</li>
            <li>Open <strong>System Settings \u2192 Privacy &amp; Security</strong>, scroll down and choose <strong>Open Anyway</strong>.</li>
            <li>Allow the Microphone, Speech Recognition and Input Monitoring prompts.</li>
          </ol>
        </details>
      </div>
      ${img('app-icon', { width: 92, cls: 'mac-icon' })}
    </section>`;
}

// ---- Today -------------------------------------------------------------------------------------------------------

/** The streak strip on Today: days in a row, the last week as dots, and what to do next. */
// ---- Get started guide -------------------------------------------------------------------------------------------
// Three steps, each ticked off by what the person has actually done. Demo entries don't count.

export function guideSteps(profile) {
  const real = (e) => !e.demo;
  const entries = log.all().filter(real);
  return [
    { id: 'goals', title: 'Pick what you are working on', detail: 'Your first goal becomes your main focus.', done: profile.goals.length > 0, button: 'Pick goals', go: 'settings' },
    { id: 'try', title: 'Say one sentence out loud', detail: `Hold ${profile.shortcut?.label ?? 'your shortcut'}, speak, then let go. It works in a session, and in a browser that can listen, on any screen.`, done: entries.some((e) => e.type === 'try'), button: 'Start a session', action: 'start-daily' },
    { id: 'drill', title: 'Pass one drill', detail: 'Practice has short drills. Get 75% right to pass one.', done: daily.get().passed.length > 0 || entries.some((e) => e.type === 'drill' && e.passed), button: 'Open Practice', go: 'practice' },
  ];
}

function guideCard(app) {
  if (app.profile.guideHidden) return '';
  const steps = guideSteps(app.profile);
  if (steps.every((s) => s.done)) return '';
  const next = steps.findIndex((s) => !s.done);
  return `
    <section class="panel guide" aria-label="Get started">
      <div class="guide-head">
        <div><small class="eyebrow">Get started</small><h3>${steps.filter((s) => s.done).length} of ${steps.length} done</h3></div>
        <button class="link-btn" data-action="guide-hide">Hide this</button>
      </div>
      <ol class="guide-steps">
        ${steps.map((s, i) => `
          <li class="${s.done ? 'done' : i === next ? 'next' : ''}">
            <span class="guide-dot">${s.done ? '\u2713' : i + 1}</span>
            <div><strong>${s.title}</strong><span>${s.detail}</span></div>
            ${s.done ? '' : `<button class="chip-btn big" data-action="guide-go" data-id="${s.id}">${s.button}</button>`}
          </li>`).join('')}
      </ol>
      <p class="guide-tip">Want to see a filled dashboard first? <button class="link-btn" data-action="seed-sample">Add sample data</button> from here, and remove it any time in Settings.</p>
    </section>`;
}

function streakCard() {
  const s = streak(practisedDays());
  const title = s.current ? `${s.current} day${s.current === 1 ? '' : 's'} in a row` : 'Start a streak';
  const sub = !s.current
    ? 'Pass one drill today and day one is on the board.'
    : s.practisedToday
      ? 'Today is done. See you tomorrow.'
      : 'Pass one drill today to keep it going.';
  const dots = s.week.map((d) => `<li class="${d.done ? 'done' : ''} ${d.today ? 'today' : ''}" aria-label="${d.key}${d.done ? ', practised' : ''}"><i>${d.done ? icon.check : ''}</i><span>${d.letter}</span></li>`).join('');
  return `
    <section class="panel streak ${s.current ? 'live' : ''}" aria-label="Practice streak">
      <div class="streak-main"><span class="flame">${icon.flame}</span><div><b>${title}</b><span>${sub}</span></div></div>
      <ol class="week">${dots}</ol>
      ${s.best > s.current ? `<small class="streak-best">Best: ${s.best} days</small>` : ''}
    </section>`;
}

function today(app) {
  const { profile, offer } = app;
  const entries = log.today();
  const tries = entries.filter((e) => e.type === 'try');
  const words = tries.reduce((n, e) => n + (e.words || 0), 0);
  const seconds = tries.reduce((n, e) => n + (e.seconds || 0), 0);
  const time = `${Math.floor(seconds / 60)}:${String(Math.round(seconds % 60)).padStart(2, '0')}`;
  const date = new Date().toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' });
  const passed = offer.total - (offer.kind === 'done' ? 0 : offer.drills.length);
  const line = offer.kind === 'start' ? `${offer.total} things lined up for you today.` : offer.kind === 'done' ? 'All done for today. Nicely done.' : `${passed} of ${offer.total} passed today.`;

  const goals = profile.goals
    .map((id, i) => {
      const goal = goalById(id);
      if (!goal) return '';
      const skills = goal.skills.length ? goal.skills.join(' \u00B7 ') : esc(profile.customGoal || 'Your own goal');
      return `<div class="goal-row">${img(goal.icon, { width: 30 })}<div><strong>${goal.label}</strong><span>${skills}</span></div>${i === 0 ? '<em class="focus-badge">Main focus</em>' : ''}</div>`;
    })
    .join('');

  return `
    ${chromeCue()}
    <section class="hero">
      <div class="hero-copy">
        <small>${date}</small>
        <h2>${greeting()}, <em>${esc(profile.name || 'there')}</em>.</h2>
        <p>${line}</p>
        <div class="hero-cta">
          <button class="btn amber big" data-action="start-daily">${esc(offer.button)}</button>
          <span class="hero-hold">${app.canCapture ? `Or hold ${shortcutKeycap(profile.shortcut, 'small')} anywhere to capture a sentence` : `Or hold ${shortcutKeycap(profile.shortcut, 'small')} in a session`}</span>
        </div>
      </div>
      ${img('clapp-achiever', { cls: 'hero-art', alt: 'Clapp on a podium', width: 230 })}
    </section>
    ${guideCard(app)}
    ${streakCard()}
    <div class="two-col">
      <section class="panel"><small class="eyebrow">Your goals</small>${goals || '<p class="muted">No goals picked yet. Add some in Settings.</p>'}</section>
      <section class="panel tint">
        <small class="eyebrow">Today so far</small>
        <div class="stats">
          <div><b>${tries.length}</b><span>${plural(tries.length, 'Try', 'Tries')}</span></div>
          <div><b>${seconds ? time : '0:00'}</b><span>Time spoken</span></div>
          <div><b>${words}</b><span>Words</span></div>
        </div>
        <div class="stat-foot">${img('icon-daily-plan', { width: 26 })}<span>${esc(offer.detail)}</span></div>
      </section>
    </div>
    ${macCard()}`;
}

// ---- Daily Wrap-up -----------------------------------------------------------------------------------------------
// Today's spoken sentences, counted and shown, like the Mac app's. Every number comes from the sentences listed.

/** The tidy-up control under one sentence: its saved result, or a button, or what is happening. */
function sentenceTidy(app, entry) {
  if (entry.cleaned) return `<p class="said-clean"><span class="said-tick">${icon.check}</span><b>${esc(entry.cleaned)}</b></p>`;
  if (!app.status.cleanup) return '';
  const now = app.wrapTidy?.at === entry.at ? app.wrapTidy : null;
  if (now?.state === 'busy') return '<p class="said-note">Tidying up\u2026</p>';
  const error = now?.state === 'error' ? `<p class="said-note warn">${esc(now.message)}</p>` : '';
  return `${error}<button class="chip-btn" data-action="wrap-tidy" data-at="${esc(entry.at)}">${now ? 'Try again' : 'Tidy up'}</button>`;
}

/** The grammar and wording slips the coach found in one sentence. */
function sentenceSlips(entry) {
  if (!entry.issues?.length) return '';
  return `<ul class="slips">${entry.issues
    .map((i) => `<li><span class="level ${i.kind === 'wording' ? 'weak' : 'missing'}">${i.kind === 'wording' ? 'Wording' : 'Grammar'}</span> <span class="slip-said">\u201C${esc(i.said)}\u201D</span> \u2192 <b>\u201C${esc(i.better)}\u201D</b>${i.rule ? ` <em>${esc(i.rule)}</em>` : ''}</li>`)
    .join('')}</ul>`;
}

function sentenceRow(app, entry) {
  const text = segments(entry.said).map((s) => (s.filler ? `<mark>${esc(s.text)}</mark>` : esc(s.text))).join('');
  const time = new Date(entry.at).toLocaleTimeString(undefined, { hour: 'numeric', minute: '2-digit' });
  return `
    <article class="said">
      <p class="said-text">${text}</p>
      ${sentenceSlips(entry)}
      ${sentenceTidy(app, entry)}
      <small class="said-meta">${time}${entry.demo ? ' \u00B7 <span class="tag">Demo</span>' : ''}</small>
    </article>`;
}

/** The slips said most often, with a lesson to practise once one is ready, and the button that reads the day. */
function slipsPanel(app, todays) {
  const patterns = patternsOf(log.all());
  const waiting = app.status.coach ? unchecked(todays).length : 0;
  if (!patterns.length && !waiting && !app.slips?.note) return '';
  const rows = patterns
    .map((p) => {
      const ready = (app.practice || []).some((d) => d.id === `fix-${p.key}`);
      const writing = app.writing?.has(p.key);
      const action = ready
        ? `<button class="chip-btn big" data-action="practise" data-id="fix-${esc(p.key)}">Practise</button>`
        : writing
          ? '<span class="said-note">Writing your lesson\u2026</span>'
          : '';
      const example = p.examples[0];
      return `<div class="slip-row"><div><strong>${esc(p.title)}</strong><span>${p.count} ${plural(p.count, 'sentence', 'sentences')} \u00B7 \u201C${esc(example.said)}\u201D \u2192 \u201C${esc(example.better)}\u201D</span></div>${action}</div>`;
    })
    .join('');
  const button = !waiting
    ? ''
    : app.slips?.busy
      ? '<span class="said-note">Reading your sentences\u2026</span>'
      : `<button class="chip-btn big" data-action="find-slips">Check ${waiting} ${plural(waiting, 'sentence', 'sentences')} for slips</button>`;
  return `
    <section class="panel slips-panel">
      <small class="eyebrow">Slips to work on</small>
      ${rows || '<p class="muted">No repeated slips yet. The coach reads what you say for grammar and wording slips, and writes a lesson for the ones that come back.</p>'}
      ${button ? `<div class="slips-actions">${button}</div>` : ''}
      ${app.slips?.note ? `<p class="said-note warn">${esc(app.slips.note)}</p>` : ''}
    </section>`;
}

function wrapup(app) {
  const stats = dayStats(log.today());
  const date = new Date().toLocaleDateString(undefined, { weekday: 'long', day: 'numeric', month: 'long' });
  const has = stats.sentences.length > 0;
  const cta = app.offer.kind === 'done' ? '' : `<button class="btn primary" data-action="start-daily">${esc(app.offer.button)}</button>`;
  const head = `
    <div class="page-head">
      <small class="eyebrow">${date}</small>
      <h2>Daily Wrap-up</h2>
      <p>${has ? 'Your day in words. Fillers and slips from what you said in Clappin today.' : app.canCapture ? 'Nothing captured yet today. Hold your shortcut anywhere in Clappin and say something.' : 'Nothing captured yet today. Hold your shortcut in a session and say something.'}</p>
      ${cta ? `<div class="wrap-cta">${cta}</div>` : ''}
    </div>`;

  if (!has) {
    return `
      ${head}
      <section class="panel empty">
        ${img('clapp-listening', { width: 120 })}
        <div>
          <h3>No sentences yet</h3>
          <p>Hold ${esc(app.profile.shortcut.label)} ${app.canCapture ? 'anywhere in Clappin' : 'in a session'} and speak. Your wrap-up fills in here. Want to see it first?</p>
          <button class="btn primary" data-action="wrap-sample">Show a sample day</button>
        </div>
      </section>`;
  }

  const stat = (value, label) => `<div><b>${value}</b><span>${label}</span></div>`;
  const top = stats.fillers[0]?.[1] || 1;
  const fillers = stats.fillers.length
    ? `<ul class="hbars">${stats.fillers.slice(0, 8).map(([word, n], i) => `<li><span class="hb-word">\u201C${esc(word)}\u201D</span><span class="hb-track"><span class="hb-fill ${i === 0 ? 'top' : ''}" style="width:${(n / top) * 100}%"></span></span><span class="hb-n">${n}\u00D7</span></li>`).join('')}</ul>`
    : '<p class="muted">None caught today. Clappin flags English fillers.</p>';

  return `
    ${head}
    <section class="panel wrap-stats" aria-label="Today in numbers">
      ${stat(stats.sentences.length, plural(stats.sentences.length, 'Sentence'))}
      ${stat(stats.words, 'Words')}
      ${stat(stats.seconds ? clock(stats.seconds) : '\u2014', 'Time spoken')}
      ${stat(stats.pace ?? '\u2014', 'Words a minute')}
      ${stat(stats.fillerTotal, 'Fillers')}
    </section>
    ${slipsPanel(app, stats.sentences)}
    <div class="wrap-cols">
      <section class="panel"><small class="eyebrow">Filler words today</small>${fillers}</section>
      <section class="panel"><small class="eyebrow">What you said</small><div class="said-list">${stats.sentences.map((e) => sentenceRow(app, e)).join('')}</div></section>
    </div>`;
}

// ---- Practice ----------------------------------------------------------------------------------------------------

const GROUPS = [
  ['fix', 'Fix your grammar'],
  ['say', 'Say it clearly'],
  ['vocab', 'Sharper words'],
  ['filler', 'Cut the fillers'],
  ['delivery', 'Advanced'],
];

function practice(app) {
  const rows = (type) =>
    app.practice
      .filter((d) => d.type === type)
      .map((d) => `<div class="row"><span class="tag">${esc(d.kindLabel)}</span><div><strong>${esc(d.title)}</strong><span>${esc(detail(d, app.content))}</span></div><button class="chip-btn big" data-action="practise" data-id="${esc(d.id)}">Practise</button></div>`)
      .join('');
  const sections = GROUPS.map(([type, title]) => (rows(type) ? `<h3 class="eyebrow">${title}</h3>${rows(type)}` : '')).join('');
  return `
    <div class="page-head"><h2>Practice</h2><p>Each exercise explains the idea first, and you can hear it before you say it.</p></div>
    ${sessionCard(app)}
    ${sections}`;
}

// ---- Progress ----------------------------------------------------------------------------------------------------

function progress(app) {
  const entries = log.all();
  const days = perDay(entries);
  const spoken = days.reduce((n, d) => n + d.words, 0);
  const sample = log.demoCount();
  const hasData = entries.some((e) => e.type === 'try');

  if (!hasData) {
    return `
      <div class="page-head"><small class="eyebrow">Progress</small><h2>How you're talking</h2><p>Built only from what you practise in this browser, and kept only in this browser.</p></div>
      ${sessionCard(app)}
      <section class="panel empty">
        ${img('clapp-listening', { width: 110 })}
        <div><h3>Nothing to chart yet</h3><p>Do a session and your words, fillers and pace fill in here. Want to see what it looks like first?</p>
        <button class="btn primary" data-action="seed-sample">Show sample data</button></div>
      </section>`;
  }

  const first = days.find((d) => d.per100 != null);
  const lastWeek = days.filter((d) => d.per100 != null).slice(-3);
  const rate = lastWeek.length ? lastWeek.reduce((s, d) => s + d.per100, 0) / lastWeek.length : null;
  const paces = days.filter((d) => d.pace);
  const pace = paces.length ? Math.round(paces.reduce((s, d) => s + d.pace, 0) / paces.length) : null;
  const fillers = topFillers(entries);
  const total = fillers.reduce((n, [, c]) => n + c, 0);
  const work = whatToWork(entries, days);

  const workRows = work.length
    ? work
        .map(
          (w) => `<div class="work-row"><span class="tag">${w.kind}</span><div><strong>${esc(w.title)}</strong><span>${esc(w.body)}</span></div>${w.action ? `<button class="chip-btn" data-action="work" data-drill="${w.action.drill}" data-key="${esc(w.action.key || '')}" data-word="${esc(w.action.word || '')}">${w.action.label}</button>` : ''}</div>`,
        )
        .join('')
    : '<p class="muted pad">Nothing stands out yet. Keep practising and this fills in.</p>';

  return `
    <div class="page-head"><small class="eyebrow">Progress</small><h2>How you're talking</h2><p>Built only from what you practise here. Counted from English fillers only.</p></div>
    ${sessionCard(app)}
    <h3 class="eyebrow">The last 14 days</h3>
    <div class="chart-grid">
      <section class="panel chart-card"><small class="eyebrow">Words spoken</small><b class="big-num">${spoken}</b><p>In the last 14 days. The dashed line is a daily minimum of 100.</p>${charts.bars(days, { target: 100 })}</section>
      <section class="panel chart-card"><small class="eyebrow">Fillers</small><b class="big-num">${rate != null ? `${rate.toFixed(1)} per 100 words` : 'No talks yet'}</b><p>${first && rate != null ? `${rate <= first.per100 ? 'Down' : 'Up'} from ${first.per100.toFixed(1)} at the start. ${rate <= first.per100 ? 'Keep it going.' : 'Pause quietly instead.'}` : 'Do a talk drill to see this.'}</p>${charts.line(days, 'per100', { area: true, target: 2, step: 2, label: 'Fillers per 100 words' })}</section>
      <section class="panel chart-card"><small class="eyebrow">Pace</small><b class="big-num">${pace != null ? `${pace} words a minute` : 'Not measured yet'}</b><p>In the comfortable band of 120 to 170.</p>${charts.line(days, 'pace', { min: 100, max: 200, band: [120, 170], label: 'Words a minute' })}</section>
      <section class="panel chart-card"><small class="eyebrow">Most common fillers</small><b class="big-num">${fillers[0] ? `\u201C${esc(fillers[0][0])}\u201D` : 'None yet'}</b><p>${fillers[0] ? `${fillers[0][1]} times. ${total} fillers in all.` : 'Nice and clean.'}</p>${fillers.length ? charts.hbars(fillers) : ''}</section>
    </div>
    ${sample ? `<p class="fine">Includes ${sample} sample ${plural(sample, 'entry', 'entries')}. <button class="link-btn" data-action="clear-sample">Remove sample data</button></p>` : ''}
    <h3 class="eyebrow">What to work on</h3>
    <section class="panel list">${workRows}</section>`;
}

// ---- Settings ----------------------------------------------------------------------------------------------------
// One scrolling page of sections, the way the Mac app lays it out. Every control saves the moment it changes.

const section = (iconName, title, detail, body) => `
  <section class="set-section">
    <div class="set-head"><span class="set-tile">${icon[iconName]}</span><div><h2>${title}</h2><p>${detail}</p></div></div>
    <div class="set-card">${body}</div>
  </section>`;

const row = (title, detail, control = '', extra = '') => `
  <div class="set-row">
    <div class="set-main">
      <div class="set-text"><strong>${title}</strong>${detail ? `<p>${detail}</p>` : ''}</div>
      ${control ? `<div class="set-ctl">${control}</div>` : ''}
    </div>
    ${extra}
  </div>`;

const state = (text, tone = 'good') => `<span class="set-state ${tone}">${text}</span>`;
const chip = (action, label, extra = '') => `<button class="chip-btn" data-action="${action}" ${extra}>${label}</button>`;
const toggle = (action, on, label) => `<button class="switch ${on ? 'on' : ''}" role="switch" aria-checked="${on}" aria-label="${esc(label)}" data-action="${action}"><i></i></button>`;

function microphoneRow(app) {
  const control = {
    granted: state('Allowed'),
    denied: state('Blocked. Allow it in your browser\u2019s site settings.', 'warn'),
    unavailable: state('Not available here', 'warn'),
  }[app.mic] || chip('allow-mic', 'Allow');
  return row('Microphone', 'Clappin listens only while you hold your shortcut.', control);
}

function demoCard(app) {
  const { profile } = app;
  const totals = demoTotals();
  const count = parseTranscript(app.pasted).length;
  const paste = app.pasting ? `
    <div class="paste">
      <strong>Paste a transcript</strong>
      <p>One thought per line works best. Long lines are cut at the end of a sentence.</p>
      <textarea id="paste-text" rows="7" aria-label="Transcript" placeholder="Paste or type what you said">${esc(app.pasted)}</textarea>
      <div class="paste-foot">
        <button class="link-btn" data-action="paste-sample">Fill with a sample</button>
        <span>${chip('paste-close', 'Cancel')} <button class="btn primary small" data-action="paste-add" ${count ? '' : 'disabled'}>${count ? `Add ${count} ${plural(count, 'entry', 'entries')}` : 'Add'}</button></span>
      </div>
    </div>` : '';
  const status = totals.entries ? `
    <div class="demo-status">
      <strong>${totals.entries} demo ${plural(totals.entries, 'entry', 'entries')}${totals.words ? ` \u00B7 ${totals.words.toLocaleString('en')} words \u00B7 ${totals.fillers} fillers found` : ''}</strong>
      ${chip('clear-sample', 'Remove demo data')}
    </div>` : '';
  return `<div id="demo-data">${section('flask', 'Demo data', 'Fill the boards with sample data. Practice stays live.', `
    <div class="set-row">
      <div class="set-text"><strong>Demo transcripts</strong><p>Add words without speaking, to fill Progress. Each line becomes a thought from today and is checked for filler words. Everything stays in this browser.</p></div>
      <div class="set-buttons">
        ${chip('seed-sample', 'Load sample \u00B7 14 days')}
        ${chip('choose-file', 'Choose file\u2026')}
        ${chip('paste-open', 'Paste text\u2026')}
        <input type="file" id="demo-file" accept=".txt,text/plain" hidden>
      </div>
      ${paste}${status}
      ${app.demoNote ? `<p class="set-note">${esc(app.demoNote)}</p>` : ''}
    </div>`)}</div>`;
}

function settings(app) {
  const { profile } = app;
  const custom = !SHORTCUTS.some((s) => s.code === profile.shortcut.code);
  const keys = [...SHORTCUTS, ...(custom ? [profile.shortcut] : [])]
    .map((s) => `<button class="seg ${profile.shortcut.code === s.code ? 'on' : ''}" data-action="shortcut-set" data-code="${s.code}">${esc(s.label)}</button>`)
    .join('');
  const accent = ACCENTS.find((a) => a.id === profile.accent) || ACCENTS[0];
  const accents = ACCENTS.map((a) => `<button class="seg ${profile.accent === a.id ? 'on' : ''}" data-action="accent-set" data-id="${a.id}">${a.label}</button>`).join('');
  const goals = GOALS.filter((g) => g.id !== 'custom' || profile.goals.includes('custom')).map((g) => {
    const rank = profile.goals.indexOf(g.id);
    const label = g.id === 'custom' && profile.customGoal ? profile.customGoal : g.label;
    return `<button class="goal-pick ${rank >= 0 ? 'on' : ''}" data-action="goal-set" data-id="${g.id}" aria-pressed="${rank >= 0}">${rank >= 0 ? `<b>${rank + 1}</b>` : ''}${esc(label)}</button>`;
  }).join('');
  const saved = log.all().length;
  const shortcutDetail = app.recordingKey
    ? '<b class="warn-text">Press the key you want. Esc cancels.</b>'
    : `Hold <b>${esc(profile.shortcut.label)}</b> and speak. Let go to stop.`;

  return `
    <div class="settings">
      <div class="set-title"><h2>Settings</h2><p>Everything here saves the moment you change it.</p></div>

      ${section('keyboard', 'Shortcuts', 'How you start and stop talking.', `
        ${row('Shortcut', shortcutDetail, `<div class="segs" role="group" aria-label="Shortcut">${keys}<button class="seg ${app.recordingKey ? 'on' : ''}" data-action="record-key-settings">${app.recordingKey ? 'Listening\u2026' : 'Record your own'}</button></div>`)}
        ${row('Where it works', 'A web page can only hear keys while its tab is in front. The Mac app works in every app.', state('This tab', 'mute'))}`)}

      ${section('mic', 'Microphone', 'What Clappin listens with.', `
        ${row('Input', 'Your browser uses the microphone your computer is set to, so switching headphones just works.', state('Auto-detect', 'mute'))}
        ${microphoneRow(app)}
        ${row('Words as you speak', 'Chrome and Edge write down what you said, for the checks and the filler count.', app.canRecognize ? state('Available') : state('Not in this browser', 'warn'))}`)}

      ${section('shield', 'Privacy', 'What leaves this browser, and what stays.', `
        ${row('Your voice', 'While you hold the shortcut, the recording becomes one short clip, is checked and thrown away. Nothing is stored.', state('Never saved'))}
        ${row('Your practice history', `Saved only in this browser, including the words you said, for your Daily Wrap-up. ${saved.toLocaleString('en')} ${plural(saved, 'entry', 'entries')} saved so far.`, chip('delete-log', 'Delete all\u2026', saved ? '' : 'disabled'))}
        ${row('Sound check', app.status.soundCheck ? 'A practice word is sent to a speech service to be scored sound by sound, then dropped.' : 'The key is not set on this server, so words are checked from what your browser heard. Nothing extra is sent.', app.status.soundCheck ? state('On') : state('Key not set', 'mute'))}`)}

      ${section('sparkle', 'Coaching', 'How practice sounds.', `
        ${row('Voice for \u201CHear it\u201D', `The English you hear when Clappin says a word or sentence. Using: ${esc(accent.label)} (${accent.lang}).`, `<div class="segs" role="group" aria-label="Voice">${accents}</div>`,
          `<div class="set-extra">${chip('hear-accent', `${icon.speaker} Hear it`, `data-id="${accent.id}"`)}<span>Your computer\u2019s own voices are used. Install a better English voice in its settings for a more natural sound.</span></div>`)}`)}

      ${section('person', 'Account', 'You and what you\u2019re working on.', `
        ${row('Name', '', `<input class="set-input" id="settings-name" value="${esc(profile.name)}" maxlength="30" placeholder="Your name" aria-label="Your name">`)}
        <div class="set-row"><div class="set-text"><strong>Goals</strong><p>Pick up to three. The first is your main focus.</p></div><div class="goal-picks">${goals}</div></div>
        ${row('Get started guide', profile.guideHidden ? 'Hidden on Today. Bring it back any time.' : 'Shown on Today until you finish it.', profile.guideHidden ? `<button class="btn ghost-btn small" data-action="guide-show">Show the guide</button>` : '')}
        ${row('Start over', 'Go through the welcome questions again. Your answers stay filled in.', `<button class="btn ghost-btn small" data-action="rerun-onboarding">Run onboarding again</button>`)}
        ${row('Clear everything', 'Remove your name, goals and practice history from this browser.', `<button class="btn ghost-btn small" data-action="reset">Clear my data</button>`)}`)}

      ${demoCard(app)}

      ${section('download', 'Clappin for Mac', 'The full version.', row('Download the Mac app', 'Hold your shortcut in any app, with a daily wrap-up built from what you actually said.', `<a class="btn primary small" href="${MAC_DOWNLOAD_URL}" target="_blank" rel="noopener">Download</a>`))}

      <p class="fine set-foot">Clappin on the web \u00B7 built for the India Runs on Voice hackathon \u00B7 <a href="${REPO_URL}" target="_blank" rel="noopener">Source</a></p>
    </div>`;
}

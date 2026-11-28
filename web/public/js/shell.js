// The app around the sessions: the sidebar and the Today, Practice, Progress and Settings screens.

import { GOALS, goalById, detail } from './plan.js';
import { ACCENTS } from './speak.js';
import { perDay, topFillers, whatToWork } from './stats.js';
import * as charts from './charts.js';
import { esc, img, wordmark, shortcutKeycap, MAC_DOWNLOAD_URL, REPO_URL, plural } from './ui.js';
import { SHORTCUTS } from './shortcuts.js';
import { log } from './store.js';

export const ROUTES = [
  { id: 'today', label: 'Today', icon: 'icon-daily-plan' },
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
        <div class="mic-card"><i class="${ready ? 'green' : 'amber'}"></i><div><strong>${ready ? 'Ready to listen' : 'Set up needed'}</strong><span>${ready ? `Hold ${esc(app.profile.shortcut.label)} in a session` : 'Needs the microphone'}</span></div></div>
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

export function shellView(app) {
  const views = { today, practice, progress, settings };
  const title = ROUTES.find((r) => r.id === app.route).label;
  return `
    <div class="shell">
      ${sidebar(app)}
      <div class="main-col">
        ${topbar(app, title)}
        <main class="content route-${app.route}">${views[app.route](app)}</main>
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
        <p>The Mac app lives in your menu bar. Hold your shortcut in <em>any</em> app to dictate, and it coaches your speaking as you work. This web version only listens while this tab is in front.</p>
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
    ${app.profile.demo ? `<div class="demo-banner"><span><strong>Demo mode.</strong> Scores in practice are examples, not a measure of your voice.</span><button class="link-btn light" data-action="leave-demo">Set up for real</button></div>` : ''}
    <section class="hero">
      <div class="hero-copy">
        <small>${date}</small>
        <h2>${greeting()}, <em>${esc(profile.name || 'there')}</em>.</h2>
        <p>${line}</p>
        <div class="hero-cta">
          <button class="btn amber big" data-action="start-daily">${esc(offer.button)}</button>
          <span class="hero-hold">Or hold ${shortcutKeycap(profile.shortcut, 'small')} in a session</span>
        </div>
      </div>
      ${img('clapp-achiever', { cls: 'hero-art', alt: 'Clapp on a podium', width: 230 })}
    </section>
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

function settings(app) {
  const { profile } = app;
  const accents = ACCENTS.map((a) => `<button class="seg ${profile.accent === a.id ? 'on' : ''}" data-action="accent-set" data-id="${a.id}">${a.label}</button>`).join('');
  const goals = GOALS.map((g) => {
    const on = profile.goals.includes(g.id);
    return `<button class="goal-toggle ${on ? 'on' : ''}" data-action="goal-set" data-id="${g.id}" aria-pressed="${on}">${img(g.icon, { width: 22 })}${g.label}${on ? `<b>${profile.goals.indexOf(g.id) + 1}</b>` : ''}</button>`;
  }).join('');
  const custom = !SHORTCUTS.some((s) => s.code === profile.shortcut.code);
  const keys = [...SHORTCUTS, ...(custom ? [profile.shortcut] : [])]
    .map((s) => `<button class="seg ${profile.shortcut.code === s.code ? 'on' : ''}" data-action="shortcut-set" data-code="${s.code}">${esc(s.label)}</button>`)
    .join('');

  return `
    <div class="settings">
      <section class="panel"><h3>Your name</h3><p class="muted">Shown on the Today screen.</p><input class="ob-input left" id="settings-name" value="${esc(profile.name)}" maxlength="30" aria-label="Your name"></section>
      <section class="panel"><h3>Goals</h3><p class="muted">Pick up to three, most important first. They decide what is in today's session.</p><div class="goal-toggles">${goals}</div></section>
      <section class="panel row-between"><div><h3>Voice for \u201CHear it\u201D</h3><p class="muted">The accent you want to learn from.</p></div><div class="segs" role="group" aria-label="Voice">${accents}</div></section>
      <section class="panel row-between"><div><h3>Hold to talk</h3><p class="muted">Works while this tab is in front.</p></div><div class="segs" role="group" aria-label="Shortcut">${keys}<button class="seg" data-action="record-key-settings">${app.recordingKey ? 'Press a key\u2026' : 'Your own'}</button></div></section>
      <section class="panel"><h3>Sound check</h3><p class="muted">${app.status.soundCheck ? 'On. Words are scored sound by sound.' : 'The key is not set on this server, so words are checked from what your browser heard. Everything else works the same.'}</p></section>
      <section class="panel"><h3>Privacy</h3><p class="muted">Audio is recorded only while you hold the key, turned into one short clip, checked and thrown away. Your name, goals and practice history stay in this browser.</p><button class="btn ghost-btn" data-action="reset">Clear my data and start again</button></section>
      <section class="panel row-between"><div><h3>Clappin for Mac</h3><p class="muted">Hold your shortcut in any app, with a daily wrap-up built from what you actually said.</p></div><a class="btn primary" href="${MAC_DOWNLOAD_URL}" target="_blank" rel="noopener">Download</a></section>
      <p class="fine">Built for the India Runs on Voice hackathon \u00B7 <a href="${REPO_URL}" target="_blank" rel="noopener">Source</a></p>
    </div>`;
}


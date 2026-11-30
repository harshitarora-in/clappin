// The first-run screens, in the same order and look as the Mac app's. Steps that only make sense on a Mac
// (system permissions, how much you talk, when the evening session runs) are replaced by what a browser needs.

import { GOALS, goalById } from './plan.js';
import { ACCENTS } from './speak.js';
import { esc, icon, img, shortcutKeycap, bubble } from './ui.js';
import { SHORTCUTS } from './shortcuts.js';

export const GROUPS = ['Intro', 'About you', 'Set up', 'Review'];

export const STEPS = [
  { id: 'welcome', group: 0, theme: 'spot' },
  { id: 'how', group: 0, theme: 'cream' },
  { id: 'name', group: 1, theme: 'tint' },
  { id: 'goals', group: 1, theme: 'peach' },
  { id: 'accent', group: 1, theme: 'tint' },
  { id: 'shortcut', group: 2, theme: 'cream' },
  { id: 'permissions', group: 2, theme: 'peach' },
  { id: 'tryit', group: 2, theme: 'glow' },
  { id: 'review', group: 3, theme: 'waves' },
];

const ACCENT_COPY = {
  indian: 'Clear Indian English. The one most people around you speak.',
  american: 'General American, as in most calls, films and software.',
  british: 'Standard British English.',
};
export const ACCENT_SAMPLE = "Let's check the schedule for Wednesday.";

export const stepIndex = (id) => STEPS.findIndex((s) => s.id === id);

/** Whether the person can move on from this step. */
export function canContinue(app) {
  const { profile } = app;
  switch (STEPS[profile.step].id) {
    case 'name': return profile.name.trim().length > 0;
    case 'goals': return profile.goals.length > 0 && (!profile.goals.includes('custom') || profile.customGoal.trim().length > 0 || profile.goals.length > 1);
    default: return true;
  }
}

// ---- Pieces ------------------------------------------------------------------------------------------------------

function header(step, index) {
  const chips = GROUPS.map((name, g) => {
    const state = g < step.group ? 'done' : g === step.group ? 'now' : '';
    return `<span class="ob-chip ${state}">${state === 'done' ? '\u2713 ' : state === 'now' ? '<i></i>' : ''}${name}</span>`;
  }).join('');
  return `<header class="ob-head"><div class="ob-chips">${chips}</div><div class="ob-bar"><span style="width:${((index + 1) / STEPS.length) * 100}%"></span></div></header>`;
}

const footer = ({ info = '', back = true, next = 'Continue', disabled = false, accent = false, action = 'ob-next' }) => `
  <footer class="ob-foot">
    ${info ? `<p class="ob-info">${info}</p>` : ''}
    <div class="ob-buttons">
      ${back ? '<button class="btn ghost-btn" data-action="ob-back">Back</button>' : ''}
      <button class="btn ${accent ? 'amber' : 'primary'}" data-action="${action}" data-continue ${disabled ? 'disabled' : ''}>${next}</button>
    </div>
  </footer>`;

// ---- Steps -------------------------------------------------------------------------------------------------------

function welcome() {
  const flow = [
    ['Speak as you normally do', 'Prompts, emails, messages, in any app'],
    ['It lands in your input box', 'Cleaned, with no fillers'],
    ['Train on your own mistakes', 'A short session when the day ends'],
  ];
  return {
    body: `
      <div class="ob-welcome">
        <div class="ob-welcome-copy">
          <h1>Speak as usual.<br><em>Get coached tonight.</em></h1>
          <p>Dictate your prompts, emails and messages in any app. Clappin types the cleaned-up version for you, remembers your slips, and trains you on them when the day ends.</p>
          <ol class="ob-flow">${flow.map(([title, detail], i) => `<li><b>${i + 1}</b><span><strong>${title}</strong>${detail}</span></li>`).join('')}</ol>
          <p class="ob-web-note">The Mac app listens in every app. This web version listens while the tab is open: talk in a session or hold your shortcut on any screen, then see your day in the Wrap-up.</p>
        </div>
        ${img('clapp-achiever', { cls: 'ob-welcome-art', alt: 'Clapp, the Clappin mascot, on a podium' })}
      </div>`,
    foot: `
      <footer class="ob-foot">
        <p class="ob-info">About 2 minutes</p>
        <div class="ob-buttons"><button class="btn amber" data-action="ob-next">Get started</button></div>
        <button class="link-btn" data-action="demo-start">Skip setup and look around with sample data</button>
      </footer>`,
  };
}

function how() {
  const apps = ['chatgpt', 'claude', 'cursor', 'vscode', 'slack', 'gmail', 'mail', 'zoom', 'messages', 'notes', 'chrome', 'safari'];
  const topics = [
    ['icon-pronunciation', 'Improve pronunciation', 'Words you trip on, said again out loud'],
    ['icon-grammar', 'Grammar insights', 'Slips like \u201CI am wanting\u201D'],
    ['icon-filler-words', 'Filler words', '\u201Cbasically\u201D and \u201Clike\u201D, and how often'],
    ['icon-pace', 'Pace', 'When you rush, and where to slow down'],
  ];
  return {
    body: `
      <h1 class="ob-title">How Clappin works</h1>
      <p class="ob-sub">Speak as usual all day. Clappin captures it and cleans it as you work, then trains you on your own mistakes when the day ends.</p>
      <div class="ob-how">
        <article class="how-card">
          <div class="how-art tint">
            <div class="app-grid">${apps.map((a) => `<span class="app-tile ${a === 'gmail' ? 'lit' : ''}">${img(`app-${a}`, { width: 34 })}</span>`).join('')}</div>
            <div class="wave" aria-hidden="true">${Array.from({ length: 23 }, (_, i) => `<i style="height:${6 + Math.abs(Math.sin(i * 0.9)) * 22}px"></i>`).join('')}</div>
            <small>The Mac app works wherever you can type</small>
          </div>
          <div class="how-copy"><p class="how-tag"><b>1</b> All day</p><h3>Speak as you normally do</h3><p>Prompts, emails, messages. Hold your shortcut in any app and talk. In the browser it works while this tab is open.</p></div>
        </article>
        <article class="how-card">
          <div class="how-art cream">
            <div class="how-said">So basically, can you maybe write an email to Priya like, about the deck</div>
            <span class="how-pill">3 fillers found</span>
            <div class="how-lands"><small>Lands in the Mac app, cleaned</small><strong>Can you write an email to Priya about the deck?</strong></div>
          </div>
          <div class="how-copy"><p class="how-tag"><b>2</b> As you speak</p><h3>It lands in your input box</h3><p>Clappin captures it, trims the fillers and fixes the slips, then types it where your cursor is.</p></div>
        </article>
        <article class="how-card">
          <div class="how-art dark">
            ${topics.map(([i, t, s]) => `<div class="topic">${img(i, { width: 38 })}<div><strong>${t}</strong><span>${s}</span></div></div>`).join('')}
          </div>
          <div class="how-copy"><p class="how-tag"><b>3</b> When the day ends</p><h3>Train on what you got wrong</h3><p>A short session built from the mistakes you actually made today. Each drill starts with a short lesson.</p></div>
        </article>
      </div>`,
    foot: footer({}),
  };
}

function nameStep(app) {
  const name = app.profile.name.trim();
  return {
    body: `
      <div class="ob-center">
        ${bubble(`<span>Let's set you up. It takes about two minutes.</span>`, { pose: 'listening', width: 96, title: name ? `Nice to meet you, ${esc(name)}.` : 'Nice to meet you.' })}
        <h1 class="ob-title">First, what should Clapp call you?</h1>
        <p class="ob-sub">Just your first name. It shows up on your Today screen.</p>
        <input class="ob-input" id="name-input" value="${esc(app.profile.name)}" placeholder="Your first name" maxlength="30" autocomplete="given-name" autofocus aria-label="Your first name">
      </div>`,
    foot: footer({ disabled: !canContinue(app) }),
  };
}

function goalsStep(app) {
  const { goals, customGoal } = app.profile;
  const cards = GOALS.map((goal) => {
    const order = goals.indexOf(goal.id) + 1;
    const full = goals.length >= 3 && !order;
    return `
      <button class="goal ${order ? 'on' : ''}" data-action="goal" data-id="${goal.id}" aria-pressed="${order ? 'true' : 'false'}" ${full ? 'aria-disabled="true"' : ''}>
        <span class="goal-top">${img(goal.icon, { width: 28 })}<strong>${goal.label}</strong>${order ? `<b class="order">${order}</b>` : `<span class="plus">${icon.plus}</span>`}</span>
        <span class="goal-sub">${goal.sub}</span>
        <span class="goal-trains"><small>Trains</small>${goal.skills.length ? goal.skills.join(' \u00B7 ') : 'Chosen from your own words'}</span>
      </button>`;
  }).join('');

  const slots = [0, 1, 2]
    .map((i) => {
      const goal = goalById(goals[i]);
      return goal
        ? `<div class="plan-slot"><b class="order ${i ? 'soft' : ''}">${i + 1}</b><div><strong>${goal.label}</strong><span>${goal.skills.join(' \u00B7 ') || esc(customGoal) || 'Your own goal'}</span></div></div>`
        : `<div class="plan-slot empty"><b class="order dashed">${i + 1}</b><span>${i === 2 ? 'Optional' : 'Pick one'}</span></div>`;
    })
    .join('');

  return {
    body: `
      <h1 class="ob-title">What do you want to get better at?</h1>
      <p class="ob-sub">Pick up to three, most important first. Each one tells Clapp which skills to watch.</p>
      <div class="goal-grid">${cards}</div>
      ${goals.includes('custom') ? `<input class="ob-input wide" id="custom-goal" value="${esc(customGoal)}" placeholder="Tell Clapp in a few words, like \u201Cexplain my code to non-engineers\u201D" maxlength="120" aria-label="Your own goal">` : ''}
      <div class="plan"><div class="plan-title"><small>Your focus plan</small><span>Three keeps practice short.</span></div>${slots}</div>`,
    foot: footer({ info: `${goals.length} of 3 picked`, disabled: !canContinue(app) }),
  };
}

function accentStep(app) {
  const cards = ACCENTS.map((accent) => {
    const on = app.profile.accent === accent.id;
    return `
      <div class="accent ${on ? 'on' : ''}" role="radio" aria-checked="${on}" tabindex="0" data-action="accent" data-id="${accent.id}">
        <span class="accent-top"><strong>${accent.label}</strong><span class="radio ${on ? 'on' : ''}">${on ? icon.check : ''}</span></span>
        <p>${ACCENT_COPY[accent.id]}</p>
        <button class="chip-btn" data-action="hear-accent" data-id="${accent.id}">${icon.speaker}<span>Hear it</span></button>
      </div>`;
  }).join('');
  return {
    body: `
      <h1 class="ob-title">Which English should Clapp speak?</h1>
      <p class="ob-sub">When you tap \u201CHear it\u201D on a word or sentence, this is the voice you will hear. You can change it anytime in Settings.</p>
      <div class="accent-row" role="radiogroup" aria-label="Voice">${cards}</div>`,
    foot: footer({ info: 'Voices come from your browser, so nothing is sent anywhere.<br><b>Tap Hear it on each to compare</b>' }),
  };
}

function shortcutStep(app) {
  const current = app.profile.shortcut;
  const presets = SHORTCUTS.map((s) => {
    const on = current.code === s.code;
    return `
      <button class="short ${on ? 'on' : ''}" data-action="shortcut" data-code="${s.code}">
        ${on ? `<span class="tick">${icon.check}</span>` : ''}
        <span class="short-art">${shortcutKeycap(s)}</span>
        <strong>Hold ${esc(s.label)}</strong>
        <p>${esc(s.note)}</p>
        <span class="short-foot"><i class="green"></i>${s.permission}</span>
      </button>`;
  }).join('');
  const custom = !SHORTCUTS.some((s) => s.code === current.code);
  const waiting = app.recordingKey;
  const own = `
      <button class="short ${custom || waiting ? 'on' : ''}" data-action="record-key">
        ${custom && !waiting ? `<span class="tick">${icon.check}</span>` : ''}
        <span class="short-art">${custom && !waiting ? shortcutKeycap(current) : `<span class="keycap-empty">${waiting ? '\u2026' : icon.plus}</span>`}</span>
        <strong>${custom && !waiting ? `Hold ${esc(current.label)}` : 'Your own'}</strong>
        <p>${waiting ? 'Press the key you want to hold. Esc to cancel.' : 'Pick any single key, like F8 or Right Alt.'}</p>
        <span class="short-foot"><i class="grey"></i>${waiting ? 'Waiting for a key' : 'Tap to record'}</span>
      </button>`;
  return {
    body: `
      <h1 class="ob-title">Pick your shortcut.</h1>
      <p class="ob-sub">Hold it to talk, let go to stop. Clappin hears nothing until you press it.</p>
      <div class="short-row">${presets}${own}</div>`,
    foot: footer({ info: 'You can change this anytime in Settings' }),
  };
}

function permissionsStep(app) {
  const mic = app.mic;
  const rows = [
    {
      icon: 'icon-record',
      title: 'Microphone',
      body: mic === 'denied' ? 'It looks blocked. Click the lock in the address bar, allow the microphone, then tap Allow again.' : 'So Clappin can hear you, only while you hold your shortcut.',
      state: mic === 'granted' ? 'ok' : 'ask',
      label: mic === 'granted' ? 'Allowed' : mic === 'unavailable' ? 'No microphone' : 'Allow',
      action: 'allow-mic',
    },
    {
      icon: 'icon-listen',
      title: 'Words as you speak',
      body: app.canRecognize ? 'Your browser writes down what you say, live. Built in, nothing to allow.' : 'This browser cannot write words live. Chrome or Edge can. Practice still works with typing.',
      state: app.canRecognize ? 'ok' : 'off',
      label: app.canRecognize ? 'Ready' : 'Not here',
    },
    {
      icon: 'icon-pronunciation',
      title: 'Sound-by-sound check',
      body: app.status.soundCheck ? 'Scores each sound in a word and says which to fix. Turned on for this site.' : 'Scores each sound in a word. The key is not set on this server, so words are checked from what your browser heard.',
      state: app.status.soundCheck ? 'ok' : 'off',
      label: app.status.soundCheck ? 'On' : 'Key not set',
    },
  ];
  const ready = rows.filter((r) => r.state === 'ok').length;
  const list = rows
    .map(
      (r) => `
      <div class="perm">
        <span class="perm-icon">${img(r.icon, { width: 30 })}</span>
        <div><strong>${r.title}</strong><p>${r.body}</p></div>
        ${r.state === 'ask' ? `<button class="btn primary" data-action="${r.action}">${r.label}</button>` : `<span class="perm-state ${r.state}">${r.state === 'ok' ? icon.check : ''}${r.label}</span>`}
      </div>`,
    )
    .join('');
  return {
    body: `
      <h1 class="ob-title">Allow what Clappin needs.</h1>
      <p class="ob-sub">Only the microphone needs your say-so. Audio is recorded only while you hold your shortcut, and never stored.</p>
      <div class="perm-list">${list}</div>`,
    foot: footer({ info: `${ready} of 3 ready`, next: mic === 'granted' ? 'Continue' : 'Skip for now' }),
  };
}

function tryItStep(app) {
  const { shortcut } = app.profile;
  const text = app.tryit.text;
  return {
    body: `
      <div class="ob-center">
        <h1 class="ob-title">Hold ${esc(shortcut.label)} and say something.</h1>
        <p class="ob-sub">Let go when you're done. Clappin writes what it heard, right here.</p>
        <div class="tryit-key">${shortcutKeycap(shortcut, 'big')}</div>
        <div class="tryit-box ${app.tryit.listening ? 'live' : ''}" id="tryit-box" aria-live="polite">${text ? esc(text) : app.tryit.listening ? 'Listening\u2026' : app.tryit.note ? esc(app.tryit.note) : 'Your words will appear here.'}</div>
        <button class="btn amber hold" data-hold data-toggle>${icon.mic}<span id="hold-label">${app.tryit.listening ? 'Tap to stop' : 'Or tap here to talk'}</span></button>
        <p class="ob-info">Hold it once to check it works. This tab has to be in front: a web page cannot hear keys in the background.</p>
        <details class="not-working"><summary>Not working?</summary><p>Check the microphone is allowed (the lock in the address bar), that no other app is using it, and that this tab is the one in front. On a Mac, ${esc(shortcut.label)} needs no extra permission here.</p></details>
      </div>`,
    foot: footer({ info: app.profile.shortcutTested ? 'That worked.' : '', accent: true }),
  };
}

function reviewStep(app) {
  const { profile } = app;
  const goals = profile.goals.map((id) => goalById(id)?.label).filter(Boolean);
  const accent = ACCENTS.find((a) => a.id === profile.accent)?.label || 'Indian';
  const rows = [
    ['Name', `<strong>${esc(profile.name)}</strong>`, 'name', 'Edit'],
    ['Goals', goals.map((g) => `<span class="goal-chip">${esc(g)}</span>`).join(''), 'goals', 'Edit'],
    ['Voice', `${accent} English`, 'accent', 'Edit'],
    ['Shortcut', `Hold ${esc(profile.shortcut.label)}`, 'shortcut', 'Edit'],
    ['Microphone', app.mic === 'granted' ? 'Allowed' : '<span class="warn">Not allowed yet</span>', 'permissions', app.mic === 'granted' ? 'Edit' : 'Fix'],
    ['Shortcut test', profile.shortcutTested ? 'Tested' : 'Not tested', 'tryit', 'Edit'],
  ];
  return {
    body: `
      <h1 class="ob-title">Looks good${profile.name ? `, <em>${esc(profile.name)}</em>` : ''}?</h1>
      <p class="ob-sub">Here's everything you chose. Tap Edit to change anything. It all lives in Settings later too.</p>
      <div class="review">${rows.map(([label, value, step, button]) => `<div class="review-row"><small>${label}</small><div>${value}</div><button class="chip-btn dark" data-action="ob-edit" data-step="${step}">${button}</button></div>`).join('')}</div>`,
    foot: footer({ next: 'Open Clappin', accent: true, action: 'ob-finish' }),
  };
}

// ---- The whole screen --------------------------------------------------------------------------------------------

export function onboardingView(app) {
  const index = app.profile.step;
  const step = STEPS[index];
  const parts = { welcome, how, name: nameStep, goals: goalsStep, accent: accentStep, shortcut: shortcutStep, permissions: permissionsStep, tryit: tryItStep, review: reviewStep }[step.id](app);
  return `
    <div class="ob theme-${step.theme} step-${step.id}">
      ${header(step, index)}
      <main class="ob-main">${parts.body}</main>
      ${parts.foot}
    </div>`;
}

// Small pieces of markup shared by every screen. Each returns HTML and has no state of its own.

import { syllables } from './coach.js';

export const MAC_DOWNLOAD_URL = 'https://github.com/harshitarora-in/clappin/releases/latest';
export const REPO_URL = 'https://github.com/harshitarora-in/clappin';

const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
/**
 * Safari and Firefox can't listen for practice reliably (Safari sometimes offers speech recognition and then fails),
 * so Clappin asks for Chrome or Edge. Matched on the browser's name, not on whether a feature exists.
 */
export function needsChrome(ua = globalThis.navigator?.userAgent || '') {
  const firefox = /Firefox\/|FxiOS\//.test(ua);
  const safari = /Safari\//.test(ua) && !/Chrome\/|Chromium\/|CriOS\/|Edg\/|OPR\//.test(ua);
  return firefox || safari;
}

/** A short note for the Today screen when the browser can't listen. Empty in Chrome and Edge. */
export const chromeCue = () => (needsChrome()
  ? `<div class="browser-cue" role="note"><span>${icon.mic}</span><p><strong>Use Chrome or Edge for speaking practice.</strong> This browser can\u2019t listen for practice. Open Clappin in Chrome or Edge to speak. You can still type your answers.</p></div>`
  : '');

export const esc = (text) => String(text ?? '').replace(/[&<>"']/g, (c) => ESC[c]);
export const quote = (text) => `\u201C${esc(text)}\u201D`;

const svg = (body, size = 18, extra = '') => `<svg viewBox="0 0 24 24" width="${size}" height="${size}" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true" ${extra}>${body}</svg>`;

export const icon = {
  mic: svg('<rect x="9" y="3" width="6" height="11" rx="3"/><path d="M5 11a7 7 0 0 0 14 0M12 18v3"/>', 20),
  speaker: svg('<path d="M4 9v6h4l5 4V5L8 9H4z"/><path d="M16.5 8.5a5 5 0 0 1 0 7"/>', 15),
  turtle: svg('<path d="M3 15c0-4 3.5-7 8-7s8 3 8 7z"/><path d="M19 13l3-1M6 15l-1 3M15 15l1 3M3 15l-1 1"/>', 15),
  check: svg('<path d="M5 12.5l4.5 4.5L19 7.5"/>', 14, 'stroke-width="3"'),
  cross: svg('<path d="M6 6l12 12M18 6L6 18"/>', 14, 'stroke-width="3"'),
  retry: svg('<path d="M4 12a8 8 0 1 0 3-6.2"/><path d="M4 4v5h5"/>', 18),
  skip: svg('<path d="M5 5l9 7-9 7z"/><path d="M18 5v14"/>', 15),
  plus: svg('<path d="M12 5v14M5 12h14"/>', 16),
  arrow: svg('<path d="M5 12h14M13 6l6 6-6 6"/>', 14),
  keyboard: svg('<rect x="2.5" y="6" width="19" height="12" rx="2.5"/><path d="M6.5 10h.01M10 10h.01M13.5 10h.01M17 10h.01M7 14h10"/>', 18),
  shield: svg('<path d="M12 3l7 3v5c0 4.5-3 8-7 10-4-2-7-5.5-7-10V6z"/><path d="M9 12l2 2 4-4"/>', 18),
  sparkle: svg('<path d="M12 3l1.8 5.2L19 10l-5.2 1.8L12 17l-1.8-5.2L5 10l5.2-1.8zM19 16l.8 2.2L22 19l-2.2.8L19 22l-.8-2.2L16 19l2.2-.8z"/>', 18),
  person: svg('<circle cx="12" cy="9" r="3.5"/><path d="M5 20c1-4 4-6 7-6s6 2 7 6"/>', 18),
  flask: svg('<path d="M9 3h6M10 3v6l-5 9a2 2 0 0 0 1.8 3h10.4A2 2 0 0 0 19 18l-5-9V3"/><path d="M8 15h8"/>', 18),
  flame: svg('<path d="M12 3c1 3.5 5 5.5 5 10a5 5 0 0 1-10 0c0-2 1-3.2 2-4.2.2 1.2.8 2 1.6 2.4C10.2 8.6 10.5 5.5 12 3z"/>', 26),
  download: svg('<path d="M12 4v11M7 11l5 5 5-5M5 20h14"/>', 18),
};

export const img = (name, { width, alt = '', cls = '' } = {}) => `<img class="${cls}" src="/img/${name}.png" alt="${esc(alt)}"${width ? ` width="${width}"` : ''} draggable="false">`;
export const wordmark = (cls = '') => `<img class="wordmark ${cls}" src="/img/logo-wordmark.png" alt="Clappin" width="132">`;

/** "par-TIK-yuh-ler-lee" drawn as beats, with the one to push picked out. */
export function beats(respelling, cls = '') {
  return `<p class="beats ${cls}">${syllables(respelling)
    .map((s) => `<span class="${s.stressed ? 'stress' : ''}">${esc(s.text)}</span>`)
    .join('<i>\u00B7</i>')}</p>`;
}

/** A sentence with some of its words picked out. `marks` is a Set of word indexes. */
export function marked(sentence, marks = new Set()) {
  const parts = String(sentence).match(/\S+|\s+/g) || [];
  const words = [];
  let gap = '';
  let index = 0;
  for (const part of parts) {
    if (/^\s/.test(part)) gap = part;
    else {
      words.push({ text: part, gap, on: marks.has(index++) });
      gap = '';
    }
  }
  let out = '';
  let open = false;
  for (const word of words) {
    if (word.on && !open) out += `${esc(word.gap)}<mark>`;
    else if (!word.on && open) out += `</mark>${esc(word.gap)}`;
    else out += esc(word.gap);
    open = word.on;
    out += esc(word.text);
  }
  return out + (open ? '</mark>' : '');
}

/** The sentence with every use of `word` picked out. */
export function withWord(sentence, word) {
  const at = sentence.toLowerCase().indexOf(word.toLowerCase());
  if (at < 0) return esc(sentence);
  return `${esc(sentence.slice(0, at))}<mark>${esc(sentence.slice(at, at + word.length))}</mark>${esc(sentence.slice(at + word.length))}`;
}

/** "Hear it" and "Slowly" for a word or sentence. */
export const hearButtons = (text, { slowly = true, label = 'Hear it' } = {}) =>
  `<div class="hear"><button class="chip-btn" data-action="hear" data-say="${esc(text)}">${icon.speaker}<span>${label}</span></button>${slowly ? `<button class="chip-btn" data-action="hear" data-say="${esc(text)}" data-slow="1">${icon.turtle}<span>Slowly</span></button>` : ''}</div>`;

export const speakerOnly = (text) => `<button class="chip-btn round" data-action="hear" data-say="${esc(text)}" aria-label="Hear it">${icon.speaker}</button>`;

/** A keyboard key. `sub` is the small caption in the corner. */
export const keycap = (symbol, sub = '', cls = '') => `<span class="keycap ${cls}">${sub ? `<small>${esc(sub)}</small>` : ''}<b>${esc(symbol)}</b></span>`;

export const shortcutKeycap = (shortcut, cls = '') => keycap(shortcut.symbol || shortcut.label, shortcut.sub || '', cls);

/** Clapp the mascot with something to say. */
export const bubble = (text, { pose = 'coach', width = 78, title = '' } = {}) => `
  <div class="clapp-says">
    ${img(`clapp-${pose}`, { width })}
    <div class="bubble">${title ? `<strong>${esc(title)}</strong>` : ''}<span>${text}</span></div>
  </div>`;

export const plural = (n, one, many = `${one}s`) => (n === 1 ? one : many);

// Small pieces of markup shared by every screen. Each returns HTML and has no state of its own.

import { syllables } from './coach.js';

export const MAC_DOWNLOAD_URL = 'https://github.com/harshitarora-in/clappin/releases/latest';
export const REPO_URL = 'https://github.com/harshitarora-in/clappin';

const ESC = { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' };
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
  plus: svg('<path d="M12 5v14M5 12h14"/>', 16),
  arrow: svg('<path d="M5 12h14M13 6l6 6-6 6"/>', 14),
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

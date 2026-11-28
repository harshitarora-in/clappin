// The keys that can be held to talk. A web page can only hear keys while its tab is in front, so these are plain
// single keys; combinations and the fn key are things only the Mac app can listen for.

export const SHORTCUTS = [
  { code: 'MetaRight', label: 'Right \u2318', symbol: '\u2318', sub: 'right command', note: 'Right under your thumb on a Mac. On a PC this is the right Windows key.', permission: 'No permission needed' },
  { code: 'AltRight', label: 'Right \u2325', symbol: '\u2325', sub: 'right option', note: 'Right Option on a Mac, Right Alt on a PC. Rarely clashes with other shortcuts.', permission: 'No permission needed' },
];

const NAMES = { Space: 'Space', Enter: 'Enter', Backquote: '`', Tab: 'Tab', CapsLock: 'Caps', ControlRight: 'Right \u2303', ShiftRight: 'Right \u21E7', ControlLeft: 'Left \u2303', AltLeft: 'Left \u2325', MetaLeft: 'Left \u2318', ShiftLeft: 'Left \u21E7' };

/** A key the person recorded, in the same shape as the presets. */
export function customShortcut(event) {
  const code = event.code;
  const label = NAMES[code] || (/^Key[A-Z]$/.test(code) ? code.slice(3) : /^Digit\d$/.test(code) ? code.slice(5) : event.key.length > 1 ? event.key : event.key.toUpperCase());
  return { code, label, symbol: label.length > 6 ? label.slice(0, 5) : label, sub: '', note: '', permission: '' };
}

/** Keys that can't be held to talk, because the page or the browser needs them. */
export const RESERVED = new Set(['Escape', 'F5', 'F11', 'F12']);

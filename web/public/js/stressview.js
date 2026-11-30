// How the weight of a voice is shown after a pronunciation try: the beats of one word, and the words of a sentence.
// The wording matches the Mac app.

import { esc, quote } from './ui.js';
import { syllables, tokens } from './coach.js';

/** The headline for a clear word, from where the weight fell. `good` is true only when it is on the right beat. */
export function stressHeadline(stress, respelling, revealed) {
  const beats = syllables(respelling || '');
  if (!stress || beats.length < 2) return null;
  const right = (beats[stress.expectedStress - 1]?.text || '').toUpperCase();
  switch (stress.verdict) {
    case 'right':
      return { tone: 'good', title: 'Clear, and the weight is on the right beat.', lines: [] };
    case 'wrong': {
      const said = (beats[stress.heard - 1]?.text || '').toUpperCase() || `beat ${stress.heard}`;
      return {
        tone: 'bad',
        title: `The sounds are right, but the weight fell on ${quote(said)}.`,
        lines: [
          revealed
            ? "Let's move on. Listen to where the weight sits, and say it that way today."
            : `It belongs on ${quote(right)}. Say that beat louder and a little higher, and keep the others short and soft.`,
        ],
      };
    }
    case 'flat':
      return {
        tone: 'bad',
        title: 'The sounds are right, but every beat had the same weight.',
        lines: [
          revealed
            ? "Let's move on. Listen to how one beat stands out, and copy that."
            : `English lifts one beat, ${quote(right)}. Say it louder and a little higher, and let the rest go quick and quiet.`,
        ],
      };
    default:
      return { tone: 'good', title: "Clear. That's it.", lines: [], unmeasured: true };
  }
}

/** Bars for each beat of the word: how much weight each got in the voice. Only when the beats lined up. */
export function stressStrip(stress, respelling) {
  const beats = syllables(respelling || '');
  if (!stress || beats.length < 2 || stress.beatsHeard !== stress.beatsExpected || stress.weights.length !== beats.length) return '';
  const bars = beats
    .map((beat, i) => {
      const target = i === stress.expectedStress - 1;
      return `<div class="bar-col"><i class="bar${target ? ' on' : ''}" style="height:${Math.round(10 + 46 * stress.weights[i])}px"></i><span${target ? ' class="on"' : ''}>${esc(beat.text)}</span></div>`;
    })
    .join('');
  return `<div class="stress-strip" role="img" aria-label="Weight on each beat of the word"><div class="bars">${bars}</div><p class="fine">Bars: how much weight each beat got in your voice. Green is where it belongs.</p></div>`;
}

/** The sentence with the words to push picked out in amber, and the small words that go quick in grey. */
export function stressedSentence(sentence, emphasis) {
  const key = (word) => tokens(word).join('');
  const roles = new Map();
  for (const item of emphasis) if (!roles.has(key(item.word))) roles.set(key(item.word), item.role);
  return String(sentence)
    .split(/\s+/)
    .filter(Boolean)
    .map((word) => {
      const role = roles.get(key(word));
      return role === 'push' ? `<span class="w-push">${esc(word)}</span>` : role === 'quick' ? `<span class="w-quick">${esc(word)}</span>` : esc(word);
    })
    .join(' ');
}

const instruction = (label, words, tail) =>
  `<div class="instr"><p><small class="eyebrow">${esc(label)}</small> <b>${words.map((w) => quote(w)).join(', ')}</b></p><p class="fine">${esc(tail)}</p></div>`;

/** Rhythm score, which words to push or keep quick, and the rhythm advice. For a sentence only. */
export function rhythmCard(rhythm, { sentence, focus, meter }) {
  if (!rhythm || !/\s/.test(String(sentence).trim())) return '';
  const emphasis = rhythm.emphasis || [];
  const pushes = emphasis.filter((e) => e.role === 'push').map((e) => e.word);
  const quick = emphasis.filter((e) => e.role === 'quick').map((e) => e.word);
  let body = '';
  if (rhythm.score != null) body += `${meter(rhythm.score, 'Rhythm')}<p><b>${esc(rhythm.headline)}</b></p>`;
  else body += '<p><small class="eyebrow">Rhythm and stress</small></p>';
  if (emphasis.length) {
    body += `<p class="stressed">${stressedSentence(sentence, emphasis)}</p>`;
    if (pushes.length) body += instruction('Push', pushes, 'Say these louder and a little longer than the rest.');
    else if (focus) body += instruction('Push', [focus], 'The stress was even across the sentence. Make this the loudest word.');
    if (quick.length) body += instruction('Keep quick', quick, 'Small words go soft and fast, so the stressed words stand out.');
  } else {
    body += `<p class="fine">I couldn't tell which word stood out this time. Say it again, a little more clearly.</p>`;
  }
  body += rhythm.advice.map((line) => `<p>${esc(line)}</p>`).join('');
  return `<div class="rhythm">${body}</div>`;
}

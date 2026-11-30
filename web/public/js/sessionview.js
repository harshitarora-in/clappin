// The session screens: the rail down the left, then the overview, each drill's lesson, tries and recap, and the summary.
// Every function takes the app state and returns HTML. The rules live in runner.js.

import { streak } from './stats.js';
import { practisedDays } from './store.js';
import { PASS_MARK, DELIVERY_TOPICS, missedWords, segments, fillerCounts, syllables } from './coach.js';
import { MISSES_BEFORE_ANSWER } from './runner.js';
import { dayNumber } from './plan.js';
import { talkShape } from './charts.js';
import { stressHeadline, stressStrip, rhythmCard } from './stressview.js';
import { esc, quote, icon, img, beats, marked, withWord, hearButtons, speakerOnly, bubble, plural, shortcutKeycap, needsChrome } from './ui.js';

const TALKS = new Set(['filler', 'delivery']);

// ---- The rail ----------------------------------------------------------------------------------------------------

function rail(app) {
  const r = app.runner;
  const items = [];
  if (r.isDaily) items.push({ label: 'Overview', state: r.step.type === 'overview' ? 'now' : 'done' });
  r.drills.forEach((drill, i) => {
    const here = r.step.type === 'drill' && r.step.index === i;
    const past = r.step.type === 'summary' || (r.step.type === 'drill' && r.step.index > i);
    items.push({ label: drill.title, sub: drill.kindLabel, state: here ? (r.passed.has(drill.id) ? 'now done' : 'now') : past ? (r.passed.has(drill.id) ? 'done' : 'todo') : 'todo' });
  });
  items.push({ label: 'Summary', state: r.step.type === 'summary' ? 'now' : 'todo' });
  return `
    <aside class="rail">
      <small class="eyebrow">${r.isDaily ? "Today's session" : 'Practice'}</small>
      <ol>${items.map((it) => `<li class="${it.state}"><i>${it.state.includes('done') ? icon.check : ''}</i><span><b>${esc(it.label)}</b>${it.sub ? `<small>${esc(it.sub)}</small>` : ''}</span></li>`).join('')}</ol>
      <button class="rail-exit" data-action="exit-session">Exit session</button>
    </aside>`;
}

export function sessionView(app) {
  return `<div class="sess">${rail(app)}<main class="sess-main" id="stage">${stage(app)}</main></div>`;
}

// ---- Which screen ------------------------------------------------------------------------------------------------

export function stage(app) {
  const r = app.runner;
  if (r.step.type === 'overview') return overview(app);
  if (r.step.type === 'summary') return summary(app);
  if (r.phase.type === 'lesson') return lesson(app);
  if (r.phase.type === 'rep') return rep(app);
  return recap(app);
}

function head(app, suffix) {
  const r = app.runner;
  return `<p class="eyebrow">Drill ${r.step.index + 1} of ${r.drills.length} \u00B7 ${suffix}</p><h1 class="sess-title">${esc(r.drill.title)}</h1>`;
}

// ---- Overview ----------------------------------------------------------------------------------------------------

function overview(app) {
  const r = app.runner;
  const rows = r.drills.map((d) => `<li><span class="tag">${esc(d.kindLabel)}</span><b>${esc(d.title)}</b></li>`).join('');
  return `
    ${bubble('Each one starts with a short lesson, so you know why it matters. Then you try it out loud.', { pose: 'coach', width: 112 })}
    <h1 class="sess-title lg">${r.drills.length} ${plural(r.drills.length, 'thing')} for you</h1>
    <p class="sess-sub">About two minutes each. You can hear every sentence before you say it.</p>
    <section class="card"><ul class="overview-list">${rows}</ul></section>
    <button class="btn primary big wide-btn" data-action="runner-start">Start</button>`;
}

/** The same quiet "skip" action on every drill page: beside the main button, never under it. */
const skipButton = () => `<button class="skip-btn" data-action="skip-drill" aria-label="Skip this drill">${icon.skip}<span>Skip drill</span></button>`;

// ---- Lessons -----------------------------------------------------------------------------------------------------

const exampleRow = (wrong, right) => `
  <div class="ex"><p class="wrong"><i>${icon.cross}</i><s>${esc(wrong)}</s></p><p class="right"><i>${icon.check}</i><b>${esc(right)}</b>${speakerOnly(right)}</p></div>`;

function lesson(app) {
  const r = app.runner;
  const { drill } = r;
  const skip = skipButton();
  const go = '<button class="btn primary big" data-action="runner-next">Got it, let me try</button>';
  let body;

  if (drill.type === 'fix' || drill.type === 'filler') {
    const l = r.lesson(drill);
    const fix = drill.type === 'fix';
    const [first, ...more] = l.examples;
    body = `
      ${bubble(fix ? (drill.seen ? 'You slipped on this in what you said. Here is the idea, then you try.' : 'People slip on this one all the time. Here is the idea, then you try.') : `Fillers are normal. Let's see how many sneak in when you talk. Today's one is ${quote(drill.word)}.`)}
      <section class="card"><small class="eyebrow dim">${fix ? 'An example' : 'What it sounds like'}</small>${exampleRow(first.wrong, first.right)}</section>
      <section class="card">
        <small class="eyebrow">${fix ? 'The rule' : 'What it is'}</small><p>${esc(l.rule)}</p>
        <small class="eyebrow dim">${fix ? 'Why it slips' : 'Why it happens'}</small><p>${esc(l.why)}</p>
        <div class="remember"><small>${fix ? 'How to remember' : 'How to cut it'}</small><p>${esc(l.trick)}</p></div>
      </section>
      ${more.length ? `<section class="card"><small class="eyebrow dim">More examples</small>${more.map((e) => exampleRow(e.wrong, e.right)).join('')}</section>` : ''}`;
  } else if (drill.type === 'say') {
    const w = drill.word;
    body = `
      ${bubble('Listen first, then say it.')}
      <section class="card word-card">
        <h2 class="word">${esc(w.word)}</h2>${beats(w.respelling)}${hearButtons(w.word)}
        <hr><small class="eyebrow">How to say it</small><p>${esc(w.tip)}</p>
        <small class="eyebrow dim">In a sentence</small><p class="row-hear">${esc(w.sentence)}${hearButtons(w.sentence, { slowly: false })}</p>
      </section>
      ${alternativesCard(w)}`;
  } else if (drill.type === 'vocab') {
    const entry = app.content.vocab.find((v) => v.word === drill.word);
    body = `
      ${bubble(`${quote(entry.word)} works, but a sharper word shows you thought about it.`)}
      <section class="card"><small class="eyebrow dim">A plain word</small><h2 class="word">${esc(entry.word)}</h2><p>${esc(entry.why)}</p></section>
      <section class="card"><small class="eyebrow">Try one of these</small>${swapRows(entry.swaps)}
        <div class="remember"><small>How to remember</small><p>${esc(entry.tip)}</p></div></section>`;
  } else {
    body = `
      ${bubble('This one is about how you sound, not what you say. Talk for about 30 seconds and I will show you.')}
      <section class="card">
        <small class="eyebrow">What I look at</small>
        <div class="looks">${[['icon-pace', 'Pace', 'How fast you talk'], ['icon-listen', 'Pauses', 'Where you stop, and for how long'], ['icon-pronunciation', 'Pitch', 'How much your voice moves'], ['icon-record', 'Endings', 'Whether statements go up like questions']].map(([i, t, s]) => `<div>${img(i, { width: 30 })}<span><b>${t}</b>${s}</span></div>`).join('')}</div>
        <div class="remember"><small>Measured in your browser</small><p>Only the shape of your voice is measured. Nothing is uploaded or kept.</p></div>
      </section>`;
  }
  return `${head(app, `${esc(drill.kindLabel).toUpperCase()} \u00B7 LESSON`)}${body}<div class="btn-row">${go}${skip}</div>`;
}

// ---- Other ways to say it ----------------------------------------------------------------------------------------

/** Words with what they mean and a sentence to hear, one row each. Used for sharper words and for easier ones. */
const swapRows = (list) => list.map((s) => `<div class="swap"><div><b>${esc(s.word)}</b> <span>${esc(s.meaning)}</span><p>${esc(s.example)}</p></div>${speakerOnly(s.example)}</div>`).join('');

/** On a hard word's lesson: easier words that do the same job, to use in real emails and meetings. */
function alternativesCard(word) {
  if (!word.alternatives?.length) return '';
  return `
      <section class="card">
        <small class="eyebrow">Say it another way</small>
        <p class="hint">Same idea, easier to say. Use these in your emails and meetings whenever ${quote(word.word)} feels like a stumble.</p>
        ${swapRows(word.alternatives)}
      </section>`;
}

// ---- Tries -------------------------------------------------------------------------------------------------------

function repCard(app) {
  const r = app.runner;
  const { drill, rep: rp, feedback: f } = r;
  const topic = DELIVERY_TOPICS[(dayNumber() + (drill.type === 'filler' ? 2 : 0)) % DELIVERY_TOPICS.length];

  if (drill.type === 'fix') {
    const marks = f.type === 'heard' && !f.passed ? missedWords(f.heard, rp.target) : new Set();
    const learned = r.misses > 0 || r.repDone;
    const l = r.lesson(drill);
    return `
      <section class="card">
        <small class="eyebrow dim">${rp.said ? 'Your sentence' : esc(rp.label)}</small>
        ${rp.said ? `<small class="eyebrow dim sm">You said</small><p class="said">${quote(rp.said)}</p><small class="eyebrow sm">Say it like this</small>` : '<small class="eyebrow sm">Say this</small>'}
        <p class="target">${marked(rp.target, marks)}</p>
        ${hearButtons(rp.target)}
        ${learned ? `<p class="remember-line"><b>Remember:</b> ${esc(l.trick)}</p>` : ''}
      </section>`;
  }
  if (drill.type === 'say') {
    const w = drill.word;
    return `
      <section class="card">
        <small class="eyebrow dim">${rp.focus === rp.target ? 'The word' : 'In a sentence'}</small>
        ${rp.focus === rp.target ? `<h2 class="word">${esc(w.word)}</h2>` : `<p class="target">${withWord(rp.target, w.word)}</p>`}
        ${beats(w.respelling)}${hearButtons(rp.target)}
        ${r.revealed && !r.repDone ? `<p class="remember-line"><b>Here is how it goes.</b> ${esc(w.tip)}</p>` : ''}
        ${r.misses > 0 && w.alternatives?.length ? `<p class="try-line">Or say it another way: ${w.alternatives.map((a) => `<b>${esc(a.word)}</b>`).join(', ')}</p>` : ''}
      </section>`;
  }
  if (drill.type === 'vocab') {
    const entry = app.content.vocab.find((v) => v.word === drill.word);
    return `
      <section class="card">
        <small class="eyebrow dim">Say it with a sharper word</small>
        <p class="target">${withWord(rp.target, entry.forms.find((form) => rp.target.toLowerCase().includes(form)) || drill.word)}</p>
        ${hearButtons(rp.target, { slowly: false })}
        <p class="try-line">Try: ${entry.swaps.slice(0, 4).map((s) => `<b>${esc(s.word)}</b>`).join(', ')}</p>
        ${r.revealed && !r.repDone ? `<p class="remember-line"><b>Here is how it goes.</b> ${esc(rp.target.replace(new RegExp(`\\b${drill.word}\\b`, 'i'), entry.swaps[0].word))}</p>` : ''}
      </section>`;
  }
  return `
    <section class="card">
      <small class="eyebrow dim">Talk about</small>
      <p class="target">${esc(topic)}</p>
      <p class="talk-tip">${drill.type === 'filler' ? `Talk for about 30 seconds. Try to leave out ${quote(drill.word)}, and I will count the fillers that slip out.` : 'Talk for about 30 seconds, the way you normally would, then stop.'}</p>
    </section>`;
}

const meter = (score, label = 'Clarity') => `
  <div class="meter-row">
    <div class="meter-head"><b>${label}</b><strong class="${score >= PASS_MARK ? 'good' : 'warn'}">${score} of 100</strong><span>Pass mark ${PASS_MARK}</span></div>
    <div class="meter" role="img" aria-label="${label} ${score} out of 100, pass mark ${PASS_MARK}"><span class="${score >= PASS_MARK ? 'pass' : 'under'}" style="width:${Math.max(2, score)}%"></span><i style="left:${PASS_MARK}%"></i></div>
  </div>`;

const insightCards = (found) =>
  found.map((item) => `<div class="insight"><p class="insight-top"><b>${esc(item.sound)}</b><span class="level ${item.level}">${esc(item.label)}</span><em>${esc(item.example)}</em>${speakerOnly(item.example)}</p><p>${esc(item.place[0].toUpperCase() + item.place.slice(1))}. ${esc(item.how)}</p></div>`).join('');

export function feedbackHtml(app) {
  const r = app.runner;
  const f = r.feedback;
  const { drill } = r;
  if (!r.rep || f.type === 'none') return '';
  const note = (text) => (text ? `<p class="note">${esc(text)}</p>` : '');
  let body = '';

  switch (f.type) {
    case 'listening':
      return `<section class="card fb live"><p><i class="rec"></i><b>Listening\u2026</b> <span id="live">${esc(app.liveText || '')}</span></p></section>`;
    case 'checking':
      return `<section class="card fb"><p><b>${app.status.soundCheck && drill.type === 'say' ? 'Checking your sounds\u2026' : 'Checking\u2026'}</b></p></section>`;
    case 'nothing':
      // When the browser couldn't listen at all, the reason is shown below. Don't blame the volume of a voice.
      body = app.holdNote
        ? `<p class="bad"><b>I couldn't listen to that try.</b></p>`
        : `<p class="bad"><b>I didn't catch that.</b></p><p>Hold the key (or the button), say it a little louder and closer to the mic, then let go.</p>`;
      break;
    case 'tooShort':
      body = `<p class="warn"><b>I need a little more to go on.</b></p><p>Talk for at least ten seconds, the way you normally would, then stop. Tap the button to start and tap again to stop.</p>`;
      break;
    case 'heard':
      body = `<p>You said: ${quote(f.heard)}</p>${f.passed ? '<p class="good"><b>Yes, that is it.</b></p>' : r.revealed ? `<p class="warn"><b>Let's move on.</b> The answer is above, in orange. Say it that way once, then go to the next one.</p>` : '<p class="warn"><b>Close. The part to watch is in orange. Try once more.</b></p>'}`;
      break;
    case 'filler': {
      const word = drill.word.toLowerCase();
      const per100 = f.words ? ((f.found.length / f.words) * 100).toFixed(1) : '0';
      const text = segments(f.heard).map((s) => (s.filler ? `<mark>${esc(s.text)}</mark>` : esc(s.text))).join('');
      const counts = fillerCounts(f.found).map(([w, n]) => `<span class="chip">${esc(w)} \u00D7 ${n}</span>`).join('');
      body = `
        <p class="transcript">${text}</p>
        <p class="${f.count === 0 ? 'good' : 'warn'}"><b>${f.count === 0 ? `No ${quote(word)} at all. Nicely done.` : `${quote(word)} came up ${f.count} ${plural(f.count, 'time')}.`}</b></p>
        <p>${f.found.length === 0 ? 'No filler words in ' : `${f.found.length} filler ${plural(f.found.length, 'word')} in `}${f.words} words${f.found.length ? ` (${per100} per 100)` : ''}. ${f.found.length ? 'Pause quietly instead of filling the gap.' : ''}</p>
        ${counts ? `<div class="chips">${counts}</div>` : ''}`;
      break;
    }
    case 'vocab': {
      const o = f.outcome;
      body = `<p>You said: ${quote(f.heard)}</p>${
        o.kind === 'swapped' ? `<p class="good"><b>Nice swap: ${quote(o.word)}.</b></p>` : o.kind === 'cut' ? '<p class="good"><b>Good. You cut it out, and it reads cleaner.</b></p>' : r.revealed ? '<p class="warn"><b>Let\'s move on.</b> The sentence above shows one way to say it.</p>' : '<p class="warn"><b>I did not hear a sharper word.</b> Say the sentence again and swap in one of the words under it.</p>'
      }`;
      break;
    }
    case 'delivery':
      body = `
        <div class="shape-card">${talkShape(f.stats)}<p><span class="dot g"></span>Green: speaking <span class="dot a"></span>Amber: pauses <span class="right-note">Line: how your pitch moved</span></p></div>
        <ul class="findings">${f.findings.map((x) => `<li class="${x.tone}"><i>${x.tone === 'good' ? icon.check : '!'}</i><div><p><b>${esc(x.label)}</b> <span>${esc(x.headline)}</span></p><p>${esc(x.advice)}</p></div></li>`).join('')}</ul>`;
      break;
    case 'sound': {
      if (f.outcome === 'wrong' && !f.detail) {
        body = f.heard
          ? `<p class="bad"><b>That was a different word.</b></p><p>I heard ${quote(f.heard)}. The word is ${quote(r.rep.focus || r.rep.target)}.</p>`
          : app.holdNote
            ? `<p class="bad"><b>I couldn't listen to that try.</b></p>`
            : `<p class="bad"><b>I couldn't make that word out.</b></p><p>Say it a little slower and a bit closer to the mic.</p>`;
        break;
      }
      const verdict = { clear: [f.scored ? "Clear. That's it." : 'Heard the word.', 'good'], unsure: ['Close. Almost there.', 'warn'], wrong: ['Not quite.', 'bad'] }[f.outcome];
      const respelling = drill.word?.respelling;
      const weight = f.scored && f.outcome === 'clear' ? stressHeadline(f.stress, respelling, r.revealed) : null;
      if (weight && !weight.unmeasured) {
        body = `<p class="${weight.tone}"><b>${weight.title}</b></p>${weight.lines.map((line) => `<p>${esc(line)}</p>`).join('')}`;
      } else {
        body = `<p class="${verdict[1]}"><b>${verdict[0]}</b></p>`;
        if (weight?.unmeasured || (f.scored && f.outcome === 'clear' && !f.stress && respelling && syllables(respelling).length > 1)) {
          body += "<p class=\"fine\">I couldn't measure the weight on the beats this time. Listen to the word once more and copy where it sits.</p>";
        }
      }
      if (!f.scored) {
        body += f.outcome === 'clear' ? '<p>Your browser recognised the word. Sound-by-sound scoring is off here, so this checks the word, not how you said it.</p>' : '';
      } else {
        body += stressStrip(f.stress, respelling);
        body += `${meter(f.score)}<p><b>${esc(f.headline)}</b></p>${f.found.length ? `<div class="insights">${insightCards(f.found)}</div>` : ''}`;
        body += rhythmCard(f.rhythm, { sentence: r.rep.target, focus: r.rep.focus, meter });
      }
      body += note(f.note);
      break;
    }
    default:
  }
  const tidy = app.status.cleanup && f.heard ? tidyHtml(app, f.heard) : '';
  return `<section class="card fb">${body}${tidy}</section>`;
}

/** The optional "tidy up" step under what the speaker said. Its answer is kept only for the try it was asked for. */
function tidyHtml(app, heard) {
  const tidy = app.tidy && app.tidy.source === heard ? app.tidy : null;
  if (tidy?.state === 'busy') return '<div class="tidy"><p class="muted">Tidying it up\u2026</p></div>';
  if (tidy?.state === 'done') {
    return `<div class="tidy"><p><b>A cleaner way to say it</b></p><p class="tidy-line">${esc(tidy.text)}</p></div>`;
  }
  if (tidy?.state === 'error') return `<div class="tidy"><p class="muted">${esc(tidy.message)}</p></div>`;
  return '<div class="tidy"><button class="btn ghost-btn small" data-action="tidy">Tidy up what I said</button></div>';
}

/** What the record button says right now. */
export function holdLabel(app) {
  const r = app.runner;
  const talk = TALKS.has(r.drill.type);
  const again = ['heard', 'filler', 'sound', 'vocab', 'delivery', 'nothing', 'tooShort'].includes(r.feedback.type);
  if (app.busy) return 'Checking\u2026';
  if (app.recording && !app.ready) return 'Getting ready\u2026';
  if (app.recording) return talk ? 'Tap to stop' : 'Listening\u2026 let go when done';
  return again ? (talk ? 'Tap to try again' : 'Try again') : talk ? 'Tap to start talking' : 'Hold to talk';
}

export function captureHtml(app) {
  const r = app.runner;
  if (!r.rep) return '';
  const { drill } = r;
  const talk = TALKS.has(drill.type);
  const trying = !r.revealed && (!r.repDone || r.improving);
  const last = r.phase.index + 1 >= r.reps.length;
  const nextLabel = last && r.isLastDrill ? 'Finish' : 'Next';
  const again = ['heard', 'filler', 'sound', 'vocab', 'delivery', 'nothing', 'tooShort'].includes(r.feedback.type);
  const key = shortcutKeycap(app.profile.shortcut, 'inline');
  const supported = app.canRecordFor(drill);

  let action = '';
  if (trying) {
    if (supported)
      action = `<button class="btn primary big hold ${app.recording ? 'on' : ''}" data-hold ${talk ? 'data-toggle' : ''} ${app.busy ? 'disabled' : ''}>${again && !app.recording ? icon.retry : icon.mic}<span id="hold-label">${holdLabel(app)}</span></button><span class="hint">${talk ? 'Tap to start, tap to stop' : 'Hold the button'}, or hold ${key} and say it${again ? ' again' : ''}.</span>`;
    else if (needsChrome()) action = `<p class="note browser-cue-note"><strong>Open Clappin in Chrome or Edge to speak this one.</strong> ${drill.type === 'delivery' ? 'This exercise needs your voice.' : 'You can type your answer below.'}</p>`;
    else action = `<p class="note">${drill.type === 'delivery' ? 'This browser can\u2019t record, and this exercise needs your voice. Try Chrome or Edge.' : 'This browser can\u2019t listen for this one. Type below, or use Chrome or Edge to speak.'}</p>`;
  } else if (r.canImprove) {
    action = `<button class="chip-btn big" data-action="improve">${icon.retry}<span>Try for a higher score</span></button><span class="hint">or hold ${key} and say it again. Your best score counts.</span>`;
  } else if (TALKS.has(drill.type) && r.repDone) {
    action = '<button class="chip-btn big" data-action="runner-retry"><span>Try again</span></button>';
  }

  const unscored = trying && drill.type === 'say' && !app.status.soundCheck ? '<p class="hint">Sound-by-sound scoring is off here, so this only checks that your browser hears the word.</p>' : '';
  const triesLine = unscored + (trying && !talk && r.misses > 0 && r.misses < MISSES_BEFORE_ANSWER ? `<p class="hint">${r.triesLeft} more ${plural(r.triesLeft, 'try')}, then I will show the answer and we move on.</p>` : '');
  const typed = trying && drill.type !== 'delivery' ? `<details class="typed"><summary>Can't use the mic? Type instead</summary><form data-form="typed"><textarea name="text" rows="2" placeholder="Type what you would say" aria-label="Type your answer"></textarea><button class="chip-btn" type="submit">Check my text</button></form></details>` : '';

  return `
    <div class="act-row">${action}</div>${triesLine}${app.holdNote ? `<p class="note">${esc(app.holdNote)}</p>` : ''}${typed}
    <div class="nav-row">
      ${skipButton()}
      <button class="btn primary big" data-action="runner-next" ${r.canAdvance ? '' : 'disabled'}>${nextLabel}</button>
    </div>
    ${r.canAdvance ? '' : '<p class="hint">Next opens when you get this one, or after the answer is shown. You can also skip the drill.</p>'}`;
}

function rep(app) {
  const r = app.runner;
  return `
    ${head(app, `TRY ${r.repNumber} OF ${r.reps.length}`)}
    ${repCard(app)}
    <div id="fb" aria-live="polite">${feedbackHtml(app)}</div>
    <div id="cap">${captureHtml(app)}</div>`;
}

// ---- What to remember --------------------------------------------------------------------------------------------

/** The part worth keeping, for the recap and the summary. */
function remember(app, drill) {
  const r = app.runner;
  if (drill.type === 'fix' || drill.type === 'filler') {
    const l = r.lesson(drill);
    const e = l.examples[0];
    return `<p>${esc(l.rule)}</p><p class="keep">${esc(l.trick)}</p><p class="arrow-ex"><span>${esc(e.wrong)}</span> ${icon.arrow} <span>${esc(e.right)}</span></p>`;
  }
  if (drill.type === 'say') return `${beats(drill.word.respelling, 'sm')}<p>${esc(drill.word.tip)}</p>${hearButtons(drill.word.word)}`;
  if (drill.type === 'vocab') {
    const entry = app.content.vocab.find((v) => v.word === drill.word);
    return `<p>${esc(entry.why)}</p><p class="keep">${esc(entry.tip)}</p><p class="arrow-ex"><span>${esc(entry.word)}</span> ${icon.arrow} <span>${entry.swaps.slice(0, 3).map((s) => esc(s.word)).join(', ')}</span></p>`;
  }
  return '<p class="keep">Steady pace, short pauses, a voice that moves, and statements that step down at the end.</p>';
}

function recap(app) {
  const r = app.runner;
  const { drill } = r;
  const s = r.score[drill.id] || { right: 0, of: 0 };
  const passed = r.passed.has(drill.id);
  let line;
  if (drill.type === 'say') line = r.drillScore[drill.id] != null ? `Clarity ${r.drillScore[drill.id]} of 100. ${passed ? 'Nice.' : `The pass mark is ${PASS_MARK}.`}` : 'Here is what to remember.';
  else if (TALKS.has(drill.type)) line = 'Done. Here is what to take with you.';
  else line = passed ? (s.right === s.of ? `All ${s.of} right. Nice.` : `${s.right} of ${s.of} right. Nice.`) : `${s.right} of ${s.of} right. Read this, then try it again later.`;
  return `
    ${head(app, 'REMEMBER')}
    <p class="pill-line">${esc(line)}</p>
    <section class="card"><small class="eyebrow">Take this with you</small>${remember(app, drill)}</section>
    <div class="btn-row"><button class="btn primary big" data-action="runner-next">${r.isLastDrill ? 'See summary' : 'Next drill'}</button></div>`;
}

// ---- Summary -----------------------------------------------------------------------------------------------------

function summary(app) {
  const r = app.runner;
  const { total, done, missed } = r.summary;
  const name = esc(app.profile.name || '');
  const all = done === total;
  const none = done === 0;
  const eyebrow = all ? 'Done for today' : none ? 'Not there yet' : 'Good start';
  const title = all ? `Nice work${name ? `, ${name}` : ''}.` : none ? `This needs another go${name ? `, ${name}` : ''}.` : `${done} of ${total} passed${name ? `, ${name}` : ''}.`;

  const rows = r.drills
    .map((drill) => {
      const passed = r.passed.has(drill.id);
      const s = r.score[drill.id];
      const detailLine = !s ? 'Skipped' : drill.type === 'say' && r.drillScore[drill.id] != null ? `Clarity ${r.drillScore[drill.id]} of 100 \u00B7 pass mark ${PASS_MARK}` : TALKS.has(drill.type) ? 'Done' : `${s.right} of ${s.of} tries right \u00B7 needs ${PASS_MARK}%`;
      return `
        <div class="sum-row">
          <i class="${passed ? 'ok' : 'retry'}">${passed ? icon.check : ''}</i>
          <div>
            <p class="sum-head"><b>${esc(drill.title)}</b><span class="status ${passed ? 'good' : 'warn'}">${passed ? 'Passed' : 'Needs practice'}</span><small>${esc(detailLine)}</small></p>
            ${remember(app, drill)}
          </div>
          ${passed ? '' : `<button class="chip-btn big" data-action="retry-drill" data-id="${esc(drill.id)}">Try again</button>`}
        </div>`;
    })
    .join('');

  const run = streak(practisedDays()).current;
  return `
    ${bubble(all ? `That's the whole session done.${run > 1 ? ` ${run} days in a row.` : ''} Come back tomorrow for a new one.` : 'The rest need another go. Read what to remember, then try those again.', { pose: all ? 'achiever' : 'coach', width: 96 })}
    <p class="eyebrow">${eyebrow}</p>
    <h1 class="sess-title lg">${title}</h1>
    <section class="card sum">${rows}</section>
    <div class="btn-row">
      ${missed.length ? `<button class="btn primary big" data-action="retry-missed">${missed.length === 1 ? 'Try the one you missed' : `Try the ${missed.length} you missed`}</button>` : ''}
      <button class="btn ${missed.length ? 'ghost-btn' : 'primary'} big" data-action="session-done">Done</button>
    </div>`;
}

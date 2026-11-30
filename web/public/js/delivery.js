// How a stretch of speech sounded: pace, pauses, pitch and energy. Ported from the Mac app's DeliveryAnalyzer.
// It runs in the browser on the recording and nothing leaves the page.

export const RATE = 16000;
export const FRAME = 320; // 20 ms
export const FRAME_SECONDS = 0.02;
const MIN_PAUSE = 0.35;

/** Needs about this much speech to say anything fair. */
export const MIN_SPAN = 8;
export const enough = (stats) => Boolean(stats) && stats.span >= MIN_SPAN;

/** Words a minute over the span, pauses included. Null when there is too little to measure. */
export const paceOf = (stats) => (stats.words >= 12 && stats.span >= 5 ? (stats.words / stats.span) * 60 : null);

/** Turns short runs of `!value` between `value` frames into `value`. Bridges dips and drops blips. */
function fill(mask, limit, value) {
  let i = 0;
  while (i < mask.length) {
    if (mask[i] === value) {
      i++;
      continue;
    }
    let j = i;
    while (j < mask.length && mask[j] !== value) j++;
    if (j - i < limit && i > 0 && j < mask.length) for (let k = i; k < j; k++) mask[k] = value;
    i = j;
  }
}

/** Fundamental frequency per voiced frame in Hz: autocorrelation over a 40 ms window at 8 kHz. */
export function pitchTrack(samples, frames, voiced) {
  const low = RATE / 2;
  const down = new Float32Array(Math.floor(samples.length / 2));
  for (let i = 0; i < down.length; i++) down[i] = (samples[2 * i] + samples[2 * i + 1]) * 0.5;
  const minLag = Math.floor(low / 400);
  const maxLag = Math.floor(low / 70);
  const window = 320;
  const track = new Array(frames).fill(null);
  const scores = new Float32Array(maxLag + 2);

  for (let i = 0; i < frames; i++) {
    if (!voiced[i]) continue;
    const start = Math.floor((i * FRAME + FRAME / 2) / 2) - window / 2;
    if (start < 0 || start + window + maxLag + 1 > down.length) continue;
    let energy = 0;
    for (let j = 0; j < window; j++) energy += down[start + j] * down[start + j];
    if (energy <= 1e-6) continue;
    let best = 0;
    let bestLag = 0;
    for (let lag = minLag; lag <= maxLag + 1; lag++) {
      let sum = 0;
      let lagEnergy = 0;
      for (let j = 0; j < window; j++) {
        const delayed = down[start + j + lag];
        sum += down[start + j] * delayed;
        lagEnergy += delayed * delayed;
      }
      const score = sum / Math.max(Math.sqrt(energy * lagEnergy), 1e-9);
      scores[lag] = score;
      if (lag <= maxLag && score > best) {
        best = score;
        bestLag = lag;
      }
    }
    if (best < 0.5 || bestLag <= minLag || bestLag > maxLag) continue;
    // An octave error picks double the real period. Prefer the shorter one when it is nearly as strong.
    const half = Math.floor(bestLag / 2);
    if (half > minLag && scores[half] >= best * 0.9) bestLag = half;
    const a = scores[bestLag - 1];
    const b = scores[bestLag];
    const c = scores[bestLag + 1];
    const denominator = a - 2 * b + c;
    const shift = denominator === 0 ? 0 : (0.5 * (a - c)) / denominator;
    track[i] = low / (bestLag + Math.max(-1, Math.min(1, shift)));
  }

  // A median over 5 frames removes jumps.
  return track.map((value, i) => {
    if (value == null) return null;
    const near = [];
    for (let k = Math.max(0, i - 2); k <= Math.min(frames - 1, i + 2); k++) if (track[k] != null) near.push(track[k]);
    return near.length >= 3 ? near.sort((x, y) => x - y)[Math.floor(near.length / 2)] : null;
  });
}

/** Analyses a 16 kHz mono recording. Returns null when there is no voice to measure. */
export function analyze(samples) {
  const frameCount = Math.floor(samples.length / FRAME);
  if (frameCount <= 25) return null;

  // Loudness of each 20 ms frame, in dB.
  const level = new Float32Array(frameCount);
  for (let i = 0; i < frameCount; i++) {
    let sum = 0;
    for (let j = i * FRAME; j < (i + 1) * FRAME; j++) sum += samples[j] * samples[j];
    level[i] = 10 * Math.log10(Math.max(sum / FRAME, 1e-12));
  }
  const sorted = Float32Array.from(level).sort();
  const peak = sorted[Math.floor((sorted.length - 1) * 0.95)];
  if (peak <= -50) return null;
  const threshold = Math.max(peak - 26, -60);

  const voiced = Array.from(level, (l) => l > threshold);
  fill(voiced, Math.floor(0.12 / FRAME_SECONDS), true);
  fill(voiced, Math.floor(0.06 / FRAME_SECONDS), false);
  const first = voiced.indexOf(true);
  const last = voiced.lastIndexOf(true);
  if (first < 0 || last <= first) return null;

  // Silences between the first and last voiced frame.
  const pauses = [];
  const phrases = [];
  let runStart = first;
  let i = first;
  while (i <= last) {
    if (voiced[i]) {
      i++;
      continue;
    }
    let j = i;
    while (j <= last && !voiced[j]) j++;
    const length = (j - i) * FRAME_SECONDS;
    if (length >= MIN_PAUSE) {
      pauses.push(length);
      phrases.push([runStart, i - 1]);
      runStart = j;
    }
    i = j;
  }
  phrases.push([runStart, last]);

  const span = (last - first + 1) * FRAME_SECONDS;
  let speakingFrames = 0;
  const spoken = [];
  for (let k = first; k <= last; k++) {
    if (voiced[k]) {
      speakingFrames++;
      spoken.push(level[k]);
    }
  }
  const average = spoken.reduce((a, b) => a + b, 0) / Math.max(spoken.length, 1);

  // Pitch, in semitones from the median.
  const pitch = pitchTrack(samples, frameCount, voiced);
  const voicedPitch = pitch.filter((p) => p != null);
  const semitones = new Array(frameCount).fill(null);
  let range = null;
  if (voicedPitch.length >= 40) {
    const median = [...voicedPitch].sort((a, b) => a - b)[Math.floor(voicedPitch.length / 2)];
    pitch.forEach((p, k) => {
      if (p != null) semitones[k] = 12 * Math.log2(p / median);
    });
    const st = semitones.filter((s) => s != null).sort((a, b) => a - b);
    range = st[Math.floor((st.length - 1) * 0.9)] - st[Math.floor((st.length - 1) * 0.1)];
  }

  // How each phrase ends: a clear rise at the end sounds like a question.
  let checked = 0;
  let rising = 0;
  const tail = Math.floor(0.25 / FRAME_SECONDS);
  const before = Math.floor(0.5 / FRAME_SECONDS);
  for (const [from, to] of phrases) {
    if ((to - from + 1) * FRAME_SECONDS < 0.8) continue;
    const end = [];
    const mid = [];
    for (let k = to - tail + 1; k <= to; k++) if (semitones[k] != null) end.push(semitones[k]);
    for (let k = to - tail - before + 1; k <= to - tail; k++) if (semitones[k] != null) mid.push(semitones[k]);
    if (end.length < 4 || mid.length < 6) continue;
    checked++;
    const mean = (list) => list.reduce((a, b) => a + b, 0) / list.length;
    if (mean(end) - mean(mid) >= 2) rising++;
  }

  // Does the voice fade at the end?
  let fade = null;
  const lastPhrase = phrases[phrases.length - 1];
  if (phrases.length >= 2 && (lastPhrase[1] - lastPhrase[0] + 1) * FRAME_SECONDS >= 0.8) {
    const levels = [];
    for (let k = lastPhrase[0]; k <= lastPhrase[1]; k++) if (voiced[k]) levels.push(level[k]);
    if (levels.length) fade = levels.reduce((a, b) => a + b, 0) / levels.length - average;
  }

  // Drawing data, one point every quarter second.
  const step = Math.floor(0.25 / FRAME_SECONDS);
  const activity = [];
  const contour = [];
  for (let k = first; k <= last; k += step) {
    const end = Math.min(k + step, last + 1);
    let any = false;
    const values = [];
    for (let m = k; m < end; m++) {
      if (voiced[m]) any = true;
      if (semitones[m] != null) values.push(semitones[m]);
    }
    activity.push(any);
    contour.push(values.length ? values.reduce((a, b) => a + b, 0) / values.length : null);
  }

  return {
    duration: samples.length / RATE,
    span,
    speaking: speakingFrames * FRAME_SECONDS,
    pauseCount: pauses.length,
    longPauseCount: pauses.filter((p) => p >= 1).length,
    longestPause: pauses.length ? Math.max(...pauses) : 0,
    pauseShare: pauses.reduce((a, b) => a + b, 0) / span,
    pitchRange: range,
    endingsChecked: checked,
    risingEnds: rising,
    fade,
    level: average,
    words: 0,
    activity,
    contour,
  };
}

/** Turns the numbers into plain advice. Same wording as the Mac app. */
export function review(s) {
  const list = [];
  const pace = paceOf(s);
  if (pace != null) {
    const wpm = Math.round(pace);
    if (pace < 110) list.push({ id: 'pace', label: 'Pace', headline: `${wpm} words a minute`, tone: 'watch', advice: 'A little slow. Slow talking is fine for big points, but keep the small words moving so people stay with you.' });
    else if (pace > 175) list.push({ id: 'pace', label: 'Pace', headline: `${wpm} words a minute`, tone: 'watch', advice: 'Quite fast. Take a breath at the end of each sentence, and slow down on the number or name that matters most.' });
    else list.push({ id: 'pace', label: 'Pace', headline: `${wpm} words a minute`, tone: 'good', advice: 'A comfortable pace. Most listeners follow easily at this speed.' });
  }

  const perMinute = s.span > 0 ? (s.pauseCount / s.span) * 60 : 0;
  const plural = s.pauseCount === 1 ? 'pause' : 'pauses';
  if (s.longPauseCount >= 2 || s.longestPause >= 2) {
    list.push({ id: 'pauses', label: 'Pauses', headline: `Longest pause ${s.longestPause.toFixed(1)} s`, tone: 'watch', advice: 'Thinking silences are fine, but a long gap in the middle of a sentence loses people. If you are searching for a word, say a short bridge like \u201Cthe point is\u201D.' });
  } else if (s.span >= 15 && perMinute < 4) {
    list.push({ id: 'pauses', label: 'Pauses', headline: `${s.pauseCount} ${plural}`, tone: 'watch', advice: 'Few pauses. Stop for a beat at the end of each thought, so listeners can catch up and your key points land.' });
  } else {
    list.push({ id: 'pauses', label: 'Pauses', headline: `${s.pauseCount} ${plural}, longest ${s.longestPause.toFixed(1)} s`, tone: 'good', advice: 'Natural pauses. They give people time to take in what you said.' });
  }

  if (s.pitchRange != null) {
    const headline = `Range ${Math.round(s.pitchRange)} semitones`;
    list.push(
      s.pitchRange < 4
        ? { id: 'pitch', label: 'Pitch', headline, tone: 'watch', advice: 'Flat. Pick the one word in each sentence that matters most and lift your voice on it. It makes you sound sure and interested.' }
        : { id: 'pitch', label: 'Pitch', headline, tone: 'good', advice: 'Your voice moves up and down, which keeps people listening.' },
    );
  }

  if (s.endingsChecked >= 3) {
    const headline = `${s.risingEnds} of ${s.endingsChecked} ended going up`;
    list.push(
      s.risingEnds / s.endingsChecked >= 0.5
        ? { id: 'endings', label: 'Sentence endings', headline, tone: 'watch', advice: 'Statements that end on a rise sound like questions. Let your voice step down on the last word when you are sure.' }
        : { id: 'endings', label: 'Sentence endings', headline, tone: 'good', advice: 'Your statements end firmly, which sounds confident.' },
    );
  }

  if (s.fade != null && s.fade <= -6) {
    list.push({ id: 'fade', label: 'Energy', headline: 'Fades at the end', tone: 'watch', advice: 'Your voice drops on the last phrase. Keep your breath for the end, and finish as strongly as you started.' });
  }
  return list;
}

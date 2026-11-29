// The finish-line moment, the same as the Mac app's: the window dims, a big clap pulses in the middle, and claps
// shoot up from both bottom corners, to the sound of a small crowd clapping. It never blocks a click.
// The maths (where each clap goes, how the middle one beats) is plain functions so it can be tested without a page.

export const DURATION = 3.6; // seconds
export const SPARK_COUNT = 44;
const SOUND_URL = '/sounds/clap.wav';

/** A small seeded random number generator, so the celebration looks the same every time. */
export function seeded(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

/** The claps that fly up from the two corners: which side, which way, how far, and when. */
export function sparks(seed = 11, count = SPARK_COUNT) {
  const next = seeded(seed);
  const between = (low, high) => low + next() * (high - low);
  return Array.from({ length: count }, (_, i) => ({
    fromLeft: i % 2 === 0,
    angle: between(0.1, 0.75), // radians from straight up, leaning toward the middle
    reach: between(0.55, 1), // fraction of the window height it travels
    delay: Math.floor(i / 2) * 0.06 + between(0, 0.08),
    life: between(1.5, 2.1),
    size: between(26, 48),
    spin: between(-50, 50), // degrees turned over its life
  }));
}

/** Where one clap is, `u` of the way through its life (0 to 1), in a window `w` by `h` pixels. */
export function sparkAt(spark, u, w, h) {
  const p = 1 - (1 - u) ** 3; // fast launch, soft stop
  const dir = spark.fromLeft ? 1 : -1;
  const originX = spark.fromLeft ? 44 : w - 44;
  const dist = h * spark.reach;
  const x = originX + dir * Math.sin(spark.angle) * dist * p * 0.9;
  const y = h - 20 - Math.cos(spark.angle) * dist * p + h * 0.1 * u * u;
  const opacity = u < 0.08 ? u / 0.08 : u > 0.6 ? Math.max(0, 1 - (u - 0.6) / 0.4) : 1;
  return { x, y, opacity, rotate: spark.spin * u };
}

/** The middle clap at time `t`: about three beats a second. */
export function beatAt(t) {
  const beat = Math.abs(Math.sin(t * Math.PI * 3)) ** 8;
  return { scale: 1 + 0.16 * beat, rotate: Math.sin(t * Math.PI * 3) * 6 };
}

/** 0 to 1 at the start, held, then 1 to 0 at the end. */
export function envelope(t, duration = DURATION) {
  return Math.max(0, Math.min(1, Math.min(t / 0.25, (duration - t) / 0.7)));
}

const reducedMotion = () => typeof matchMedia === 'function' && matchMedia('(prefers-reduced-motion: reduce)').matches;

/** The envelope as keyframes for the Web Animations API. */
function fade(duration, peak = 1) {
  const steps = [0, 0.25 / duration, (duration - 0.7) / duration, 1];
  return steps.map((offset, i) => ({ offset, opacity: i === 0 || i === 3 ? 0 : peak }));
}

/**
 * Plays the celebration. `message` is the line under the clap. Returns a function that stops it early.
 * With "reduce motion" on, nothing flies or beats: the message just fades in and out.
 */
export function celebrate({ message = 'Your day starts now', sound = true, doc = document } = {}) {
  doc.querySelector('.clap-fx')?.remove();
  const reduced = reducedMotion();
  const duration = reduced ? 2 : DURATION;
  const w = window.innerWidth;
  const h = window.innerHeight;

  const root = doc.createElement('div');
  root.className = 'clap-fx';
  root.setAttribute('role', 'status');
  root.innerHTML = `<div class="clap-dim"></div><div class="clap-center"><span class="clap-hand" aria-hidden="true">\u{1F44F}</span><b></b></div>`;
  root.querySelector('b').textContent = message;
  doc.body.append(root);

  root.querySelector('.clap-dim').animate(fade(duration, 0.52), { duration: duration * 1000, fill: 'both' });
  const center = root.querySelector('.clap-center');
  center.animate(fade(duration), { duration: duration * 1000, fill: 'both' });

  if (!reduced) {
    const hand = root.querySelector('.clap-hand');
    const frames = Array.from({ length: 73 }, (_, i) => {
      const t = (i / 72) * duration;
      const { scale, rotate } = beatAt(t);
      return { offset: i / 72, transform: `scale(${scale}) rotate(${rotate}deg)` };
    });
    hand.animate(frames, { duration: duration * 1000, fill: 'both' });

    for (const spark of sparks()) {
      const el = doc.createElement('span');
      el.className = 'clap-spark';
      el.setAttribute('aria-hidden', 'true');
      el.textContent = '\u{1F44F}';
      el.style.fontSize = `${spark.size}px`;
      root.append(el);
      const keyframes = Array.from({ length: 21 }, (_, i) => {
        const u = i / 20;
        const at = sparkAt(spark, u, w, h);
        return { offset: u, opacity: at.opacity, transform: `translate(${at.x}px, ${at.y}px) translate(-50%, -50%) rotate(${at.rotate}deg)` };
      });
      el.animate(keyframes, { duration: spark.life * 1000, delay: spark.delay * 1000, fill: 'both' });
    }
  }

  let audio = null;
  if (sound && typeof Audio === 'function') {
    try {
      audio = new Audio(SOUND_URL);
      audio.play().catch(() => {}); // a browser may refuse to play without a click first; the picture still shows
    } catch {
      audio = null;
    }
  }

  const stop = () => {
    clearTimeout(timer);
    audio?.pause();
    root.remove();
  };
  const timer = setTimeout(stop, (duration + 0.1) * 1000);
  return stop;
}

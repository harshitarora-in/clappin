// The lessons, words, sounds and vocabulary Clappin teaches from. They are exported from the Mac app's own Swift source
// (scripts/export_shared.py), so the browser and the Mac app teach the same things.

export async function loadContent() {
  const [words, sounds, lessons, vocab] = await Promise.all(
    ['words', 'sounds', 'lessons', 'vocab'].map((name) => fetch(`/shared/${name}.json`).then((response) => response.json())),
  );
  return { words, sounds, lessons, vocab };
}

/** Whether the server has a sound-check key, and the limits on it. Never throws: no server answer means "not set". */
export async function loadStatus() {
  try {
    const status = await fetch('/api/status').then((response) => response.json());
    return { soundCheck: Boolean(status.soundCheck?.configured), cleanup: Boolean(status.cleanup?.configured), coach: Boolean(status.coach?.configured), limits: status.limits || null };
  } catch {
    return { soundCheck: false, cleanup: false, coach: false, limits: null };
  }
}

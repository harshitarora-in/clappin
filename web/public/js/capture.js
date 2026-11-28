// Listening in the browser: the microphone is recorded (for the sound check) while the browser's own speech
// recognition writes down what it heard (the fallback when the sound check key is not set).
//
// Audio is recorded only while the speaker holds the key or button. Nothing is kept: the recording is turned into one
// short 16 kHz WAV, sent for scoring if the sound check is on, and then dropped.

const Recognition = window.SpeechRecognition || window.webkitSpeechRecognition;

export const support = {
  recorder: typeof MediaRecorder !== 'undefined' && Boolean(navigator.mediaDevices?.getUserMedia),
  recognition: Boolean(Recognition),
};

export const MIN_SECONDS = 0.4;
export const MAX_SECONDS = 28; // the sound check accepts up to 30

export class MicError extends Error {
  constructor(code, message) {
    super(message);
    this.code = code;
  }
}

export class Capture {
  constructor({ onLimit = () => {} } = {}) {
    this.onLimit = onLimit;
    this.stream = null;
    this.recorder = null;
    this.recognition = null;
    this.chunks = [];
    this.transcript = '';
    this.startedAt = 0;
    this.limitTimer = 0;
  }

  /** Asks for the microphone once and keeps it, so later tries start at once. */
  async open() {
    if (this.stream?.active) return;
    if (!support.recorder) throw new MicError('unsupported', 'This browser cannot record audio.');
    try {
      this.stream = await navigator.mediaDevices.getUserMedia({ audio: { channelCount: 1, echoCancellation: true, noiseSuppression: true } });
    } catch (error) {
      const denied = error?.name === 'NotAllowedError' || error?.name === 'SecurityError';
      throw new MicError(denied ? 'denied' : 'unavailable', denied ? 'Microphone access is blocked. Allow it in the address bar, then try again.' : 'No microphone was found.');
    }
  }

  /** Lets go of the microphone, so the browser's recording light goes out. */
  close() {
    this.stream?.getTracks().forEach((track) => track.stop());
    this.stream = null;
  }

  get isOpen() { return Boolean(this.stream?.active); }

  start() {
    this.chunks = [];
    this.transcript = '';
    this.recorder = new MediaRecorder(this.stream);
    this.recorder.ondataavailable = (event) => event.data.size && this.chunks.push(event.data);
    this.recorder.start();
    this.startedAt = performance.now();
    this.#listen();
    this.limitTimer = setTimeout(() => this.onLimit(), MAX_SECONDS * 1000);
  }

  #listen() {
    if (!Recognition) return;
    const recognition = new Recognition();
    recognition.lang = 'en-IN'; // understands Indian English well, and still writes ordinary English words
    recognition.continuous = true;
    recognition.interimResults = true;
    recognition.onresult = (event) => {
      let text = '';
      for (let i = 0; i < event.results.length; i++) text += `${event.results[i][0].transcript} `;
      this.transcript = text.trim();
    };
    recognition.onerror = () => {};
    this.ended = new Promise((resolve) => (recognition.onend = resolve));
    this.recognition = recognition;
    try {
      recognition.start();
    } catch {
      this.recognition = null;
    }
  }

  /** Finishes the try. Resolves to { transcript, wav, seconds, tooShort }. */
  async stop() {
    clearTimeout(this.limitTimer);
    const seconds = (performance.now() - this.startedAt) / 1000;
    const recorder = this.recorder;
    const stopped = new Promise((resolve) => (recorder.onstop = resolve));
    recorder.stop();
    this.recognition?.stop();
    // Recognition can take a moment to hand back its last words.
    await Promise.race([this.ended ?? Promise.resolve(), new Promise((resolve) => setTimeout(resolve, 1500))]);
    await stopped;

    if (seconds < MIN_SECONDS) return { transcript: '', wav: null, seconds, tooShort: true };
    let wav = null;
    try {
      wav = await toWav(new Blob(this.chunks, { type: recorder.mimeType }));
    } catch {
      wav = null; // the browser's recording could not be decoded; the transcript still works
    }
    return { transcript: this.transcript, wav, seconds, tooShort: false };
  }

  abort() {
    clearTimeout(this.limitTimer);
    try { this.recognition?.abort(); } catch { /* already stopped */ }
    try { if (this.recorder?.state === 'recording') this.recorder.stop(); } catch { /* already stopped */ }
  }
}

/** Any recording the browser makes -> a 16 kHz mono 16-bit WAV, which is what the sound check wants. */
export async function toWav(blob) {
  const context = new (window.AudioContext || window.webkitAudioContext)();
  let decoded;
  try {
    decoded = await context.decodeAudioData(await blob.arrayBuffer());
  } finally {
    context.close();
  }
  const seconds = Math.min(decoded.duration, MAX_SECONDS);
  const rate = 16000;
  const offline = new OfflineAudioContext(1, Math.max(1, Math.ceil(seconds * rate)), rate);
  const source = offline.createBufferSource();
  source.buffer = decoded;
  source.connect(offline.destination);
  source.start();
  const samples = (await offline.startRendering()).getChannelData(0);
  return encodeWav(samples, rate);
}

export function encodeWav(samples, rate) {
  const buffer = new ArrayBuffer(44 + samples.length * 2);
  const view = new DataView(buffer);
  const write = (offset, text) => [...text].forEach((c, i) => view.setUint8(offset + i, c.charCodeAt(0)));
  write(0, 'RIFF');
  view.setUint32(4, 36 + samples.length * 2, true);
  write(8, 'WAVEfmt ');
  view.setUint32(16, 16, true);
  view.setUint16(20, 1, true); // PCM
  view.setUint16(22, 1, true); // mono
  view.setUint32(24, rate, true);
  view.setUint32(28, rate * 2, true);
  view.setUint16(32, 2, true);
  view.setUint16(34, 16, true);
  write(36, 'data');
  view.setUint32(40, samples.length * 2, true);
  samples.forEach((sample, i) => {
    const clamped = Math.max(-1, Math.min(1, sample));
    view.setInt16(44 + i * 2, clamped < 0 ? clamped * 0x8000 : clamped * 0x7fff, true);
  });
  return new Blob([buffer], { type: 'audio/wav' });
}

/**
 * Hold Right Command (the Windows key on a PC) to speak. It works while this tab is in front, and only then: a web
 * page can't listen for keys in the background, which is what the Mac app is for. Letting go, or leaving the tab, ends the try.
 */
export function holdRightCommand({ onDown, onUp }) {
  let held = false;
  const down = (event) => {
    if (event.code !== 'MetaRight' || event.repeat || held) return;
    held = true;
    event.preventDefault();
    onDown();
  };
  const up = (event) => {
    if (event.code !== 'MetaRight' || !held) return;
    held = false;
    onUp();
  };
  const leave = () => {
    if (!held) return;
    held = false;
    onUp();
  };
  window.addEventListener('keydown', down);
  window.addEventListener('keyup', up);
  window.addEventListener('blur', leave);
  document.addEventListener('visibilitychange', leave);
  return () => {
    window.removeEventListener('keydown', down);
    window.removeEventListener('keyup', up);
    window.removeEventListener('blur', leave);
    document.removeEventListener('visibilitychange', leave);
  };
}

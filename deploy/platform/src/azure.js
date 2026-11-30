// Azure pronunciation assessment for the platform. Ported from web/lib/azure.js, including both response layouts.
// The key comes from the Worker's secrets and never leaves this file.

export const LOCALE = 'en-US';
const REGION_PATTERN = /^[a-z0-9-]{2,30}$/;

export class ApiError extends Error {
  constructor(code, message, status = 502) {
    super(message);
    this.code = code;
    this.status = status;
  }
}

export function azureConfigured(env) {
  const key = (env.AZURE_SPEECH_KEY || '').trim();
  const region = (env.AZURE_SPEECH_REGION || '').trim().toLowerCase();
  return Boolean(key) && REGION_PATTERN.test(region);
}

const number = (object, name) => (typeof object?.[name] === 'number' ? object[name] : 0);

/** Reads Azure's detailed JSON. Throws ApiError('no_speech') when nothing was heard. */
export function parse(root) {
  const status = root?.RecognitionStatus || '';
  if (status === 'NoMatch' || status === 'InitialSilenceTimeout') {
    throw new ApiError('no_speech', 'No speech was heard in the recording.', 200);
  }
  const best = root?.NBest?.[0];
  if (status !== 'Success' || !best) throw new ApiError('bad_response', 'Unexpected response from the sound check.');

  const scores = (item) => item?.PronunciationAssessment || item || {};
  const overall = scores(best);

  const words = (best.Words || []).map((word) => {
    const wordScores = scores(word);
    // Where the word sits in the recording, in seconds (Azure counts in 100 ns ticks). Lets a caller measure stress.
    const timing = {};
    if (typeof word.Offset === 'number' && typeof word.Duration === 'number') {
      timing.start = word.Offset / 1e7;
      timing.duration = word.Duration / 1e7;
    }
    return {
      word: word.Word || '',
      ...timing,
      accuracy: number(wordScores, 'AccuracyScore'),
      error: wordScores.ErrorType || 'None',
      phonemes: (word.Phonemes || []).map((phoneme) => ({
        phoneme: phoneme.Phoneme || '',
        accuracy: number(scores(phoneme), 'AccuracyScore'),
      })),
    };
  });

  let prosody = null;
  if (typeof overall.ProsodyScore === 'number') {
    const unexpectedBreaks = [];
    const missingBreaks = [];
    let monotone = false;
    for (const word of best.Words || []) {
      const notes = (word.Feedback || scores(word).Feedback || {}).Prosody;
      if (!notes) continue;
      const pauses = notes.Break?.ErrorTypes || [];
      if (pauses.includes('UnexpectedBreak')) unexpectedBreaks.push(word.Word || '');
      if (pauses.includes('MissingBreak')) missingBreaks.push(word.Word || '');
      if ((notes.Intonation?.ErrorTypes || []).includes('Monotone')) monotone = true;
    }
    prosody = { score: overall.ProsodyScore, monotone, unexpectedBreaks, missingBreaks };
  }

  return {
    recognized: best.Display || '',
    accuracy: number(overall, 'AccuracyScore'),
    completeness: number(overall, 'CompletenessScore'),
    words,
    prosody,
  };
}

/** Base64 of a UTF-8 string, without Node's Buffer (Workers don't have it by default). */
function base64Utf8(text) {
  let binary = '';
  for (const byte of new TextEncoder().encode(text)) binary += String.fromCharCode(byte);
  return btoa(binary);
}

/** Scores a 16 kHz mono WAV (Uint8Array) against the reference text. */
export async function assess(wav, reference, env, fetchImpl = fetch) {
  if (!azureConfigured(env)) throw new ApiError('not_configured', 'The sound check key is not set.', 503);
  const key = env.AZURE_SPEECH_KEY.trim();
  const region = env.AZURE_SPEECH_REGION.trim().toLowerCase();

  const header = base64Utf8(
    JSON.stringify({
      ReferenceText: reference,
      GradingSystem: 'HundredMark',
      Granularity: 'Phoneme',
      Dimension: 'Comprehensive',
      EnableMiscue: true,
      EnableProsodyAssessment: true,
    }),
  );
  const url =
    `https://${region}.stt.speech.microsoft.com/speech/recognition/conversation/cognitiveservices/v1` +
    `?language=${LOCALE}&format=detailed`;

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 20_000);
  let response;
  try {
    response = await fetchImpl(url, {
      method: 'POST',
      headers: {
        'Ocp-Apim-Subscription-Key': key,
        'Pronunciation-Assessment': header,
        'Content-Type': 'audio/wav; codecs=audio/pcm; samplerate=16000',
        Accept: 'application/json',
      },
      body: wav,
      signal: controller.signal,
    });
  } catch {
    throw new ApiError('unreachable', 'Could not reach the sound check service.');
  } finally {
    clearTimeout(timer);
  }

  if (response.status === 401 || response.status === 403) {
    throw new ApiError('key_rejected', 'The sound check key was rejected. Check the platform secrets.');
  }
  if (response.status === 429) {
    throw new ApiError('quota', 'The sound check quota is used up for now. Try again later.', 429);
  }
  if (response.status !== 200) throw new ApiError('service_error', `The sound check returned an error (${response.status}).`);
  return parse(await response.json());
}

/** Checks the bytes are a 16 kHz mono 16-bit WAV of at most 30 seconds. Returns an error code, or null when fine. */
export function checkWav(bytes) {
  if (bytes.byteLength < 44) return 'not_wav';
  const view = new DataView(bytes.buffer, bytes.byteOffset, bytes.byteLength);
  const ascii = (offset, length) => String.fromCharCode(...bytes.subarray(offset, offset + length));
  if (ascii(0, 4) !== 'RIFF' || ascii(8, 4) !== 'WAVE') return 'not_wav';
  const channels = view.getUint16(22, true);
  const rate = view.getUint32(24, true);
  const bits = view.getUint16(34, true);
  if (channels !== 1 || rate !== 16000 || bits !== 16) return 'wrong_format';
  const seconds = (bytes.byteLength - 44) / (rate * 2);
  if (seconds > 30) return 'too_long';
  if (seconds < 0.2) return 'too_short';
  return null;
}

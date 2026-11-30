'use strict';

/**
 * Pronunciation scoring through Azure Speech (REST, short audio). The browser sends one short WAV and the text the
 * speaker was asked to say. This file adds the key on the server, so the key never reaches the browser, and turns
 * Azure's JSON into the small shape the web app uses.
 *
 * Ported from the macOS app's AzureSpeech.swift, including its two response layouts: the REST response puts scores
 * straight on the text, word and phoneme, while the SDK nests them under "PronunciationAssessment".
 */

const LOCALE = 'en-US'; // Phoneme detail and prosody are only returned for en-US.
const REGION_PATTERN = /^[a-z0-9-]{2,30}$/;

class AzureError extends Error {
  constructor(code, message, status = 502) {
    super(message);
    this.code = code;
    this.status = status;
  }
}

function config(env = process.env) {
  const key = (env.AZURE_SPEECH_KEY || '').trim();
  const region = (env.AZURE_SPEECH_REGION || '').trim().toLowerCase();
  return { key, region, configured: Boolean(key) && REGION_PATTERN.test(region) };
}

const number = (object, name) => (typeof object?.[name] === 'number' ? object[name] : 0);

/** Reads Azure's detailed JSON. Throws AzureError('no_speech') when nothing was heard. */
function parse(root) {
  const status = root?.RecognitionStatus || '';
  if (status === 'NoMatch' || status === 'InitialSilenceTimeout') {
    throw new AzureError('no_speech', 'No speech was heard in the recording.', 200);
  }
  const best = root?.NBest?.[0];
  if (status !== 'Success' || !best) throw new AzureError('bad_response', 'Unexpected response from the sound check.');

  const scores = (item) => item?.PronunciationAssessment || item || {};
  const overall = scores(best);

  const words = (best.Words || []).map((word) => {
    const wordScores = scores(word);
    // Where the word sits in the recording, in seconds (Azure counts in 100 ns ticks). Lets the page measure stress.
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

  // Prosody: an overall score, plus per-word notes on pauses and flat pitch.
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

/** Scores a 16 kHz mono WAV against the reference text. */
async function assess(wav, reference, env = process.env, fetchImpl = fetch) {
  const { key, region, configured } = config(env);
  if (!configured) throw new AzureError('not_configured', 'The sound check key is not set.', 503);

  const header = Buffer.from(
    JSON.stringify({
      ReferenceText: reference,
      GradingSystem: 'HundredMark',
      Granularity: 'Phoneme',
      Dimension: 'Comprehensive',
      EnableMiscue: true,
      EnableProsodyAssessment: true,
    }),
  ).toString('base64');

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
    throw new AzureError('unreachable', 'Could not reach the sound check service.');
  } finally {
    clearTimeout(timer);
  }

  if (response.status === 401 || response.status === 403) {
    throw new AzureError('key_rejected', 'The sound check key was rejected. Check AZURE_SPEECH_KEY and AZURE_SPEECH_REGION.');
  }
  if (response.status === 429) {
    throw new AzureError('quota', 'The sound check quota for this period is used up. Try again later.', 429);
  }
  if (response.status !== 200) throw new AzureError('service_error', `The sound check returned an error (${response.status}).`);
  return parse(await response.json());
}

module.exports = { assess, parse, config, AzureError, LOCALE };

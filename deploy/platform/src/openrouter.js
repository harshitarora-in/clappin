// Text cleanup through OpenRouter: turns what a person said into a cleaner way to say it. Text only, never audio.
// The model is fixed here, so a shared token can't pick an expensive one.

import { ApiError } from './azure.js';

export const CLEANUP_MODEL = 'google/gemini-3.5-flash-lite';
const MAX_OUTPUT_CHARS = 600;

const SYSTEM =
  'You tidy up something a person said out loud. Keep their meaning and as many of their words as you can. ' +
  'Fix grammar, drop filler words such as um, uh, basically and you know, and make it sound natural when spoken. ' +
  'Reply with the cleaned sentence only: no quotes, no notes, no explanation.';

export function openRouterConfigured(env) {
  return Boolean((env.OPENROUTER_API_KEY || '').trim());
}

/** Returns the cleaned text. Throws ApiError when the key is missing, the service fails, or the reply is empty. */
export async function cleanUp(text, env, fetchImpl = fetch) {
  if (!openRouterConfigured(env)) throw new ApiError('not_configured', 'The cleanup key is not set.', 503);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), 20_000);
  let response;
  try {
    response = await fetchImpl('https://openrouter.ai/api/v1/chat/completions', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${env.OPENROUTER_API_KEY.trim()}`,
        'Content-Type': 'application/json',
        'HTTP-Referer': 'https://clappin.app',
        'X-Title': 'Clappin',
      },
      body: JSON.stringify({
        model: CLEANUP_MODEL,
        max_tokens: 200,
        temperature: 0.3,
        messages: [
          { role: 'system', content: SYSTEM },
          { role: 'user', content: text },
        ],
      }),
      signal: controller.signal,
    });
  } catch {
    throw new ApiError('unreachable', 'Could not reach the cleanup service.');
  } finally {
    clearTimeout(timer);
  }

  if (response.status === 401 || response.status === 403) {
    throw new ApiError('key_rejected', 'The cleanup key was rejected. Check the platform secrets.');
  }
  if (response.status === 429) throw new ApiError('quota', 'Cleanup is busy right now. Try again later.', 429);
  if (!response.ok) throw new ApiError('service_error', `The cleanup service returned an error (${response.status}).`);

  const body = await response.json().catch(() => null);
  const reply = body?.choices?.[0]?.message?.content;
  if (typeof reply !== 'string') throw new ApiError('bad_response', 'The cleanup service sent an unexpected reply.');
  const cleaned = reply.trim().replace(/^["'\u201C\u201D]+|["'\u201C\u201D]+$/g, '').trim().slice(0, MAX_OUTPUT_CHARS);
  if (!cleaned) throw new ApiError('bad_response', 'The cleanup service sent an empty reply.');
  return cleaned;
}

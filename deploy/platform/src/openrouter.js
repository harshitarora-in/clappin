// Text calls through OpenRouter: the tidy-up of a sentence, and the coach (grammar slips and written lessons).
// Text only, never audio. The models are fixed here, so a shared token can't pick an expensive one.

import { ApiError } from './azure.js';

export const CLEANUP_MODEL = 'google/gemini-3.5-flash-lite';
export const COACH_MODEL = 'anthropic/claude-haiku-5.5';
const MAX_OUTPUT_CHARS = 600;

const SYSTEM =
  'You tidy up something a person said out loud. Keep their meaning and as many of their words as you can. ' +
  'Fix grammar, drop filler words such as um, uh, basically and you know, and make it sound natural when spoken. ' +
  'Reply with the cleaned sentence only: no quotes, no notes, no explanation.';

export function openRouterConfigured(env) {
  return Boolean((env.OPENROUTER_API_KEY || '').trim());
}

/**
 * One chat call. Returns the model's reply text. Throws ApiError when the key is missing, the service fails, or the
 * reply is not text. `what` names the feature in error messages ("cleanup", "coach").
 */
export async function chat({ model, system, user, maxTokens, temperature, timeoutMs = 20_000, what = 'cleanup' }, env, fetchImpl = fetch) {
  if (!openRouterConfigured(env)) throw new ApiError('not_configured', `The ${what} key is not set.`, 503);

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(), timeoutMs);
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
        model,
        max_tokens: maxTokens,
        temperature,
        messages: [
          { role: 'system', content: system },
          { role: 'user', content: user },
        ],
      }),
      signal: controller.signal,
    });
  } catch {
    throw new ApiError('unreachable', `Could not reach the ${what} service.`);
  } finally {
    clearTimeout(timer);
  }

  if (response.status === 401 || response.status === 403) {
    throw new ApiError('key_rejected', `The ${what} key was rejected. Check the platform secrets.`);
  }
  if (response.status === 429) throw new ApiError('quota', `The ${what} service is busy right now. Try again later.`, 429);
  if (!response.ok) throw new ApiError('service_error', `The ${what} service returned an error (${response.status}).`);

  const body = await response.json().catch(() => null);
  const reply = body?.choices?.[0]?.message?.content;
  if (typeof reply !== 'string') throw new ApiError('bad_response', `The ${what} service sent an unexpected reply.`);
  return reply;
}

/** Returns the cleaned text. Throws ApiError when the key is missing, the service fails, or the reply is empty. */
export async function cleanUp(text, env, fetchImpl = fetch) {
  const reply = await chat({ model: CLEANUP_MODEL, system: SYSTEM, user: text, maxTokens: 200, temperature: 0.3 }, env, fetchImpl);
  const cleaned = reply.trim().replace(/^["'\u201C\u201D]+|["'\u201C\u201D]+$/g, '').trim().slice(0, MAX_OUTPUT_CHARS);
  if (!cleaned) throw new ApiError('bad_response', 'The cleanup service sent an empty reply.');
  return cleaned;
}

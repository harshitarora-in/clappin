// api.clappin.app: the one place that holds the paid keys (Azure, OpenRouter).
//
//   GET  /v1/health     liveness
//   GET  /v1/status     whether each service is set up, and whether the platform is running (no keys, no counts)
//   POST /v1/assess     a 16 kHz mono WAV plus ?reference=<text>; pronunciation scores from Azure
//   POST /v1/cleanup    JSON {"text": "..."}; a cleaner way to say it, from OpenRouter
//   POST /v1/issues     JSON {"said": "...", "cleaned": "..."}; the grammar and wording slips in a sentence
//   POST /v1/lesson     JSON {"title", "kind", "examples": [{"said", "better"}]}; a short written lesson for one slip
//   /admin              the admin page, behind Cloudflare Access (see admin.js)
//
// Callers can send "Authorization: Bearer <token>" with a token you created on /admin. Without one, the public
// rules apply: the daily totals and the kill switch. Keys are never returned, logged or sent to a browser.

import { assess, azureConfigured, checkWav, ApiError } from './azure.js';
import { cleanUp, openRouterConfigured } from './openrouter.js';
import { findIssues, writeLesson } from './coach.js';
import { authorize } from './auth.js';
import { checkQuota, readConfig } from './limits.js';
import { D1Store } from './store.js';
import { adminRoute } from './admin.js';

const MAX_AUDIO_BYTES = 1_300_000; // 30 s of 16 kHz mono 16-bit is about 960 KB
const MAX_REFERENCE_CHARS = 200;
const MAX_CLEANUP_CHARS = 1000;
const MAX_JSON_BYTES = 4_000;
const MAX_COACH_BYTES = 6_000;

const json = (status, value, headers = {}) =>
  new Response(JSON.stringify(value), {
    status,
    headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store', ...headers },
  });

/** Reads the body up to a limit. Returns null when it is too large. */
async function readLimited(request, limit) {
  const declared = Number(request.headers.get('content-length') || 0);
  if (declared > limit) return null;
  const bytes = new Uint8Array(await request.arrayBuffer());
  return bytes.byteLength > limit ? null : bytes;
}

/** A quota refusal, as a response. */
function refuse(check) {
  const messages = {
    daily_total: 'The shared limit for today is used up. Try again tomorrow.',
    token_hourly: 'This token has used its hourly allowance. Try again later.',
  };
  return json(429, { error: check.code, message: messages[check.code], retryAfterSeconds: check.retryAfterSeconds }, {
    'Retry-After': String(check.retryAfterSeconds),
  });
}

async function assessRoute({ request, url, env, store, now, fetchImpl }) {
  if (request.method !== 'POST') return json(405, { error: 'method_not_allowed' }, { Allow: 'POST' });
  const config = await readConfig(store);
  if (!config.enabled) return json(503, { error: 'paused', message: 'The sound check is paused for now.' });
  if (!azureConfigured(env)) return json(503, { error: 'not_configured', message: 'The sound check key is not set.' });

  const reference = (url.searchParams.get('reference') || '').trim();
  if (!reference || reference.length > MAX_REFERENCE_CHARS) return json(400, { error: 'bad_reference' });

  const who = await authorize(request, store);
  if (!who.ok) return json(401, { error: 'bad_token', message: 'That access token is not valid.' });

  const wav = await readLimited(request, MAX_AUDIO_BYTES);
  if (!wav) return json(413, { error: 'too_large' });
  const problem = checkWav(wav);
  if (problem) return json(400, { error: problem });

  const quota = await checkQuota(store, { kind: 'assess', limits: config.limits, token: who.token, now: now() });
  if (!quota.ok) return refuse(quota);

  try {
    return json(200, await assess(wav, reference, env, fetchImpl));
  } catch (error) {
    if (error instanceof ApiError) return json(error.status, { error: error.code, message: error.message });
    throw error;
  }
}

async function cleanupRoute({ request, env, store, now, fetchImpl }) {
  if (request.method !== 'POST') return json(405, { error: 'method_not_allowed' }, { Allow: 'POST' });
  const config = await readConfig(store);
  if (!config.enabled) return json(503, { error: 'paused', message: 'Cleanup is paused for now.' });
  if (!openRouterConfigured(env)) return json(503, { error: 'not_configured', message: 'The cleanup key is not set.' });

  const raw = await readLimited(request, MAX_JSON_BYTES);
  if (!raw) return json(413, { error: 'too_large' });
  let text;
  try {
    text = String(JSON.parse(new TextDecoder().decode(raw)).text ?? '').trim();
  } catch {
    return json(400, { error: 'bad_json' });
  }
  if (!text || text.length > MAX_CLEANUP_CHARS) return json(400, { error: 'bad_text' });

  const who = await authorize(request, store);
  if (!who.ok) return json(401, { error: 'bad_token', message: 'That access token is not valid.' });

  const quota = await checkQuota(store, { kind: 'cleanup', limits: config.limits, token: who.token, now: now() });
  if (!quota.ok) return refuse(quota);

  try {
    return json(200, { text: await cleanUp(text, env, fetchImpl) });
  } catch (error) {
    if (error instanceof ApiError) return json(error.status, { error: error.code, message: error.message });
    throw error;
  }
}

/** Reads a small JSON body. Returns the object, or a response when it is too large or not JSON. */
async function readJson(request, limit) {
  const raw = await readLimited(request, limit);
  if (!raw) return { failed: json(413, { error: 'too_large' }) };
  try {
    const value = JSON.parse(new TextDecoder().decode(raw));
    if (value && typeof value === 'object' && !Array.isArray(value)) return { value };
  } catch {
    // falls through to the same answer as a body that isn't an object
  }
  return { failed: json(400, { error: 'bad_json' }) };
}

const clip = (value, max) => (typeof value === 'string' ? value.trim() : '').slice(0, max);

/** The coach routes share their checks: paused, key set, a valid body, a valid token, and the daily total. */
async function coachRoute({ request, env, store, now, fetchImpl }, run) {
  if (request.method !== 'POST') return json(405, { error: 'method_not_allowed' }, { Allow: 'POST' });
  const config = await readConfig(store);
  if (!config.enabled) return json(503, { error: 'paused', message: 'The coach is paused for now.' });
  if (!openRouterConfigured(env)) return json(503, { error: 'not_configured', message: 'The coach key is not set.' });

  const body = await readJson(request, MAX_COACH_BYTES);
  if (body.failed) return body.failed;
  const input = run.check(body.value);
  if (!input) return json(400, { error: 'bad_input' });

  const who = await authorize(request, store);
  if (!who.ok) return json(401, { error: 'bad_token', message: 'That access token is not valid.' });

  const quota = await checkQuota(store, { kind: 'coach', limits: config.limits, token: who.token, now: now() });
  if (!quota.ok) return refuse(quota);

  try {
    return json(200, await run.go(input, env, fetchImpl));
  } catch (error) {
    if (error instanceof ApiError) return json(error.status, { error: error.code, message: error.message });
    throw error;
  }
}

const issuesRoute = (ctx) =>
  coachRoute(ctx, {
    check(body) {
      const said = clip(body.said, MAX_CLEANUP_CHARS);
      return said ? { said, cleaned: clip(body.cleaned, MAX_CLEANUP_CHARS) } : null;
    },
    async go({ said, cleaned }, env, fetchImpl) {
      return { issues: await findIssues(said, cleaned, env, fetchImpl) };
    },
  });

const lessonRoute = (ctx) =>
  coachRoute(ctx, {
    check(body) {
      const title = clip(body.title, 80);
      const examples = (Array.isArray(body.examples) ? body.examples : [])
        .slice(0, 3)
        .map((e) => ({ said: clip(e?.said, 200), better: clip(e?.better, 200) }))
        .filter((e) => e.said && e.better);
      return title && examples.length ? { title, kind: body.kind === 'wording' ? 'wording' : 'grammar', examples } : null;
    },
    async go(input, env, fetchImpl) {
      return { lesson: await writeLesson(input, env, fetchImpl) };
    },
  });

/**
 * The whole platform as one function of (request, env). `deps` lets the tests pass an in-memory store, a fake
 * fetch and a fixed clock; production leaves them out and uses D1 and the real network.
 */
export async function handle(request, env, deps = {}) {
  const store = deps.store || new D1Store(env.DB);
  const fetchImpl = deps.fetch || fetch;
  const now = deps.now || Date.now;
  const url = new URL(request.url);
  const { pathname } = url;
  const ctx = { request, url, env, store, now, fetchImpl };

  try {
    if (pathname === '/v1/health') return json(200, { ok: true });
    if (pathname === '/v1/status') {
      const config = await readConfig(store);
      return json(200, {
        enabled: config.enabled,
        soundCheck: { configured: azureConfigured(env) },
        cleanup: { configured: openRouterConfigured(env) },
        coach: { configured: openRouterConfigured(env) },
      });
    }
    if (pathname === '/v1/assess') return await assessRoute(ctx);
    if (pathname === '/v1/cleanup') return await cleanupRoute(ctx);
    if (pathname === '/v1/issues') return await issuesRoute(ctx);
    if (pathname === '/v1/lesson') return await lessonRoute(ctx);
    if (pathname === '/admin' || pathname.startsWith('/admin/')) return await adminRoute(ctx);
    return json(404, { error: 'not_found' });
  } catch (error) {
    console.error('platform request failed:', error && error.message);
    return json(500, { error: 'server_error' });
  }
}

export default {
  fetch(request, env) {
    return handle(request, env);
  },
};

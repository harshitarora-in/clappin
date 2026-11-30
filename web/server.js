'use strict';

/**
 * The Clappin web server. No dependencies: Node's own http module serves the app and a few small JSON routes.
 *
 *   GET  /api/health   liveness for Docker
 *   GET  /api/status   whether the sound check and cleanup are set up, and the limits (never a key)
 *   POST /api/assess   a short WAV plus ?reference=<text>, answered with pronunciation scores
 *   POST /api/cleanup  JSON {"text": "..."}, answered with a cleaner way to say it
 *   POST /api/issues   JSON {"said": "..."}, answered with the grammar and wording slips in it
 *   POST /api/lesson   JSON {"title", "kind", "examples"}, answered with a short written lesson for one slip
 *
 * Where the paid calls go:
 *   - AZURE_SPEECH_KEY set here: this server calls Azure itself (self-hosting with your own key).
 *   - Otherwise CLAPPIN_API (for example https://api.clappin.app): this server passes the call to the platform,
 *     which holds the keys. The judge's Docker run works this way with no keys of its own.
 *   - Neither: the app still starts and says "not set" for those features.
 */

const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const azure = require('./lib/azure');
const { Limiter, visitorOf } = require('./lib/limits');
const { platformFromEnv } = require('./lib/platform');

const PORT = Number(process.env.PORT) || 3000;
const MAX_AUDIO_BYTES = Number(process.env.MAX_AUDIO_BYTES) || 1_300_000; // 30 s of 16 kHz mono 16-bit is about 960 KB
const MAX_SECONDS = 30;
const MAX_REFERENCE_CHARS = 200;
const MAX_CLEANUP_BYTES = 4_000;
const MAX_CLEANUP_CHARS = 1000;
const MAX_COACH_BYTES = 6_000;

const PUBLIC_DIR = path.join(__dirname, 'public');
// Shared content sits next to this folder in the repo, and inside the app folder in the Docker image.
const SHARED_DIR = [path.join(__dirname, 'shared'), path.join(__dirname, '..', 'shared')].find((dir) => fs.existsSync(dir));

const TYPES = {
  '.html': 'text/html; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.png': 'image/png',
  '.gif': 'image/gif',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.ttf': 'font/ttf',
  '.svg': 'image/svg+xml',
  '.wav': 'audio/wav',
  '.ico': 'image/x-icon',
};

const SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
  // The page needs the microphone, and nothing else needs to.
  'Permissions-Policy': 'microphone=(self), camera=(), geolocation=()',
  // Only this site's own scripts run, nothing can embed the page, and the page can only talk to its own server.
  // (Inline styles are allowed because the charts and a few screens set them on elements.)
  'Content-Security-Policy':
    "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: blob:; " +
    "media-src 'self' blob: data:; font-src 'self'; connect-src 'self'; object-src 'none'; base-uri 'none'; " +
    "form-action 'none'; frame-ancestors 'none'",
  'X-Frame-Options': 'DENY',
  'Cross-Origin-Opener-Policy': 'same-origin',
};

function send(response, status, body, headers = {}) {
  response.writeHead(status, { ...SECURITY_HEADERS, ...headers });
  response.end(body);
}

function sendJson(response, status, value, headers = {}) {
  send(response, status, JSON.stringify(value), { 'Content-Type': TYPES['.json'], 'Cache-Control': 'no-store', ...headers });
}

/** Serves a file from a folder, refusing anything outside it. */
function serveFile(response, root, relative) {
  const target = path.normalize(path.join(root, relative));
  if (target !== root && !target.startsWith(root + path.sep)) return sendJson(response, 404, { error: 'not_found' });
  fs.readFile(target, (error, data) => {
    if (error) return sendJson(response, 404, { error: 'not_found' });
    const type = TYPES[path.extname(target).toLowerCase()] || 'application/octet-stream';
    // Pages, scripts and content are small and change on every deploy, so they are always fetched fresh.
    // Fonts and images never change under the same name, so they can be kept for a day.
    const fresh = /^(text\/|application\/json)/.test(type);
    const cache = fresh ? 'no-cache' : 'public, max-age=86400';
    send(response, 200, data, { 'Content-Type': type, 'Cache-Control': cache });
  });
}

/** Reads a request body up to a size limit. Resolves to null when it is too large. */
function readBody(request, limit) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    let size = 0;
    request.on('data', (chunk) => {
      size += chunk.length;
      if (size > limit) {
        resolve(null);
        request.destroy();
        return;
      }
      chunks.push(chunk);
    });
    request.on('end', () => resolve(Buffer.concat(chunks)));
    request.on('error', reject);
  });
}

/** Checks the bytes are a 16 kHz mono 16-bit WAV of at most MAX_SECONDS. Returns an error code, or null when fine. */
function checkWav(buffer) {
  if (buffer.length < 44 || buffer.toString('ascii', 0, 4) !== 'RIFF' || buffer.toString('ascii', 8, 12) !== 'WAVE') return 'not_wav';
  const channels = buffer.readUInt16LE(22);
  const rate = buffer.readUInt32LE(24);
  const bits = buffer.readUInt16LE(34);
  if (channels !== 1 || rate !== 16000 || bits !== 16) return 'wrong_format';
  const seconds = (buffer.length - 44) / (rate * 2);
  if (seconds > MAX_SECONDS) return 'too_long';
  if (seconds < 0.2) return 'too_short';
  return null;
}

/** The whole-server limits. Per-visitor limits are checked first, so one person can't use up the server's day. */
function makeLimiters() {
  return {
    assess: new Limiter({
      perVisitorPerHour: Number(process.env.ASSESS_PER_VISITOR_PER_HOUR) || 40,
      totalPerDay: Number(process.env.ASSESS_TOTAL_PER_DAY) || 400,
    }),
    cleanup: new Limiter({
      perVisitorPerHour: Number(process.env.CLEANUP_PER_VISITOR_PER_HOUR) || 20,
      totalPerDay: Number(process.env.CLEANUP_TOTAL_PER_DAY) || 300,
    }),
    coach: new Limiter({
      perVisitorPerHour: Number(process.env.COACH_PER_VISITOR_PER_HOUR) || 40,
      totalPerDay: Number(process.env.COACH_TOTAL_PER_DAY) || 250,
    }),
  };
}

async function handleAssess(request, response, url, ctx) {
  const reference = (url.searchParams.get('reference') || '').trim();
  if (!reference || reference.length > MAX_REFERENCE_CHARS) return sendJson(response, 400, { error: 'bad_reference' });

  // The key lives here or on the platform. Without either, there is nothing to spend, so don't count the request.
  const local = azure.config().configured;
  if (!local) {
    const problem = await ctx.platform.soundCheckProblem();
    if (problem) return sendJson(response, problem.status, { error: problem.error, message: problem.message });
  }

  const allowed = ctx.limiters.assess.take(visitorOf(request));
  if (!allowed.ok) {
    return sendJson(response, 429, { error: allowed.reason, retryAfterSeconds: allowed.retryAfterSeconds }, { 'Retry-After': String(allowed.retryAfterSeconds) });
  }

  const wav = await readBody(request, MAX_AUDIO_BYTES);
  if (!wav) return sendJson(response, 413, { error: 'too_large' });
  const problem = checkWav(wav);
  if (problem) return sendJson(response, 400, { error: problem });

  if (!local) {
    const result = await ctx.platform.assess(wav, reference);
    return sendJson(response, result.status, result.body);
  }
  try {
    sendJson(response, 200, await azure.assess(wav, reference));
  } catch (error) {
    if (error instanceof azure.AzureError) {
      return sendJson(response, error.status, { error: error.code, message: error.message });
    }
    console.error('assess failed:', error.message);
    sendJson(response, 500, { error: 'server_error' });
  }
}

async function handleCleanup(request, response, url, ctx) {
  if (request.method !== 'POST') return sendJson(response, 405, { error: 'method_not_allowed' }, { Allow: 'POST' });

  const raw = await readBody(request, MAX_CLEANUP_BYTES);
  if (!raw) return sendJson(response, 413, { error: 'too_large' });
  let text;
  try {
    text = String(JSON.parse(raw.toString('utf8')).text ?? '').trim();
  } catch {
    return sendJson(response, 400, { error: 'bad_json' });
  }
  if (!text || text.length > MAX_CLEANUP_CHARS) return sendJson(response, 400, { error: 'bad_text' });

  const problem = await ctx.platform.cleanupProblem();
  if (problem) return sendJson(response, problem.status, { error: problem.error, message: problem.message });

  const allowed = ctx.limiters.cleanup.take(visitorOf(request));
  if (!allowed.ok) {
    return sendJson(response, 429, { error: allowed.reason, retryAfterSeconds: allowed.retryAfterSeconds }, { 'Retry-After': String(allowed.retryAfterSeconds) });
  }

  const result = await ctx.platform.cleanup(text);
  return sendJson(response, result.status, result.body);
}

/** The coach: what the page may send is cut down to what the platform takes, so nothing odd is passed on. */
async function handleCoach(request, response, ctx, kind) {
  if (request.method !== 'POST') return sendJson(response, 405, { error: 'method_not_allowed' }, { Allow: 'POST' });

  const raw = await readBody(request, MAX_COACH_BYTES);
  if (!raw) return sendJson(response, 413, { error: 'too_large' });
  let body;
  try {
    body = JSON.parse(raw.toString('utf8'));
  } catch {
    return sendJson(response, 400, { error: 'bad_json' });
  }
  const clip = (value, max) => (typeof value === 'string' ? value.trim() : '').slice(0, max);
  let send;
  if (kind === 'issues') {
    const said = clip(body?.said, MAX_CLEANUP_CHARS);
    if (!said) return sendJson(response, 400, { error: 'bad_text' });
    const cleaned = clip(body?.cleaned, MAX_CLEANUP_CHARS);
    send = () => ctx.platform.issues(said, cleaned);
  } else {
    const title = clip(body?.title, 80);
    const examples = (Array.isArray(body?.examples) ? body.examples : [])
      .slice(0, 3)
      .map((e) => ({ said: clip(e?.said, 200), better: clip(e?.better, 200) }))
      .filter((e) => e.said && e.better);
    if (!title || !examples.length) return sendJson(response, 400, { error: 'bad_input' });
    send = () => ctx.platform.lesson(title, body?.kind === 'wording' ? 'wording' : 'grammar', examples);
  }

  const problem = await ctx.platform.coachProblem();
  if (problem) return sendJson(response, problem.status, { error: problem.error, message: problem.message });

  const allowed = ctx.limiters.coach.take(visitorOf(request));
  if (!allowed.ok) {
    return sendJson(response, 429, { error: allowed.reason, retryAfterSeconds: allowed.retryAfterSeconds }, { 'Retry-After': String(allowed.retryAfterSeconds) });
  }
  const result = await send();
  return sendJson(response, result.status, result.body);
}

async function route(request, response, ctx) {
  const url = new URL(request.url, 'http://localhost');
  const { pathname } = url;

  if (pathname === '/api/health') return sendJson(response, 200, { ok: true });
  if (pathname === '/api/status') {
    const platform = await ctx.platform.status();
    return sendJson(response, 200, {
      soundCheck: { configured: azure.config().configured || platform.soundCheck },
      cleanup: { configured: platform.cleanup },
      coach: { configured: platform.coach },
      limits: { maxSeconds: MAX_SECONDS, perVisitorPerHour: ctx.limiters.assess.perVisitorPerHour },
    });
  }
  if (pathname === '/api/assess') {
    if (request.method !== 'POST') return sendJson(response, 405, { error: 'method_not_allowed' }, { Allow: 'POST' });
    return handleAssess(request, response, url, ctx);
  }
  if (pathname === '/api/cleanup') return handleCleanup(request, response, url, ctx);
  if (pathname === '/api/issues') return handleCoach(request, response, ctx, 'issues');
  if (pathname === '/api/lesson') return handleCoach(request, response, ctx, 'lesson');
  if (pathname.startsWith('/api/')) return sendJson(response, 404, { error: 'not_found' });

  if (request.method !== 'GET' && request.method !== 'HEAD') return sendJson(response, 405, { error: 'method_not_allowed' });
  if (pathname.startsWith('/shared/') && SHARED_DIR) return serveFile(response, SHARED_DIR, pathname.slice('/shared/'.length));
  return serveFile(response, PUBLIC_DIR, pathname === '/' ? 'index.html' : pathname.slice(1));
}

/**
 * The server. `options` lets the tests pass a fake platform; production reads CLAPPIN_API and the limits from the
 * environment when it starts.
 */
function createServer(options = {}) {
  const ctx = {
    platform: options.platform || platformFromEnv(),
    limiters: options.limiters || makeLimiters(),
  };
  return http.createServer((request, response) => {
    route(request, response, ctx).catch((error) => {
      console.error('request failed:', error.message);
      if (!response.headersSent) sendJson(response, 500, { error: 'server_error' });
      else response.end();
    });
  });
}

if (require.main === module) {
  createServer().listen(PORT, '0.0.0.0', () => {
    const platform = platformFromEnv();
    const soundCheck = azure.config().configured
      ? 'on (own Azure key)'
      : platform.configured
        ? `via ${platform.base}`
        : 'off (AZURE_SPEECH_KEY and CLAPPIN_API not set)';
    console.log(`Clappin web is running on http://localhost:${PORT}  sound check: ${soundCheck}`);
  });
}

module.exports = { createServer, checkWav };

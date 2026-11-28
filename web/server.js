'use strict';

/**
 * The Clappin web server. No dependencies: Node's own http module serves the app and two small JSON routes.
 *
 *   GET  /api/health   liveness for Docker
 *   GET  /api/status   whether the sound check is set up, and the limits (never the key)
 *   POST /api/assess   a short WAV plus ?reference=<text>, answered with pronunciation scores
 *
 * The app starts and shows its main screen with no keys at all. Without AZURE_SPEECH_KEY the sound check answers
 * "not set" and the browser falls back to what its own speech recognition heard.
 */

const http = require('node:http');
const fs = require('node:fs');
const path = require('node:path');
const azure = require('./lib/azure');
const { Limiter, visitorOf } = require('./lib/limits');

const PORT = Number(process.env.PORT) || 3000;
const MAX_AUDIO_BYTES = Number(process.env.MAX_AUDIO_BYTES) || 1_300_000; // 30 s of 16 kHz mono 16-bit is about 960 KB
const MAX_SECONDS = 30;
const MAX_REFERENCE_CHARS = 200;

const PUBLIC_DIR = path.join(__dirname, 'public');
// Shared content sits next to this folder in the repo, and inside the app folder in the Docker image.
const SHARED_DIR = [path.join(__dirname, 'shared'), path.join(__dirname, '..', 'shared')].find((dir) => fs.existsSync(dir));

const limiter = new Limiter({
  perVisitorPerHour: Number(process.env.ASSESS_PER_VISITOR_PER_HOUR) || 40,
  totalPerDay: Number(process.env.ASSESS_TOTAL_PER_DAY) || 400,
});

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
  '.ico': 'image/x-icon',
};

const SECURITY_HEADERS = {
  'X-Content-Type-Options': 'nosniff',
  'Referrer-Policy': 'no-referrer',
  // The page needs the microphone, and nothing else needs to.
  'Permissions-Policy': 'microphone=(self), camera=(), geolocation=()',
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

async function handleAssess(request, response, url) {
  const reference = (url.searchParams.get('reference') || '').trim();
  if (!reference || reference.length > MAX_REFERENCE_CHARS) return sendJson(response, 400, { error: 'bad_reference' });

  // Nothing to spend when the key isn't set, so don't count the request.
  if (!azure.config().configured) {
    return sendJson(response, 503, { error: 'not_configured', message: 'The sound check key is not set.' });
  }

  const allowed = limiter.take(visitorOf(request));
  if (!allowed.ok) {
    return sendJson(response, 429, { error: allowed.reason, retryAfterSeconds: allowed.retryAfterSeconds }, { 'Retry-After': String(allowed.retryAfterSeconds) });
  }

  const wav = await readBody(request, MAX_AUDIO_BYTES);
  if (!wav) return sendJson(response, 413, { error: 'too_large' });
  const problem = checkWav(wav);
  if (problem) return sendJson(response, 400, { error: problem });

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

async function route(request, response) {
  const url = new URL(request.url, 'http://localhost');
  const { pathname } = url;

  if (pathname === '/api/health') return sendJson(response, 200, { ok: true });
  if (pathname === '/api/status') {
    return sendJson(response, 200, {
      soundCheck: { configured: azure.config().configured },
      limits: { maxSeconds: MAX_SECONDS, perVisitorPerHour: limiter.perVisitorPerHour },
    });
  }
  if (pathname === '/api/assess') {
    if (request.method !== 'POST') return sendJson(response, 405, { error: 'method_not_allowed' }, { Allow: 'POST' });
    return handleAssess(request, response, url);
  }
  if (pathname.startsWith('/api/')) return sendJson(response, 404, { error: 'not_found' });

  if (request.method !== 'GET' && request.method !== 'HEAD') return sendJson(response, 405, { error: 'method_not_allowed' });
  if (pathname.startsWith('/shared/') && SHARED_DIR) return serveFile(response, SHARED_DIR, pathname.slice('/shared/'.length));
  return serveFile(response, PUBLIC_DIR, pathname === '/' ? 'index.html' : pathname.slice(1));
}

function createServer() {
  return http.createServer((request, response) => {
    route(request, response).catch((error) => {
      console.error('request failed:', error.message);
      if (!response.headersSent) sendJson(response, 500, { error: 'server_error' });
      else response.end();
    });
  });
}

if (require.main === module) {
  createServer().listen(PORT, '0.0.0.0', () => {
    const soundCheck = azure.config().configured ? 'on' : 'off (AZURE_SPEECH_KEY not set)';
    console.log(`Clappin web is running on http://localhost:${PORT}  sound check: ${soundCheck}`);
  });
}

module.exports = { createServer, checkWav };

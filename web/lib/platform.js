'use strict';

/**
 * Talks to api.clappin.app (deploy/platform), which holds the paid keys. Used when this server has no Azure key of
 * its own. The browser never sees the platform's address or any key: this server makes the call and hands back the
 * answer. Set CLAPPIN_API to turn it on, and CLAPPIN_API_TOKEN if the owner wants to send a shared token.
 */

const STATUS_TTL_MS = 60_000; // how long a "the platform is up" answer is trusted
const FAILED_STATUS_TTL_MS = 15_000; // how long "the platform is down" is trusted, so a dead link isn't retried per click
const STATUS_TIMEOUT_MS = 3_000;
const CALL_TIMEOUT_MS = 25_000;

class Platform {
  constructor({ base = '', token = '', fetchImpl = fetch, now = Date.now } = {}) {
    this.base = String(base || '').trim().replace(/\/+$/, '');
    this.token = String(token || '').trim();
    this.fetch = fetchImpl;
    this.now = now;
    this.cached = null;
    this.cachedAt = 0;
    this.cachedTtl = 0;
  }

  get configured() {
    return Boolean(this.base);
  }

  /**
   * Whether the platform is up, running, and has each key. Cached briefly, so a busy page doesn't ask on every click.
   * Never includes keys: only booleans.
   */
  async status() {
    if (!this.configured) return { reachable: false, paused: false, soundCheck: false, cleanup: false, coach: false };
    const t = this.now();
    if (this.cached && t - this.cachedAt < this.cachedTtl) return this.cached;

    let result;
    try {
      const response = await this.call('/v1/status', { method: 'GET' }, STATUS_TIMEOUT_MS);
      const body = await response.json();
      const enabled = body.enabled !== false;
      result = {
        reachable: true,
        paused: !enabled,
        soundCheck: enabled && Boolean(body.soundCheck?.configured),
        cleanup: enabled && Boolean(body.cleanup?.configured),
        coach: enabled && Boolean(body.coach?.configured),
      };
      this.cachedTtl = STATUS_TTL_MS;
    } catch {
      result = { reachable: false, paused: false, soundCheck: false, cleanup: false, coach: false };
      this.cachedTtl = FAILED_STATUS_TTL_MS;
    }
    this.cached = result;
    this.cachedAt = t;
    return result;
  }

  /** Says, before reading a big upload, whether a sound check can go ahead. Returns { ok: true } or the reason. */
  async soundCheckProblem() {
    if (!this.configured) return { status: 503, error: 'not_configured', message: 'The sound check key is not set.' };
    const s = await this.status();
    if (!s.reachable) return { status: 503, error: 'unavailable', message: 'The sound check is not available right now.' };
    if (s.paused) return { status: 503, error: 'paused', message: 'The sound check is paused for now.' };
    if (!s.soundCheck) return { status: 503, error: 'not_configured', message: 'The sound check key is not set.' };
    return null;
  }

  /** The same for cleanup. */
  async cleanupProblem() {
    if (!this.configured) return { status: 503, error: 'not_configured', message: 'The cleanup key is not set.' };
    const s = await this.status();
    if (!s.reachable) return { status: 503, error: 'unavailable', message: 'Cleanup is not available right now.' };
    if (s.paused) return { status: 503, error: 'paused', message: 'Cleanup is paused for now.' };
    if (!s.cleanup) return { status: 503, error: 'not_configured', message: 'The cleanup key is not set.' };
    return null;
  }

  /** The same for the coach (slip finder and lessons). */
  async coachProblem() {
    if (!this.configured) return { status: 503, error: 'not_configured', message: 'The coach key is not set.' };
    const s = await this.status();
    if (!s.reachable) return { status: 503, error: 'unavailable', message: 'The coach is not available right now.' };
    if (s.paused) return { status: 503, error: 'paused', message: 'The coach is paused for now.' };
    if (!s.coach) return { status: 503, error: 'not_configured', message: 'The coach key is not set.' };
    return null;
  }

  /** Sends a short WAV for scoring. Returns { status, body } as the platform answered it. */
  assess(wav, reference) {
    return this.relay(`/v1/assess?reference=${encodeURIComponent(reference)}`, {
      method: 'POST',
      headers: { 'Content-Type': 'audio/wav' },
      body: wav,
    });
  }

  /** Asks for a cleaner way to say a sentence. Returns { status, body }. */
  cleanup(text) {
    return this.relay('/v1/cleanup', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ text }),
    });
  }

  /** Lists the grammar and wording slips in a sentence. Returns { status, body: { issues } }. */
  issues(said, cleaned) {
    return this.relay('/v1/issues', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ said, cleaned }),
    });
  }

  /** Writes a short lesson for one slip. Returns { status, body: { lesson } }. */
  lesson(title, kind, examples) {
    return this.relay('/v1/lesson', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ title, kind, examples }),
    });
  }

  async relay(path, init) {
    try {
      const response = await this.call(path, init, CALL_TIMEOUT_MS);
      const body = await response.json().catch(() => ({}));
      return { status: response.status, body };
    } catch {
      return { status: 502, body: { error: 'unreachable', message: 'Could not reach the service.' } };
    }
  }

  call(path, init, timeoutMs) {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(), timeoutMs);
    const headers = { ...(init.headers || {}) };
    if (this.token) headers.Authorization = `Bearer ${this.token}`;
    return this.fetch(this.base + path, { ...init, headers, signal: controller.signal }).finally(() => clearTimeout(timer));
  }
}

/** The platform this server talks to, from its environment. */
function platformFromEnv(env = process.env) {
  return new Platform({ base: env.CLAPPIN_API, token: env.CLAPPIN_API_TOKEN });
}

module.exports = { Platform, platformFromEnv };

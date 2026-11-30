// Spend guards. Every paid call counts against a daily total for the whole service, and a shared token also has an
// hourly limit, so one person you share with can't use up the day. The numbers are defaults that the admin page can
// change; they live in the settings table, so a change takes effect on the next request.
//
// Per-visitor limits live in the web server, because only it can see the real visitor. The platform sees the server.

export const DEFAULT_LIMITS = {
  assessPerDay: 400, // scored recordings, all visitors together
  cleanupPerDay: 300, // cleanup requests, all visitors together
  coachPerDay: 250, // slip-finder and lesson requests, all visitors together
  tokenPerHour: 300, // requests per hour for one shared token, across both kinds
};

const LIMIT_BOUNDS = { min: 0, max: 100_000 };
const HOUR = 3_600_000;

export const dayKey = (now) => new Date(now).toISOString().slice(0, 10);
export const hourKey = (now) => Math.floor(now / HOUR);

/** Reads the admin's settings, falling back to the defaults. Unknown or bad values are ignored. */
export async function readConfig(store) {
  const enabled = (await store.getSetting('enabled')) !== 'false';
  let stored = {};
  try {
    stored = JSON.parse((await store.getSetting('limits')) || '{}') || {};
  } catch {
    stored = {};
  }
  const limits = { ...DEFAULT_LIMITS };
  for (const name of Object.keys(DEFAULT_LIMITS)) {
    const value = stored[name];
    if (Number.isInteger(value) && value >= LIMIT_BOUNDS.min && value <= LIMIT_BOUNDS.max) limits[name] = value;
  }
  return { enabled, limits };
}

/** Saves a partial change from the admin page. Throws a RangeError for values that make no sense. */
export async function writeConfig(store, patch) {
  if (patch.enabled !== undefined) {
    if (typeof patch.enabled !== 'boolean') throw new RangeError('enabled must be true or false');
    await store.setSetting('enabled', patch.enabled ? 'true' : 'false');
  }
  if (patch.limits !== undefined) {
    const current = await readConfig(store);
    const next = { ...current.limits };
    for (const [name, value] of Object.entries(patch.limits)) {
      if (!(name in DEFAULT_LIMITS)) throw new RangeError(`unknown limit ${name}`);
      if (!Number.isInteger(value) || value < LIMIT_BOUNDS.min || value > LIMIT_BOUNDS.max) {
        throw new RangeError(`${name} must be a whole number from 0 to ${LIMIT_BOUNDS.max}`);
      }
      next[name] = value;
    }
    await store.setSetting('limits', JSON.stringify(next));
  }
  return readConfig(store);
}

/**
 * Counts one request of `kind` ('assess', 'cleanup' or 'coach') and says whether it may go ahead.
 * Returns { ok: true } or { ok: false, code, retryAfterSeconds }.
 */
export async function checkQuota(store, { kind, limits, token = null, now = Date.now() }) {
  if (token) {
    const hourly = await store.bump(`token:${token.id}:${hourKey(now)}`);
    if (hourly > limits.tokenPerHour) {
      return { ok: false, code: 'token_hourly', retryAfterSeconds: secondsToNextHour(now) };
    }
  }
  const daily = await store.bump(`total:${kind}:${dayKey(now)}`);
  const cap = { assess: limits.assessPerDay, cleanup: limits.cleanupPerDay, coach: limits.coachPerDay }[kind];
  if (daily > cap) return { ok: false, code: 'daily_total', retryAfterSeconds: secondsToNextDay(now) };
  return { ok: true };
}

const secondsToNextHour = (now) => Math.ceil((HOUR - (now % HOUR)) / 1000);
const secondsToNextDay = (now) => Math.ceil((86_400_000 - (now % 86_400_000)) / 1000);

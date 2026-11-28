'use strict';

/**
 * Keeps a public sound-check route from running up a bill. Two limits apply to every scored recording:
 * a per-visitor limit in a rolling hour, and a total for the whole server in a rolling day. Both are kept in memory,
 * so they reset when the server restarts. That is enough for a demo: the provider-side spend limit is the real cap.
 */

const HOUR = 60 * 60 * 1000;
const DAY = 24 * HOUR;

class Limiter {
  constructor({ perVisitorPerHour = 40, totalPerDay = 400, now = () => Date.now() } = {}) {
    this.perVisitorPerHour = perVisitorPerHour;
    this.totalPerDay = totalPerDay;
    this.now = now;
    this.visitors = new Map(); // visitor id -> timestamps within the last hour
    this.day = []; // timestamps within the last day
  }

  /** Returns { ok: true } and counts the request, or { ok: false, reason, retryAfterSeconds }. */
  take(visitor) {
    const t = this.now();
    this.day = this.day.filter((stamp) => t - stamp < DAY);
    if (this.day.length >= this.totalPerDay) {
      return { ok: false, reason: 'daily_total', retryAfterSeconds: Math.ceil((this.day[0] + DAY - t) / 1000) };
    }
    const recent = (this.visitors.get(visitor) || []).filter((stamp) => t - stamp < HOUR);
    if (recent.length >= this.perVisitorPerHour) {
      return { ok: false, reason: 'visitor_hourly', retryAfterSeconds: Math.ceil((recent[0] + HOUR - t) / 1000) };
    }
    recent.push(t);
    this.visitors.set(visitor, recent);
    this.day.push(t);
    this.prune(t);
    return { ok: true };
  }

  /** Forget visitors that have been quiet for an hour, so the map can't grow without bound. */
  prune(t) {
    if (this.visitors.size < 500) return;
    for (const [visitor, stamps] of this.visitors) {
      if (!stamps.some((stamp) => t - stamp < HOUR)) this.visitors.delete(visitor);
    }
  }
}

/** The visitor behind a request. Cloudflare and most proxies pass the real address in a header. */
function visitorOf(request) {
  const forwarded = request.headers['cf-connecting-ip'] || (request.headers['x-forwarded-for'] || '').split(',')[0].trim();
  return forwarded || request.socket.remoteAddress || 'unknown';
}

module.exports = { Limiter, visitorOf };

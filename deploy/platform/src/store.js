// Where the platform keeps its counters, settings and access tokens. D1 in production; an in-memory copy for tests.
// Both expose the same small set of methods, so the rules in limits.js and the routes don't care which one they use.

export class D1Store {
  constructor(db) {
    this.db = db;
  }

  /** Adds one to a counter and returns the new value. Atomic, so concurrent requests can't both slip under a limit. */
  async bump(key) {
    const row = await this.db
      .prepare('INSERT INTO counters (k, n) VALUES (?1, 1) ON CONFLICT(k) DO UPDATE SET n = n + 1 RETURNING n')
      .bind(key)
      .first();
    return Number(row.n);
  }

  async counters(prefix, limit = 60) {
    const { results } = await this.db
      .prepare('SELECT k, n FROM counters WHERE substr(k, 1, length(?1)) = ?1 ORDER BY k DESC LIMIT ?2')
      .bind(prefix, limit)
      .all();
    return results;
  }

  async getSetting(key) {
    const row = await this.db.prepare('SELECT v FROM settings WHERE k = ?1').bind(key).first();
    return row ? row.v : null;
  }

  async setSetting(key, value) {
    await this.db
      .prepare('INSERT INTO settings (k, v) VALUES (?1, ?2) ON CONFLICT(k) DO UPDATE SET v = excluded.v')
      .bind(key, value)
      .run();
  }

  async addToken(token) {
    await this.db
      .prepare('INSERT INTO tokens (hash, label, created, revoked) VALUES (?1, ?2, ?3, 0)')
      .bind(token.hash, token.label, token.created)
      .run();
  }

  async listTokens() {
    const { results } = await this.db
      .prepare('SELECT hash, label, created, revoked FROM tokens ORDER BY created DESC LIMIT 200')
      .all();
    return results.map((row) => ({ ...row, revoked: Boolean(row.revoked) }));
  }

  async findToken(hash) {
    const row = await this.db.prepare('SELECT hash, label, revoked FROM tokens WHERE hash = ?1').bind(hash).first();
    return row ? { ...row, revoked: Boolean(row.revoked) } : null;
  }

  async revokeToken(hash) {
    await this.db.prepare('UPDATE tokens SET revoked = 1 WHERE hash = ?1').bind(hash).run();
  }
}

export class MemoryStore {
  constructor() {
    this.counts = new Map();
    this.settings = new Map();
    this.tokens = new Map();
  }

  async bump(key) {
    const n = (this.counts.get(key) || 0) + 1;
    this.counts.set(key, n);
    return n;
  }

  async counters(prefix, limit = 60) {
    return [...this.counts.entries()]
      .filter(([k]) => k.startsWith(prefix))
      .sort(([a], [b]) => (a < b ? 1 : -1))
      .slice(0, limit)
      .map(([k, n]) => ({ k, n }));
  }

  async getSetting(key) {
    return this.settings.has(key) ? this.settings.get(key) : null;
  }

  async setSetting(key, value) {
    this.settings.set(key, value);
  }

  async addToken(token) {
    this.tokens.set(token.hash, { ...token, revoked: false });
  }

  async listTokens() {
    return [...this.tokens.values()].sort((a, b) => b.created - a.created);
  }

  async findToken(hash) {
    return this.tokens.get(hash) || null;
  }

  async revokeToken(hash) {
    const token = this.tokens.get(hash);
    if (token) token.revoked = true;
  }
}

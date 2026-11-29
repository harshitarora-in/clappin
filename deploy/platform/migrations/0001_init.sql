-- Counters for spend guards (daily totals, per-token hourly), keyed like 'total:assess:2026-11-29'.
CREATE TABLE IF NOT EXISTS counters (
  k TEXT PRIMARY KEY,
  n INTEGER NOT NULL DEFAULT 0
);

-- Shared access tokens. Only the SHA-256 hash is stored, never the token itself.
CREATE TABLE IF NOT EXISTS tokens (
  hash TEXT PRIMARY KEY,
  label TEXT NOT NULL,
  created INTEGER NOT NULL,
  revoked INTEGER NOT NULL DEFAULT 0
);

-- The kill switch and the limit overrides from the admin page.
CREATE TABLE IF NOT EXISTS settings (
  k TEXT PRIMARY KEY,
  v TEXT NOT NULL
);

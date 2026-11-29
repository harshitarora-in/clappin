// Two kinds of access:
//
//  1. Shared tokens. You create one per person on the admin page. Only a SHA-256 hash is stored, so the token can
//     be shown once and never again. A revoked token stops working on the next request.
//  2. The admin page. Cloudflare Access puts a signed JWT on each request it lets through. We check the signature
//     against your team's public keys, the audience (this app), the expiry and the email, so a request that merely
//     carries a header can't pass.

export async function sha256Hex(text) {
  const digest = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text));
  return [...new Uint8Array(digest)].map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

/** A new token: 'clp_' and 48 random hex characters. */
export function newToken() {
  const bytes = crypto.getRandomValues(new Uint8Array(24));
  return 'clp_' + [...bytes].map((byte) => byte.toString(16).padStart(2, '0')).join('');
}

export function bearerOf(request) {
  const match = /^Bearer\s+(\S+)$/i.exec(request.headers.get('authorization') || '');
  return match ? match[1] : null;
}

/**
 * Who is calling with a token. Returns { ok: true, token: null } when no token was sent (public use),
 * { ok: true, token: { id, label } } for a good token, or { ok: false } for a bad or revoked one.
 */
export async function authorize(request, store) {
  const presented = bearerOf(request);
  if (!presented) return { ok: true, token: null };
  const hash = await sha256Hex(presented);
  const record = await store.findToken(hash);
  if (!record || record.revoked) return { ok: false };
  return { ok: true, token: { id: hash.slice(0, 16), label: record.label } };
}

const b64urlBytes = (text) => {
  const base64 = text.replace(/-/g, '+').replace(/_/g, '/');
  const padded = base64 + '='.repeat((4 - (base64.length % 4)) % 4);
  return Uint8Array.from(atob(padded), (char) => char.charCodeAt(0));
};
const b64urlJson = (text) => JSON.parse(new TextDecoder().decode(b64urlBytes(text)));

/**
 * Returns the admin's email when the request carries a valid Cloudflare Access token for this app, or null.
 * Needs the secrets ACCESS_TEAM_DOMAIN (e.g. yourteam.cloudflareaccess.com), ACCESS_AUD and ADMIN_EMAIL.
 */
export async function verifyAccess(request, env, { fetchImpl = fetch, now = Date.now } = {}) {
  const jwt = request.headers.get('cf-access-jwt-assertion');
  if (!jwt || !env.ACCESS_TEAM_DOMAIN || !env.ACCESS_AUD || !env.ADMIN_EMAIL) return null;

  const parts = jwt.split('.');
  if (parts.length !== 3) return null;
  let header;
  let payload;
  try {
    header = b64urlJson(parts[0]);
    payload = b64urlJson(parts[1]);
  } catch {
    return null;
  }
  if (header.alg !== 'RS256' || typeof header.kid !== 'string') return null;

  const issuer = `https://${env.ACCESS_TEAM_DOMAIN}`;
  if (payload.iss !== issuer) return null;
  const audiences = Array.isArray(payload.aud) ? payload.aud : [payload.aud];
  if (!audiences.includes(env.ACCESS_AUD)) return null;
  if (typeof payload.exp !== 'number' || payload.exp * 1000 <= now()) return null;

  const jwk = await signingKey(issuer, header.kid, fetchImpl);
  if (!jwk) return null;
  const key = await crypto.subtle.importKey('jwk', jwk, { name: 'RSASSA-PKCS1-v1_5', hash: 'SHA-256' }, false, ['verify']);
  const signed = new TextEncoder().encode(`${parts[0]}.${parts[1]}`);
  const valid = await crypto.subtle.verify('RSASSA-PKCS1-v1_5', key, b64urlBytes(parts[2]), signed);
  if (!valid) return null;

  const email = String(payload.email || '').toLowerCase();
  return email && email === env.ADMIN_EMAIL.trim().toLowerCase() ? email : null;
}

async function signingKey(issuer, kid, fetchImpl) {
  const response = await fetchImpl(`${issuer}/cdn-cgi/access/certs`);
  if (!response.ok) return null;
  const { keys = [] } = await response.json();
  return keys.find((key) => key.kid === kid) || null;
}

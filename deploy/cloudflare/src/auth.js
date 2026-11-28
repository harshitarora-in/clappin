// A simple password gate for the public domain, using the browser's built-in sign-in box.
// Any user name works; only the password is checked.
//
//   SITE_PASSWORD set                 -> everyone must enter it
//   not set, ALLOW_PUBLIC = "true"    -> open to everyone
//   not set, ALLOW_PUBLIC not "true"  -> locked, so a forgotten secret never leaves the site open

const OPEN_PATHS = new Set(['/api/health']);

async function digest(text) {
  return new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(text)));
}

// Compare hashes of equal length so the time taken doesn't reveal how much of a guess was right.
async function sameText(a, b) {
  const [x, y] = await Promise.all([digest(a), digest(b)]);
  let diff = 0;
  for (let i = 0; i < x.length; i++) diff |= x[i] ^ y[i];
  return diff === 0;
}

function passwordFrom(request) {
  const header = request.headers.get('authorization') || '';
  if (!header.startsWith('Basic ')) return null;
  try {
    const decoded = atob(header.slice(6));
    const at = decoded.indexOf(':');
    return at === -1 ? null : decoded.slice(at + 1);
  } catch {
    return null;
  }
}

/** Returns a Response to send back when the visitor isn't allowed in, or null to let them through. */
export async function checkAccess(request, env) {
  const { pathname } = new URL(request.url);
  if (OPEN_PATHS.has(pathname)) return null;

  const expected = env.SITE_PASSWORD || '';
  if (!expected) {
    if (env.ALLOW_PUBLIC === 'true') return null;
    return new Response('This site is locked. Set the SITE_PASSWORD secret to open it.', {
      status: 503,
      headers: { 'content-type': 'text/plain; charset=utf-8', 'cache-control': 'no-store' },
    });
  }

  const given = passwordFrom(request);
  if (given !== null && (await sameText(given, expected))) return null;

  return new Response('Password needed.', {
    status: 401,
    headers: {
      'www-authenticate': 'Basic realm="Clappin", charset="UTF-8"',
      'content-type': 'text/plain; charset=utf-8',
      'cache-control': 'no-store',
    },
  });
}

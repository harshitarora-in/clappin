// The admin page at /admin: pause or resume, change the limits, see today's usage, and create or revoke tokens.
// Every request here must pass verifyAccess (Cloudflare Access, signed). Writes must be JSON, which a plain
// cross-site form can't send, so a page on another site can't change settings through the browser.

import { DEFAULT_LIMITS, readConfig, writeConfig } from './limits.js';
import { newToken, sha256Hex, verifyAccess } from './auth.js';
import { azureConfigured } from './azure.js';
import { openRouterConfigured } from './openrouter.js';

export async function adminRoute({ request, url, env, store, now, fetchImpl }) {
  const email = await verifyAccess(request, env, { fetchImpl, now });
  if (!email) return html(403, denied());

  const path = url.pathname;
  if (path === '/admin' || path === '/admin/') return html(200, PAGE);
  if (path === '/admin/api/state' && request.method === 'GET') return json(200, await state(store, env));

  if (request.method !== 'POST') return json(405, { error: 'method_not_allowed' });
  if (!(request.headers.get('content-type') || '').startsWith('application/json')) {
    return json(415, { error: 'json_only' });
  }
  let body;
  try {
    body = await request.json();
  } catch {
    return json(400, { error: 'bad_json' });
  }

  try {
    if (path === '/admin/api/settings') {
      await writeConfig(store, body);
      return json(200, await state(store, env));
    }
    if (path === '/admin/api/tokens') {
      const label = String(body.label || '').trim().slice(0, 60);
      if (!label) return json(400, { error: 'label_required', message: 'Give the token a name, such as the friend’s name.' });
      const token = newToken();
      await store.addToken({ hash: await sha256Hex(token), label, created: now() });
      // The only time the token is ever shown. Only its hash is stored.
      return json(200, { token, label, state: await state(store, env) });
    }
    if (path === '/admin/api/tokens/revoke') {
      if (typeof body.hash !== 'string' || !/^[0-9a-f]{64}$/.test(body.hash)) return json(400, { error: 'bad_hash' });
      await store.revokeToken(body.hash);
      return json(200, await state(store, env));
    }
  } catch (error) {
    if (error instanceof RangeError) return json(400, { error: 'bad_value', message: error.message });
    throw error;
  }
  return json(404, { error: 'not_found' });
}

async function state(store, env) {
  const config = await readConfig(store);
  const usage = (await store.counters('total:', 60)).map(({ k, n }) => {
    const [, kind, day] = k.split(':');
    return { kind, day, count: Number(n) };
  });
  const tokens = (await store.listTokens()).map((t) => ({
    hash: t.hash,
    label: t.label,
    created: t.created,
    revoked: Boolean(t.revoked),
  }));
  return {
    enabled: config.enabled,
    limits: config.limits,
    defaults: DEFAULT_LIMITS,
    keys: { azure: azureConfigured(env), openrouter: openRouterConfigured(env) },
    usage,
    tokens,
  };
}

const json = (status, value) =>
  new Response(JSON.stringify(value), { status, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });

const html = (status, body) =>
  new Response(body, {
    status,
    headers: {
      'Content-Type': 'text/html; charset=utf-8',
      'Cache-Control': 'no-store',
      'Content-Security-Policy': "default-src 'none'; script-src 'unsafe-inline'; style-src 'unsafe-inline'; connect-src 'self'; base-uri 'none'; form-action 'none'",
      'X-Frame-Options': 'DENY',
    },
  });

const denied = () =>
  '<!doctype html><meta charset="utf-8"><title>Clappin admin</title><p style="font-family:system-ui;padding:2rem">' +
  'Sign in with your Cloudflare Access email to open this page.</p>';

const PAGE = `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Clappin API admin</title>
<style>
  body { font: 15px/1.5 system-ui, sans-serif; margin: 0; background: #FBF4EA; color: #0F3B2E; }
  main { max-width: 860px; margin: 0 auto; padding: 28px 20px 60px; }
  h1 { font-size: 22px; margin: 0 0 4px; } h2 { font-size: 16px; margin: 0 0 12px; }
  section { background: #fff; border-radius: 16px; padding: 20px 22px; margin: 16px 0; box-shadow: 0 2px 10px rgba(15,59,46,.08); }
  .row { display: flex; gap: 12px; align-items: center; flex-wrap: wrap; }
  .muted { color: #5b6b62; font-size: 13px; }
  button { font: inherit; border: 0; border-radius: 999px; padding: 8px 16px; background: #0F3B2E; color: #FBF4EA; cursor: pointer; }
  button.ghost { background: #F4EBDD; color: #0F3B2E; } button.danger { background: #8a2b1b; }
  input { font: inherit; padding: 7px 10px; border: 1px solid #cdbfa8; border-radius: 10px; width: 120px; }
  input.label { width: 240px; }
  label { display: grid; gap: 4px; font-size: 13px; }
  table { width: 100%; border-collapse: collapse; font-size: 14px; }
  td, th { text-align: left; padding: 6px 4px; border-bottom: 1px solid #efe5d4; }
  .pill { font-size: 12px; padding: 2px 10px; border-radius: 999px; background: #E1F1E6; }
  .pill.off { background: #f3d6cf; }
  .secret { font-family: ui-monospace, monospace; background: #FDEBD3; padding: 10px; border-radius: 10px; word-break: break-all; }
  .err { color: #8a2b1b; min-height: 1.2em; }
</style></head>
<body><main>
  <h1>Clappin API</h1>
  <p class="muted">Paid calls to Azure and OpenRouter go through here. Change a limit or pause everything, and it applies on the next request.</p>
  <div class="err" id="err"></div>

  <section>
    <h2>Status</h2>
    <div class="row">
      <span id="enabled" class="pill"></span>
      <button id="toggle"></button>
      <span class="muted" id="keys"></span>
    </div>
  </section>

  <section>
    <h2>Limits</h2>
    <div class="row" id="limits"></div>
    <p class="muted">These are per day for everyone together, except the token limit, which is per token per hour. Also set a spend cap in Azure and OpenRouter: those stop billing even if this page or the platform fails.</p>
    <div class="row"><button id="save-limits">Save limits</button></div>
  </section>

  <section>
    <h2>Usage</h2>
    <table><thead><tr><th>Day (UTC)</th><th>Kind</th><th>Count</th></tr></thead><tbody id="usage"></tbody></table>
  </section>

  <section>
    <h2>Shared tokens</h2>
    <p class="muted">Give a token to one person. Revoking it stops that token on the next request. Tokens are shown once.</p>
    <div class="row">
      <input class="label" id="new-label" placeholder="Who is it for">
      <button id="create">Create token</button>
    </div>
    <div id="new-token"></div>
    <table><thead><tr><th>Name</th><th>Created</th><th>Status</th><th></th></tr></thead><tbody id="tokens"></tbody></table>
  </section>
</main>
<script>
const $ = (id) => document.getElementById(id);
const esc = (text) => String(text ?? '');
let current = null;

function showError(message) { $('err').textContent = message || ''; }

async function api(path, body) {
  const response = await fetch(path, body === undefined
    ? { cache: 'no-store' }
    : { method: 'POST', headers: { 'Content-Type': 'application/json' }, body: JSON.stringify(body) });
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.message || data.error || ('Request failed (' + response.status + ')'));
  return data;
}

function render(state) {
  current = state;
  $('enabled').textContent = state.enabled ? 'Running' : 'Paused';
  $('enabled').className = 'pill' + (state.enabled ? '' : ' off');
  $('toggle').textContent = state.enabled ? 'Pause all paid calls' : 'Resume';
  $('keys').textContent = 'Azure key ' + (state.keys.azure ? 'set' : 'missing') + ' · OpenRouter key ' + (state.keys.openrouter ? 'set' : 'missing');

  const names = { assessPerDay: 'Sound checks per day', cleanupPerDay: 'Cleanups per day', coachPerDay: 'Coach requests per day', tokenPerHour: 'Per token, per hour' };
  $('limits').innerHTML = Object.keys(state.defaults).map((name) =>
    '<label>' + names[name] + '<input type="number" min="0" max="100000" step="1" data-limit="' + name + '" value="' + state.limits[name] + '"></label>'
  ).join('');

  $('usage').innerHTML = state.usage.length
    ? state.usage.map((row) => '<tr><td>' + esc(row.day) + '</td><td>' + esc(row.kind) + '</td><td>' + row.count + '</td></tr>').join('')
    : '<tr><td colspan="3" class="muted">No calls yet.</td></tr>';

  const body = $('tokens');
  body.replaceChildren();
  if (!state.tokens.length) {
    body.insertAdjacentHTML('beforeend', '<tr><td colspan="4" class="muted">No tokens yet.</td></tr>');
    return;
  }
  for (const t of state.tokens) {
    const row = document.createElement('tr');
    const cell = (text) => { const td = document.createElement('td'); td.textContent = text; row.appendChild(td); return td; };
    cell(t.label);
    cell(new Date(t.created).toISOString().slice(0, 10));
    cell(t.revoked ? 'Revoked' : 'Active');
    const action = cell('');
    if (!t.revoked) {
      const button = document.createElement('button');
      button.className = 'ghost';
      button.dataset.revoke = t.hash;
      button.textContent = 'Revoke';
      action.appendChild(button);
    }
    body.appendChild(row);
  }
}

async function run(action) {
  showError('');
  try { render(await action()); } catch (error) { showError(error.message); }
}

$('toggle').onclick = () => run(() => api('/admin/api/settings', { enabled: !current.enabled }));
$('save-limits').onclick = () => {
  const limits = {};
  document.querySelectorAll('[data-limit]').forEach((input) => { limits[input.dataset.limit] = Number(input.value); });
  run(() => api('/admin/api/settings', { limits }));
};
$('create').onclick = async () => {
  showError('');
  try {
    const result = await api('/admin/api/tokens', { label: $('new-label').value });
    $('new-label').value = '';
    $('new-token').innerHTML = '<p class="muted">Copy this now. It is not shown again:</p><div class="secret"></div>';
    $('new-token').querySelector('.secret').textContent = result.token;
    render(result.state);
  } catch (error) { showError(error.message); }
};
$('tokens').onclick = (event) => {
  const hash = event.target.dataset.revoke;
  if (hash && confirm('Revoke this token? The person using it will stop working straight away.')) {
    run(() => api('/admin/api/tokens/revoke', { hash }));
  }
};

run(() => api('/admin/api/state'));
</script></body></html>`;

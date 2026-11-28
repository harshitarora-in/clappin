import test from 'node:test';
import assert from 'node:assert/strict';
import { checkAccess } from '../src/auth.js';

const basic = (user, pass) => 'Basic ' + btoa(`${user}:${pass}`);
const req = (path = '/', authorization) =>
  new Request('https://clappin.app' + path, authorization ? { headers: { authorization } } : {});

test('asks for the password when none is given', async () => {
  const res = await checkAccess(req(), { SITE_PASSWORD: 'open sesame' });
  assert.equal(res.status, 401);
  assert.match(res.headers.get('www-authenticate'), /^Basic realm="Clappin"/);
});

test('lets the right password in, whatever the user name', async () => {
  assert.equal(await checkAccess(req('/', basic('anyone', 'open sesame')), { SITE_PASSWORD: 'open sesame' }), null);
  assert.equal(await checkAccess(req('/', basic('', 'open sesame')), { SITE_PASSWORD: 'open sesame' }), null);
});

test('a password with a colon in it works', async () => {
  assert.equal(await checkAccess(req('/', basic('u', 'a:b:c')), { SITE_PASSWORD: 'a:b:c' }), null);
});

test('refuses a wrong, partial or malformed password', async () => {
  const env = { SITE_PASSWORD: 'open sesame' };
  for (const header of [basic('u', 'wrong'), basic('u', 'open'), basic('u', 'open sesame!'), 'Basic !!!', 'Bearer open sesame', 'Basic ' + btoa('nocolon')]) {
    const res = await checkAccess(req('/', header), env);
    assert.equal(res.status, 401, header);
  }
});

test('the API is behind the password too, except the health check', async () => {
  const env = { SITE_PASSWORD: 'pw' };
  assert.equal((await checkAccess(req('/api/status'), env)).status, 401);
  assert.equal((await checkAccess(req('/api/assess'), env)).status, 401);
  assert.equal(await checkAccess(req('/api/health'), env), null);
});

test('with no password it stays locked unless made public on purpose', async () => {
  assert.equal((await checkAccess(req(), {})).status, 503);
  assert.equal((await checkAccess(req(), { ALLOW_PUBLIC: 'yes' })).status, 503);
  assert.equal(await checkAccess(req(), { ALLOW_PUBLIC: 'true' }), null);
});

import assert from 'node:assert/strict';
import {createHmac} from 'node:crypto';
import {readFile} from 'node:fs/promises';
import {DatabaseSync} from 'node:sqlite';
const source = (await readFile(new URL('../worker.mjs', import.meta.url), 'utf8'))
  .replace("import { DurableObject } from 'cloudflare:workers';", 'class DurableObject { constructor(ctx, env) { this.env = env; } }')
  .replace("'./recovery-api.mjs'", JSON.stringify(new URL('../recovery-api.mjs', import.meta.url).href));
const {default: worker, Workspace} = await import(
  'data:text/javascript;base64,' + Buffer.from(source).toString('base64'));

export const env = {SILENT_PING_OWNER_KEY: 'local-test-legacy-key-123456'};
env.ASSETS = {fetch: async () => new Response('Plush')};
const instances = new Map();
env.WORKSPACE = {getByName(name) {
  if (!instances.has(name)) {
    const db = new DatabaseSync(':memory:');
    const sql = {exec(query, ...params) {
      const statement = db.prepare(query);
      return query.startsWith('SELECT')
        ? {toArray: () => statement.all(...params), one: () => statement.get(...params)}
        : {rowsWritten: statement.run(...params).changes};
    }};
    instances.set(name, new Workspace({storage: {sql, transactionSync: fn => fn()}}, env));
  }
  return instances.get(name);
}};
const origin = 'https://app.test';
const request = (path, options) => worker.fetch(new Request(origin + path, options), env);
const auth = (path, username, password) => request(path, {method: 'POST', headers: {origin},
  body: new URLSearchParams({username, password})});
const cookie = response => response.headers.get('set-cookie').split(';')[0];

try {
  const password = 'testpass9';
  assert.equal((await auth('/owner/register', 'unused', 'short123')).status, 400);
  const a = await auth('/owner/register', 'Alice 🌿', password);
  const b = await auth('/owner/register', 'தமிழ்!', password);
  assert.equal(a.status, 303);
  assert.match(a.headers.get('set-cookie'), /Max-Age=31536000/);
  const reopened = await request('/', {headers: {cookie: cookie(a)}});
  assert.equal(reopened.status, 200);
  assert.equal(reopened.headers.get('set-cookie'), null);
  const oldSignInPage = await request('/owner/sign-in', {headers: {cookie: cookie(a)}});
  assert.equal(oldSignInPage.status, 303);
  assert.equal(oldSignInPage.headers.get('location'), '/');
  const expires = Date.now() + 60_000;
  const oldMac = createHmac('sha256', env.SILENT_PING_OWNER_KEY).update(`owner:${expires}`).digest('base64url');
  const renewed = await request('/', {headers: {cookie: `__Host-silentping=${expires}.${oldMac}`}});
  assert.equal(renewed.status, 200);
  assert.match(renewed.headers.get('set-cookie'), /__Host-silentping=primary\..*; Max-Age=31536000/);
  assert.equal(b.status, 303);
  assert.equal((await auth('/owner/register', '  ＡＬＩＣＥ 🌿 ', password)).status, 409);
  assert.equal((await auth('/owner/login', 'alice 🌿', 'incorrect')).status, 401);
  assert.equal((await auth('/owner/login', 'alice 🌿', password)).status, 303);
  const first = await request('/api/state', {headers: {cookie: cookie(a)}});
  assert.equal(decodeURIComponent(first.headers.get('x-silentping-username')), 'alice 🌿');
  const account = first.headers.get('x-silentping-workspace');
  const changeAvatar = avatar => request('/api/actions', {method: 'POST', headers: {
    cookie: cookie(a), origin, 'content-type': 'application/json', 'x-silentping-account': account,
  }, body: JSON.stringify({action: 'set-profile-avatar', avatar})});
  assert.equal((await changeAvatar('unknown')).status, 400);
  assert.equal((await changeAvatar('flower')).status, 200);
  for (const avatar of ['anika', 'miles', 'yuna', 'ravi', 'iris', 'eli']) {
    assert.equal((await changeAvatar(avatar)).status, 200);
  }
  const profile = await request('/api/state', {headers: {cookie: cookie(a)}});
  assert.equal((await profile.json()).profileAvatar, 'eli');
  const slug = account + '_abcdef';
  const state = await first.json();
  state.items.push({id: 'test-item', qrSlug: slug, name: 'Test item', status: 'lost',
    publicNote: 'Finder page detail', lastSeenPlace: 'Finder page location'});
  const save = {method: 'PUT', headers: {cookie: cookie(a), origin,
    'if-match': profile.headers.get('etag'), 'x-silentping-account': account,
    'content-type': 'application/json'}, body: JSON.stringify(state)};
  assert.equal((await request('/api/state', save)).status, 200);
  assert.equal((await (await request('/api/state', {headers: {cookie: cookie(a)}})).json()).profileAvatar, 'eli');
  const other = await request('/api/state', {headers: {cookie: cookie(b)}});
  const otherAccount = other.headers.get('x-silentping-workspace');
  assert.deepEqual((await other.json()).items, []);
  const finderAvatar = await request('/api/actions', {method: 'POST', headers: {
    cookie: cookie(b), origin, 'content-type': 'application/json', 'x-silentping-account': otherAccount,
  }, body: JSON.stringify({action: 'set-profile-avatar', avatar: 'yuna'})});
  assert.equal(finderAvatar.status, 200);
  const readFeed = async () => (await (await request('/api/lost-items', {headers: {cookie: cookie(b)}})).json()).items;
  const publish = (published, credentials = a, workspace = account) => request('/api/lost-items', {
    method: 'POST', headers: {cookie: cookie(credentials), origin, 'x-silentping-account': workspace},
    body: JSON.stringify({itemId: 'test-item', published}),
  });
  assert.equal((await request('/api/lost-items')).status, 401);
  assert.deepEqual(await readFeed(), []);
  assert.equal((await publish(true, b, otherAccount)).status, 404);
  assert.equal((await publish(true)).status, 200);
  const published = await readFeed();
  assert.equal(published[0].slug, slug);
  assert.deepEqual(Object.keys(published[0]).sort(), ['category', 'name', 'publishedAt', 'slug']);
  assert.equal((await publish(false)).status, 200);
  assert.deepEqual(await readFeed(), []);
  assert.equal((await publish(true)).status, 200);
  assert.equal((await request('/api/state', {...save, headers: {...save.headers, cookie: cookie(b)}})).status, 401);
  const finder = await request('/api/state', {headers: {'x-finder-tag': slug}});
  const finderState = await finder.json();
  assert.equal(finderState.items[0].qrSlug, slug);
  assert.equal(finderState.profileAvatar, undefined);
  assert.equal(finder.headers.get('x-silentping-username'), null);
  const key = 'cpid-abcdefgh23456789';
  const proofPhoto = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aAeQAAAAASUVORK5CYII=';
  const report = await request('/api/actions', {method: 'POST', headers: {
    cookie: cookie(b), origin, 'content-type': 'application/json',
    'x-finder-tag': slug, 'x-finder-key': key,
  }, body: JSON.stringify({action: 'submit', slug, key, finderName: 'spoofed',
    proofPhoto, lat: 45, lng: -71, accuracyM: 10, capturedAt: Date.now()})});
  assert.equal(report.status, 200);
  const opened = await report.json();
  assert.equal(opened.state.pings[0].ownerName, 'alice 🌿');
  assert.equal(opened.state.pings[0].finderName, 'தமிழ்!');
  assert.equal(opened.state.pings[0].ownerAvatar, 'eli');
  assert.equal(opened.state.pings[0].finderAvatar, 'yuna');
  assert.deepEqual(await readFeed(), []);
  const visitor = await request('/api/state', {headers: {'x-finder-tag': slug}});
  assert.deepEqual((await visitor.json()).pings, []);
  const ownerReport = await request('/api/state', {headers: {cookie: cookie(a)}});
  assert.equal((await ownerReport.json()).pings[0].finderName, 'தமிழ்!');
  const verify = await request('/api/actions', {method: 'POST', headers: {
    cookie: cookie(a), origin, 'content-type': 'application/json', 'x-silentping-account': account,
  }, body: JSON.stringify({action: 'verify', role: 'OWNER', pingId: opened.pingId, code: opened.otp})});
  assert.equal(verify.status, 200);
  const closed = (await verify.json()).state.pings[0];
  assert.equal(closed.finderName, null);
  assert.equal(closed.ownerName, null);
  assert.equal(closed.ownerAvatar, null);
  assert.equal(closed.finderAvatar, null);
  const legacy = await auth('/owner/login', 'owner', env.SILENT_PING_OWNER_KEY);
  assert.equal(legacy.status, 303);
  const legacyState = await request('/api/state', {headers: {cookie: cookie(legacy)}});
  assert.equal(legacyState.headers.get('x-silentping-workspace'), 'primary');
  const logout = await request('/owner/logout', {method: 'POST', headers: {
    cookie: cookie(a), origin, accept: 'application/json',
  }});
  assert.equal(logout.status, 204);
  assert.match(logout.headers.get('set-cookie'), /__Host-silentping=; Max-Age=0/);
  const signedOut = await request('/api/state', {headers: {cookie: cookie(logout)}});
  assert.equal(signedOut.status, 401);
} catch (error) {
  console.error(error.name, error.message);
  process.exitCode = 1;
}

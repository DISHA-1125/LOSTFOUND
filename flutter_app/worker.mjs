import { DurableObject } from 'cloudflare:workers';
import { createHmac, timingSafeEqual } from 'node:crypto';
import { createRecoveryApi, removeSavedLandmarks, retainCompletedItemRecord } from './recovery-api.mjs';

const slugPattern = /^[a-zA-Z0-9_-]{3,32}$/;
const keyPattern = /^cpid-[a-z0-9]{16}$/;
const sessionLifetime = 8 * 60 * 60;
const headers = { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' };
const json = (error, status) => Response.json({ error }, { status, headers });

function sign(key, text) {
  return createHmac('sha256', key).update(text).digest('base64url');
}

function same(left, right) {
  return typeof left === 'string' && typeof right === 'string' &&
    Buffer.byteLength(left) === Buffer.byteLength(right) &&
    timingSafeEqual(Buffer.from(left), Buffer.from(right));
}

function ownerSignedIn(request, key) {
  if (!key) return false;
  const cookie = /(?:^|;\s*)__Host-silentping=([^;]+)/.exec(request.headers.get('cookie') ?? '')?.[1];
  const [expires, mac] = cookie?.split('.') ?? [];
  return /^\d+$/.test(expires ?? '') && Number(expires) > Date.now() && same(mac, sign(key, `owner:${expires}`));
}

function signInPage(message = '', status = 200) {
  return new Response(`<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Silent Ping sign in</title><style>html{font:16px system-ui;background:#e7e1eb;color:#251b30}main{max-width:25rem;margin:12vh auto;background:#f8f4ef;border:1px solid #d1c3d4;border-top:4px solid #d9b881;padding:1.5rem;border-radius:1rem}input,button{box-sizing:border-box;display:block;width:100%;padding:.8rem;margin-top:.75rem;font:inherit}button{background:#45294f;color:white;border:0;border-radius:.5rem}</style><main><h1>Silent Ping</h1><form method="post" action="/owner/login"><label>Owner access key<input required type="password" autocomplete="current-password" name="key" maxlength="128"></label><button>Sign in</button></form><p role="status">${message}</p></main></html>`, { status, headers: { ...headers, 'Content-Type': 'text/html; charset=utf-8', 'Content-Security-Policy': "default-src 'none'; style-src 'unsafe-inline'; form-action 'self'; frame-ancestors 'none'" } });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const workspace = env.WORKSPACE.getByName('primary');
    if (url.pathname === '/owner/login' || url.pathname.startsWith('/api/')) {
      const response = await workspace.fetch(request);
      if (response.status >= 400) console.warn('Workspace request rejected', request.method, url.pathname, response.status);
      return response;
    }
    if (url.pathname === '/owner/sign-in') return signInPage();
    if (['/', '/scan'].includes(url.pathname) && !ownerSignedIn(request, env.SILENT_PING_OWNER_KEY)) {
      return Response.redirect(new URL('/owner/sign-in', url), 303);
    }
    return env.ASSETS.fetch(request);
  },
};

export class Workspace extends DurableObject {
  constructor(ctx, env) {
    super(ctx, env);
    this.sql = ctx.storage.sql;
    this.sql.exec('CREATE TABLE IF NOT EXISTS workspace (revision INTEGER NOT NULL, state TEXT NOT NULL)');
    this.sql.exec('INSERT INTO workspace SELECT 0, ? WHERE NOT EXISTS (SELECT 1 FROM workspace)',
      JSON.stringify({ locale: 'en', items: [], pings: [], messages: [], offlineQueue: [], landmarks: [] }));
    this.sql.exec('CREATE TABLE IF NOT EXISTS failed_logins (client TEXT PRIMARY KEY, attempts INTEGER, until INTEGER)');
    ctx.storage.transactionSync(() => {
      const name = 'bottle-completed-handoff-cleanup';
      this.sql.exec('CREATE TABLE IF NOT EXISTS workspace_maintenance (name TEXT PRIMARY KEY)');
      if (this.sql.exec('SELECT name FROM workspace_maintenance WHERE name = ?', name).toArray().length) return;
      const { state } = this.sql.exec('SELECT state FROM workspace').one();
      const cleaned = retainCompletedItemRecord(JSON.parse(state), 'tvs3g2');
      if (!cleaned) return;
      this.sql.exec('UPDATE workspace SET state = ?, revision = revision + 1', JSON.stringify(cleaned));
      this.sql.exec('INSERT INTO workspace_maintenance VALUES (?)', name);
      console.info('Bottle completed handoff cleanup applied');
    });
    ctx.storage.transactionSync(() => {
      const name = 'remove-stored-landmarks';
      if (this.sql.exec('SELECT name FROM workspace_maintenance WHERE name = ?', name).toArray().length) return;
      const { state } = this.sql.exec('SELECT state FROM workspace').one();
      const cleaned = removeSavedLandmarks(JSON.parse(state));
      this.sql.exec('UPDATE workspace SET state = ?, revision = revision + 1', JSON.stringify(cleaned));
      this.sql.exec('INSERT INTO workspace_maintenance VALUES (?)', name);
      console.info('Saved landmark cleanup applied');
    });
    this.api = createRecoveryApi(
      { get: () => this.sql.exec('SELECT revision, state FROM workspace').one() },
      { run: (state, revision) => ({ changes: this.sql.exec(
        'UPDATE workspace SET state = ?, revision = revision + 1 WHERE revision = ?', state, revision).rowsWritten }) },
    );
  }

  async login(request, url) {
    const key = this.env.SILENT_PING_OWNER_KEY;
    if (!key || key.length < 24) return signInPage('Owner access is being configured.', 503);
    if (request.method !== 'POST' || request.headers.get('origin') !== url.origin) return json('Invalid origin', 403);
    if (Number(request.headers.get('content-length')) > 1024) return json('Request too large', 413);
    const client = request.headers.get('CF-Connecting-IP') ?? 'local';
    const now = Date.now();
    this.sql.exec('DELETE FROM failed_logins WHERE until <= ?', now);
    const limit = this.sql.exec('SELECT attempts FROM failed_logins WHERE client = ?', client).toArray()[0];
    if (limit?.attempts >= 6) return signInPage('Too many attempts. Try again later.', 429);
    const body = await request.text();
    if (body.length > 1024) return json('Request too large', 413);
    const supplied = new URLSearchParams(body).get('key');
    if (!same(sign(key, supplied ?? ''), sign(key, key))) {
      this.sql.exec(`INSERT INTO failed_logins VALUES (?, 1, ?)
        ON CONFLICT(client) DO UPDATE SET attempts = attempts + 1`, client, now + 300000);
      return signInPage('Access key is incorrect.', 401);
    }
    this.sql.exec('DELETE FROM failed_logins WHERE client = ?', client);
    const expires = now + sessionLifetime * 1000;
    return new Response(null, { status: 303, headers: { ...headers, Location: '/',
      'Set-Cookie': `__Host-silentping=${expires}.${sign(key, `owner:${expires}`)}; Max-Age=${sessionLifetime}; Path=/; Secure; HttpOnly; SameSite=Strict` } });
  }

  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === '/owner/login') return this.login(request, url);
    if (url.pathname === '/api/health') return Response.json({ status: 'ok' }, { headers });
    const slug = request.headers.get('x-finder-tag');
    const key = request.headers.get('x-finder-key');
    const signedIn = ownerSignedIn(request, this.env.SILENT_PING_OWNER_KEY);
    const access = slugPattern.test(slug ?? '')
      ? { kind: 'finder', slug, key: keyPattern.test(key ?? '') ? key : null, ownerSignedIn: signedIn }
      : (signedIn ? { kind: 'owner', ownerSignedIn: true } : null);
    if (!access) return json('Owner sign-in required.', 401);
    if (url.pathname === '/api/events' && access.kind === 'finder') {
      const state = JSON.parse(this.sql.exec('SELECT state FROM workspace').one().state);
      const item = state.items.find(item => item.qrSlug === access.slug);
      if (!access.key || !item || !state.pings.some(ping =>
        ping.itemId === item.id && ping.clientPingId === access.key)) {
        return json('A finder session is required for live updates.', 403);
      }
    }
    return fetchResponse(this.api, request, url, access);
  }
}

function fetchResponse(api, request, url, access) {
  const req = {
    headers: Object.fromEntries(['origin', 'content-type', 'x-workspace-revision', 'if-match']
      .map(name => [name, request.headers.get(name)])), method: request.method, origin: url.origin,
    iterator: () => request.body?.values() ?? [], resume() {},
  };
  return new Promise(resolve => {
    const encoder = new TextEncoder();
    let code;
    let responseHeaders;
    let stream;
    let close;
    let expiry;
    const finish = () => {
      clearTimeout(expiry);
      close?.();
    };
    const res = {
      writeHead(status, fields) { code = status; responseHeaders = fields; },
      on(event, callback) { if (event === 'close') close = callback; },
      end(body) {
        resolve(new Response(body, { status: code, headers: responseHeaders }));
        finish();
      },
      write(body) {
        if (!stream) {
          const response = new ReadableStream({
            start(controller) { stream = controller; },
            cancel() { finish(); stream = null; },
          });
          expiry = setTimeout(() => { finish(); stream?.close(); }, 90_000);
          resolve(new Response(response, { status: code, headers: responseHeaders }));
        }
        if (stream.desiredSize < -32) { finish(); stream.close(); return; }
        const event = access.kind === 'finder' && body.startsWith('data: ')
          ? 'data: location\n\n' : body;
        stream.enqueue(encoder.encode(event));
      },
    };
    api(req, res, url.pathname, access).catch(error => {
      console.error('Recovery API failed', request.method, url.pathname, error.name, error.message);
      resolve(json('Request failed.', 500));
    });
  });
}


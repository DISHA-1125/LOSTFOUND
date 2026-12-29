import { DurableObject } from 'cloudflare:workers';
import { createHmac, randomBytes, scrypt, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import { createRecoveryApi, removeSavedLandmarks, retainCompletedItemRecord } from './recovery-api.mjs';

const slugPattern = /^[a-zA-Z0-9_-]{3,32}$/;
const accountPrefix = /^(a[0-9a-f]{16})_[a-z2-9]{6}$/;
const normalizeUsername = value => value.normalize('NFKC').trim().toLowerCase();
const validUsername = value => value.length > 0 && value.length <= 64 && !/\p{Cc}/u.test(value);
const keyPattern = /^cpid-[a-z0-9]{16}$/;
const daySeconds = 24 * 60 * 60;
const sessionLifetime = 365 * daySeconds;
const sessionRefreshWindow = 335 * daySeconds * 1000;
const headers = { 'Cache-Control': 'no-store', 'X-Content-Type-Options': 'nosniff' };
const json = (error, status) => Response.json({ error }, { status, headers });
const derivePassword = promisify(scrypt);

function sign(key, text) {
  return createHmac('sha256', key).update(text).digest('base64url');
}

function same(left, right) {
  return typeof left === 'string' && typeof right === 'string' &&
    Buffer.byteLength(left) === Buffer.byteLength(right) &&
    timingSafeEqual(Buffer.from(left), Buffer.from(right));
}

function ownerSession(request, key) {
  if (!key) return null;
  const cookie = /(?:^|;\s*)__Host-silentping=([^;]+)/.exec(request.headers.get('cookie') ?? '')?.[1];
  const parts = cookie?.split('.') ?? [];
  const [account, expires, mac] = parts.length === 2 ? ['primary', ...parts] : parts;
  if (!/^\d+$/.test(expires ?? '') || Number(expires) <= Date.now()) return null;
  if (parts.length === 2 && same(mac, sign(key, `owner:${expires}`))) {
    return { account: 'primary', expires: Number(expires) };
  }
  if ((account === 'primary' || /^a[0-9a-f]{16}$/.test(account ?? '')) &&
      same(mac, sign(key, `account:${account}:${expires}`))) return { account, expires: Number(expires) };
  return null;
}

const ownerAccount = (request, key) => ownerSession(request, key)?.account ?? null;

function ownerCookie(account, key) {
  const expires = Date.now() + sessionLifetime * 1000;
  return `__Host-silentping=${account}.${expires}.${sign(key, `account:${account}:${expires}`)}; Max-Age=${sessionLifetime}; Path=/; Secure; HttpOnly; SameSite=Strict`;
}

async function passwordHash(password, salt) {
  const hash = await derivePassword(password, Buffer.from(salt, 'hex'), 32,
    { N: 16_384, r: 8, p: 5 });
  return hash.toString('hex');
}

function signInPage(message = '', status = 200, mode = 'login') {
  const registering = mode === 'register';
  const accountPage = mode === 'account';
  const nonce = randomBytes(18).toString('base64');
  return new Response(`<!doctype html>
<html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>Sign in · Plush</title>
<style>
  @font-face {
    font-family:"Noto Serif";
    src:url("/assets/assets/fonts/NotoSerif.ttf") format("truetype");
    font-style:normal; font-weight:100 900; font-display:swap;
  }
  :root {
    font:16px system-ui; color-scheme:light;
    --ink:#352336; --muted:#604d60; --card:#fff7eeeb; --field:#fffaf5;
    --line:#a58b9e; --accent:#61365e; --button-ink:#fff7ee; --error:#922838;
    --base:#492b51; --a:#f8bc77; --b:#d8708d; --c:#547e8a;
  }
  body {
    box-sizing:border-box; display:grid; place-items:center;
    min-height:100vh; min-height:100svh; margin:0; padding:1.25rem;
    position:relative; isolation:isolate; color:var(--ink); background:var(--base);
  }
  .wash {
    position:fixed; inset:0; overflow:hidden; z-index:-1; pointer-events:none;
    background:linear-gradient(135deg,#f8eadcbd,#f5e0db94 48%,#f3ced6bc),
      url("/assets/assets/images/rose-ribbons.jpg") center/cover no-repeat, var(--base);
  }
  .wash::before {
    content:""; position:absolute; inset:-30%; opacity:.22;
    background:
      radial-gradient(ellipse at 23% 26%,var(--a),transparent 48%),
      radial-gradient(ellipse at 70% 76%,var(--b),transparent 51%),
      radial-gradient(ellipse at 87% 24%,var(--c),transparent 46%);
  }
  main {
    box-sizing:border-box; width:min(100%,25rem); padding:clamp(1.25rem,5vw,2rem);
    border-radius:1.5rem; border:1px solid var(--line); background:var(--card);
    box-shadow:0 20px 60px #24162948; backdrop-filter:blur(14px);
  }
  h1 {margin:0; font:500 2.75rem/1.05 "Noto Serif",Georgia,serif}
  .sign-in-card {
    position:relative; padding:0; border:0; border-radius:0;
    background:none; box-shadow:none; backdrop-filter:none;
    filter:drop-shadow(0 18px 32px #24162955);
  }
  .card-banner {
    position:relative; isolation:isolate; overflow:hidden;
    display:flex; align-items:center; gap:1rem;
    min-height:6rem; padding:2rem clamp(1.25rem,6vw,2.25rem) 1rem;
    clip-path:polygon(0 1.6rem,1.6rem 0,calc(100% - 1.6rem) 0,100% 1.6rem,100% 100%,0 100%);
    color:#fff1dd; background:linear-gradient(120deg,#33203c,#6c3958 60%,#984e67);
  }
  .tag-eyelet {
    position:absolute; top:.65rem; left:50%; translate:-50% 0;
    width:.62rem; height:.62rem; border-radius:50%;
    box-shadow:0 0 0 3px #ffe0bfad,inset 0 2px 3px #241629;
    background:#36243c;
  }
  .card-banner::before {
    content:""; position:absolute; inset:-50% -12%; z-index:-1;
    background:radial-gradient(ellipse at 18% 57%,#f6ab8377,transparent 52%);
  }
  .brand-seal {
    display:grid; place-items:center; flex:none; width:3.25rem; height:3.25rem;
    border:1px solid #ffedd477; border-radius:50%; background:#3b233754;
    box-shadow:0 0 0 .36rem #ffe6d21f;
  }
  .brand-pin {
    display:grid; place-items:center; width:1.9rem; height:1.9rem;
    border-radius:50% 50% 0 50%; transform:translateY(-.12rem) rotate(45deg);
    color:#693c54; background:linear-gradient(135deg,#fff0d7,#e995a3);
  }
  .brand-pin span {transform:rotate(-45deg); font-size:1.1rem; line-height:1}
  .card-body {
    padding:clamp(1.25rem,5vw,2rem); border-radius:0 0 1.35rem 1.35rem;
    border-top:1px dashed var(--line); background:var(--card);
    backdrop-filter:blur(14px);
  }
  .card-body > p:first-child {margin-top:0}
  .card-body > p:last-child {margin-bottom:0}
  p {margin:.6rem 0 1.15rem; color:var(--muted)}
  main > p:last-child {margin-bottom:0}
  label {display:block; margin-top:1rem; font-weight:600}
  input,button {
    box-sizing:border-box; width:100%; min-height:48px; margin-top:.4rem;
    padding:.65rem .8rem; font:inherit; border:1px solid var(--line); border-radius:.75rem;
  }
  input {color:var(--ink); background:var(--field); font-weight:400}
  button {margin-top:1.25rem; background:var(--accent); color:var(--button-ink); border:0; font-weight:700; cursor:pointer}
  .password-row {display:grid; grid-template-columns:minmax(0,1fr) auto; gap:.45rem}
  .password-toggle {
    width:auto; margin-top:.4rem; color:var(--accent); background:var(--field);
    border:1px solid var(--line); font-size:.875rem;
  }
  .sign-in-card input:focus {border-color:var(--accent); box-shadow:0 0 0 1px var(--accent)}
  .submit-button {display:flex; align-items:center; justify-content:center; gap:.65rem}
  .submit-button:disabled {cursor:progress}
  .loading-pin {
    width:.9rem; height:.9rem; display:inline-grid; place-items:center; flex:none;
    border-radius:50% 50% 0 50%; transform:rotate(45deg);
    background:var(--button-ink); color:var(--accent);
  }
  .loading-pin span {transform:rotate(-45deg); font-size:.63rem; line-height:1}
  [hidden] {display:none!important}
  .sr-only {position:absolute; width:1px; height:1px; overflow:hidden; clip-path:inset(50%); white-space:nowrap}
  a {color:var(--accent); text-underline-offset:.2em}
  small {display:block; margin-top:.4rem; color:var(--muted)}
  :focus-visible {outline:3px solid var(--accent); outline-offset:3px}
  [role=alert] {margin:1rem 0 0; color:var(--error)}
  @media(prefers-color-scheme:dark) {
    :root {
      color-scheme:dark; --ink:#fff1eb; --muted:#e5ccd9; --card:#271f32ed;
      --field:#33273a; --line:#95788f; --accent:#ffc6a5; --button-ink:#34213a;
      --error:#ffc0ca; --base:#2a203e; --a:#ae6c4e; --b:#95456e; --c:#355e73;
    }
    .wash {
      background:linear-gradient(135deg,#221b21b2,#351e2750 48%,#2a1d26ae),
        url("/assets/assets/images/rose-ribbons.jpg") center/cover no-repeat, var(--base);
    }
  }
  @media(prefers-reduced-motion:no-preference) {
    .login .wash::before {animation:drift 14s ease-in-out infinite alternate}
    .login main {animation:arrive 520ms cubic-bezier(.2,.8,.2,1) both}
    .login .card-banner::before {animation:banner-glow 1.1s ease-out both}
    .login .brand-seal {animation:seal-in 540ms 110ms cubic-bezier(.18,.85,.28,1.2) both}
    .login .card-body > * {animation:arrive 450ms 120ms cubic-bezier(.2,.8,.2,1) both}
    .login main:focus-within,
    .login main:focus-within .card-body > * {animation:none}
    .sign-in-card button {transition:transform 160ms ease,box-shadow 160ms ease}
    .sign-in-card button:enabled:hover {transform:translateY(-2px); box-shadow:0 5px 14px #2b17293d}
    .sign-in-card button:enabled:active {transform:translateY(0)}
    .loading-pin {animation:pin-pulse 760ms ease-in-out infinite alternate}
  }
  @keyframes drift {
    from {transform:translate3d(-6%,-4%,0) rotate(-8deg)}
    to {transform:translate3d(8%,5%,0) rotate(12deg) scale(1.12)}
  }
  @keyframes arrive {
    from {opacity:0; transform:translateY(15px) scale(.98)}
    to {opacity:1; transform:none}
  }
  @keyframes banner-glow {
    from {transform:translateX(-20%); opacity:.2}
    to {transform:none; opacity:1}
  }
  @keyframes seal-in {
    from {opacity:0; transform:rotate(-24deg) scale(.72)}
    to {opacity:1; transform:none}
  }
  @keyframes pin-pulse {
    from {transform:rotate(45deg) scale(.82)}
    to {transform:translateY(-2px) rotate(45deg) scale(1.1)}
  }
</style>
<body class="${mode === 'login' && !message ? 'login' : ''}">
<div class="wash" aria-hidden="true"></div>
<main class="${accountPage ? '' : 'sign-in-card'}">
${accountPage ? '<h1>Plush</h1>' : `<header class="card-banner">
  <div class="tag-eyelet" aria-hidden="true"></div>
  <div class="brand-seal" aria-hidden="true"><div class="brand-pin"><span>♥</span></div></div>
  <h1>Plush</h1>
</header><div class="card-body">`}
${accountPage ? `<p>Manage your sign-in on this device.</p>
<form method="post" action="/owner/logout"><button>Sign out</button></form><p><a href="/">Back to app</a></p>` : `
<p>${registering ? 'Create your private workspace.' : 'Sign in to manage your items and stickers.'}</p>
<form id="credentials" method="post" action="/owner/${mode}">
  <label>Username<input required type="text" autocomplete="username" autocapitalize="none" spellcheck="false" name="username" maxlength="64"></label>
  <label for="password">Password</label>
  <div class="password-row">
    <input id="password" required type="password" autocomplete="${registering ? 'new-password' : 'current-password'}" name="password" maxlength="128" ${registering ? 'minlength="9" aria-describedby="password-length"' : ''}>
    <button class="password-toggle" id="password-toggle" type="button" aria-controls="password" aria-label="Show password" hidden>Show</button>
  </div>
  ${registering ? '<small id="password-length">Use at least 9 characters.</small>' : ''}
  <button class="submit-button" id="submit-button" type="submit">
    <span id="loading-pin" class="loading-pin" aria-hidden="true" hidden><span>♥</span></span>
    <span id="submit-label">${registering ? 'Create account' : 'Sign in'}</span>
  </button>
  <span id="submit-status" class="sr-only" role="status"></span>
</form><p><a href="/owner/${registering ? 'sign-in' : 'register'}">${registering ? 'Already have an account? Sign in' : 'Create an account'}</a></p>`}
${message ? `<p role="alert">${message}</p>` : ''}${accountPage ? '' : '</div>'}</main>
${accountPage ? '' : `<script nonce="${nonce}">
  const form = document.getElementById('credentials');
  const password = document.getElementById('password');
  const toggle = document.getElementById('password-toggle');
  const button = document.getElementById('submit-button');
  const label = document.getElementById('submit-label');
  const pin = document.getElementById('loading-pin');
  const status = document.getElementById('submit-status');
  const idleLabel = label.textContent;
  const transitionKey = 'plush-sign-in-transition';
  function clearTransition() {
    try { sessionStorage.removeItem(transitionKey); } catch {}
  }
  clearTransition();
  toggle.hidden = false;
  toggle.addEventListener('click', () => {
    const showing = password.type === 'password';
    password.type = showing ? 'text' : 'password';
    toggle.textContent = showing ? 'Hide' : 'Show';
    toggle.setAttribute('aria-label', showing ? 'Hide password' : 'Show password');
  });
  form.addEventListener('submit', event => {
    if (button.disabled) {
      event.preventDefault();
      return;
    }
    button.disabled = true;
    pin.hidden = false;
    label.textContent = '${registering ? 'Creating account…' : 'Signing in…'}';
    status.textContent = label.textContent;
    try { sessionStorage.setItem(transitionKey, String(Date.now())); } catch {}
  });
  window.addEventListener('pageshow', () => {
    clearTransition();
    button.disabled = false;
    pin.hidden = true;
    label.textContent = idleLabel;
    status.textContent = '';
    password.type = 'password';
    toggle.textContent = 'Show';
    toggle.setAttribute('aria-label', 'Show password');
  });
</script>`}</body></html>`, { status, headers: { ...headers, 'Content-Type': 'text/html; charset=utf-8', 'Content-Security-Policy': `default-src 'none'; style-src 'unsafe-inline'; script-src 'nonce-${nonce}'; img-src 'self'; font-src 'self'; form-action 'self'; frame-ancestors 'none'` } });
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const session = ownerSession(request, env.SILENT_PING_OWNER_KEY);
    const account = session?.account;
    if (url.pathname === '/owner/logout') {
      if (request.method !== 'POST' || request.headers.get('origin') !== url.origin) return json('Invalid origin', 403);
      const inApp = request.headers.get('accept') === 'application/json';
      return new Response(null, { status: inApp ? 204 : 303, headers: { ...headers,
        ...(!inApp && { Location: '/owner/sign-in' }),
        'Set-Cookie': '__Host-silentping=; Max-Age=0; Path=/; Secure; HttpOnly; SameSite=Strict' } });
    }
    if (url.pathname === '/owner/account') return account ? signInPage('', 200, 'account') : Response.redirect(new URL('/owner/sign-in', url), 303);
    if (url.pathname === '/owner/register' && request.method === 'GET') return signInPage('', 200, 'register');
    if (['/owner/login', '/owner/register'].includes(url.pathname)) {
      return env.WORKSPACE.getByName('primary').fetch(request);
    }
    if (url.pathname.startsWith('/api/')) {
      if (url.pathname === '/api/health') return Response.json({ status: 'ok' }, { headers });
      const tag = request.headers.get('x-finder-tag');
      if (tag !== null && !slugPattern.test(tag)) return json('Invalid item tag', 400);
      const workspace = tag ? accountPrefix.exec(tag)?.[1] ?? 'primary' : account;
      if (!workspace) return json('Owner sign-in required.', 401);
      const expected = request.headers.get('x-silentping-account');
      if (url.pathname === '/api/lost-items') {
        if (tag || !account || (expected && expected !== account)) return json('Sign in to view Lost Items.', 401);
        const directory = env.WORKSPACE.getByName('primary');
        if (request.method === 'GET') {
          const entries = await directory.feedIndex();
          const grouped = Map.groupBy(entries, entry => entry.workspace);
          const batches = await Promise.all(Array.from(grouped, async ([id, entries]) =>
            env.WORKSPACE.getByName(id).publishedItems(entries.map(entry => entry.item_id))));
          return Response.json({items: batches.flat().sort((a, b) => b.publishedAt - a.publishedAt).slice(0, 30)}, {headers});
        }
        if (request.method !== 'POST' || request.headers.get('origin') !== url.origin || expected !== account) {
          return json('Invalid publication request', 403);
        }
        if (Number(request.headers.get('content-length')) > 1024) return json('Request too large', 413);
        const body = await request.text();
        if (body.length > 1024) return json('Request too large', 413);
        let input;
        try { input = JSON.parse(body); } catch { return json('Invalid publication request', 400); }
        if (!/^[a-zA-Z0-9_-]{1,80}$/.test(input?.itemId ?? '') || typeof input?.published !== 'boolean') {
          return json('Invalid publication request', 400);
        }
        const routed = new Request(new URL('/api/actions', url), {method: 'POST', headers: {
          cookie: request.headers.get('cookie') ?? '', origin: url.origin, 'content-type': 'application/json',
          'x-silentping-workspace': account,
          'x-silentping-publish': '1',
          'x-silentping-owner-name': encodeURIComponent(await directory.usernameFor(account) ?? ''),
        }, body: JSON.stringify({...input, action: 'publish-lost-item'})});
        const response = await env.WORKSPACE.getByName(account).fetch(routed);
        if (response.ok && input.published) await directory.indexPublication(account, input.itemId);
        return response;
      }
      if (!tag && ((expected !== null && expected !== workspace) ||
          (expected === null && workspace !== 'primary' &&
            (request.method !== 'GET' || url.pathname !== '/api/state')))) {
        return json('The signed-in account changed. Reopen the app.', 401);
      }
      const routed = new Request(request);
      routed.headers.set('x-silentping-workspace', workspace);
      routed.headers.delete('x-silentping-owner-name');
      routed.headers.delete('x-silentping-finder-name');
      routed.headers.delete('x-silentping-finder-avatar');
      routed.headers.delete('x-silentping-publish');
      if (['/api/state', '/api/actions'].includes(url.pathname)) {
        const directory = env.WORKSPACE.getByName('primary');
        const ownerName = await directory.usernameFor(workspace);
        if (ownerName) routed.headers.set('x-silentping-owner-name', encodeURIComponent(ownerName));
        if (tag && account && account !== workspace && url.pathname === '/api/actions') {
          const finderName = await directory.usernameFor(account);
          if (finderName) routed.headers.set('x-silentping-finder-name', encodeURIComponent(finderName));
          if (finderName) {
            const avatar = await env.WORKSPACE.getByName(account).profileAvatarForChat();
            if (avatar) routed.headers.set('x-silentping-finder-avatar', avatar);
          }
        }
      }
      const response = await env.WORKSPACE.getByName(workspace).fetch(routed);
      if (response.status >= 400) console.warn('Workspace request rejected', request.method, url.pathname, response.status);
      return response;
    }
    if (url.pathname === '/owner/sign-in') {
      return session
        ? new Response(null, { status: 303, headers: { ...headers, Location: '/' } })
        : signInPage();
    }
    const appEntry = ['/', '/scan'].includes(url.pathname);
    if (appEntry && !session) {
      return Response.redirect(new URL('/owner/sign-in', url), 303);
    }
    const response = await env.ASSETS.fetch(request);
    if (appEntry && request.method === 'GET' && response.ok && session &&
        session.expires - Date.now() <= sessionRefreshWindow) {
      const renewed = new Response(response.body, response);
      renewed.headers.set('Cache-Control', 'no-store');
      renewed.headers.set('Set-Cookie', ownerCookie(session.account, env.SILENT_PING_OWNER_KEY));
      return renewed;
    }
    return response;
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
    this.sql.exec('CREATE TABLE IF NOT EXISTS accounts (username TEXT PRIMARY KEY, workspace TEXT UNIQUE NOT NULL, salt TEXT NOT NULL, hash TEXT NOT NULL)');
    this.sql.exec('CREATE TABLE IF NOT EXISTS lost_feed (workspace TEXT NOT NULL, item_id TEXT NOT NULL, indexed_at INTEGER NOT NULL, PRIMARY KEY (workspace, item_id))');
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

  usernameFor(workspace) {
    if (workspace === 'primary') return normalizeUsername(this.env.SILENT_PING_OWNER_USERNAME ?? 'owner');
    return this.sql.exec('SELECT username FROM accounts WHERE workspace = ?', workspace).toArray()[0]?.username ?? null;
  }

  profileAvatarForChat() {
    const { state } = this.sql.exec('SELECT state FROM workspace').one();
    return JSON.parse(state).profileAvatar ?? null;
  }

  indexPublication(workspace, itemId) {
    this.sql.exec(`INSERT INTO lost_feed VALUES (?, ?, ?) ON CONFLICT(workspace, item_id)
      DO UPDATE SET indexed_at = excluded.indexed_at`, workspace, itemId, Date.now());
  }

  feedIndex() {
    return this.sql.exec('SELECT workspace, item_id FROM lost_feed ORDER BY indexed_at DESC LIMIT 32').toArray();
  }

  publishedItems(ids) {
    const { state } = this.sql.exec('SELECT state FROM workspace').one();
    const selected = new Set(ids);
    return JSON.parse(state).items.filter(item => selected.has(item.id) && item.status === 'lost' &&
      !item.handedOver && Number.isFinite(item.publishedAt)).map(item => ({
        name: item.name ?? '', category: item.category ?? '', slug: item.qrSlug, publishedAt: item.publishedAt,
      }));
  }

  async login(request, url, registering = false) {
    const mode = registering ? 'register' : 'login';
    const key = this.env.SILENT_PING_OWNER_KEY;
    if (!key || key.length < 24) return signInPage('Owner access is being configured.', 503);
    if (request.method !== 'POST' || request.headers.get('origin') !== url.origin) return json('Invalid origin', 403);
    if (Number(request.headers.get('content-length')) > 4096) return json('Request too large', 413);
    const client = request.headers.get('CF-Connecting-IP') ?? 'local';
    const now = Date.now();
    this.sql.exec('DELETE FROM failed_logins WHERE until <= ?', now);
    const limit = this.sql.exec('SELECT attempts FROM failed_logins WHERE client = ?', client).toArray()[0];
    if (limit?.attempts >= 6) return signInPage('Too many attempts. Try again later.', 429, mode);
    const body = await request.text();
    if (body.length > 4096) return json('Request too large', 413);
    const form = new URLSearchParams(body);
    const legacyUsername = normalizeUsername(this.env.SILENT_PING_OWNER_USERNAME ?? 'owner');
    const suppliedUsername = normalizeUsername(form.get('username') ?? '');
    const password = form.get('password') ?? '';
    if (password.length > 128) return signInPage('Use a password of at most 128 characters.', 400, mode);
    // Count attempts before hashing so concurrent requests share the same limit.
    this.sql.exec(`INSERT INTO failed_logins VALUES (?, 1, ?)
      ON CONFLICT(client) DO UPDATE SET attempts = attempts + 1`, client, now + 300000);
    let account;
    if (registering) {
      if (!validUsername(suppliedUsername) || password.length < 9) {
        return signInPage('Enter a username of 1–64 characters and a password of at least 9 characters.', 400, mode);
      }
      if (['owner', legacyUsername].includes(suppliedUsername)) return signInPage('Choose another username.', 409, mode);
      const salt = randomBytes(16).toString('hex');
      const hash = await passwordHash(password, salt);
      account = `a${randomBytes(8).toString('hex')}`;
      const created = this.sql.exec('INSERT OR IGNORE INTO accounts VALUES (?, ?, ?, ?)', suppliedUsername, account, salt, hash);
      if (!created.rowsWritten) return signInPage('Choose another username.', 409, mode);
    } else if (suppliedUsername === legacyUsername) {
      if (same(sign(key, password), sign(key, key))) account = 'primary';
    } else if (validUsername(suppliedUsername)) {
      const entry = this.sql.exec('SELECT workspace, salt, hash FROM accounts WHERE username = ?', suppliedUsername).toArray()[0];
      const hash = await passwordHash(password || '\x00', entry?.salt ?? '00000000000000000000000000000000');
      if (entry && same(hash, entry.hash)) account = entry.workspace;
    }
    if (!account) return signInPage('Check your username and password and try again.', 401);
    if (!registering) this.sql.exec('DELETE FROM failed_logins WHERE client = ?', client);
    return new Response(null, { status: 303, headers: { ...headers, Location: '/',
      'Set-Cookie': ownerCookie(account, key) } });
  }

  async fetch(request) {
    const url = new URL(request.url);
    if (url.pathname === '/owner/login') return this.login(request, url);
    if (url.pathname === '/owner/register') return this.login(request, url, true);
    if (url.pathname === '/api/health') return Response.json({ status: 'ok' }, { headers });
    const slug = request.headers.get('x-finder-tag');
    const key = request.headers.get('x-finder-key');
    const workspace = request.headers.get('x-silentping-workspace');
    const signedIn = workspace === ownerAccount(request, this.env.SILENT_PING_OWNER_KEY) && workspace !== null;
    const ownerName = decodeURIComponent(request.headers.get('x-silentping-owner-name') ?? '');
    const finderName = decodeURIComponent(request.headers.get('x-silentping-finder-name') ?? '');
    const access = slugPattern.test(slug ?? '')
      ? { kind: 'finder', slug, key: keyPattern.test(key ?? '') ? key : null, ownerSignedIn: signedIn, ownerName, finderName,
        finderAvatar: request.headers.get('x-silentping-finder-avatar') }
      : (signedIn ? { kind: 'owner', ownerSignedIn: true, workspace, ownerName,
        feedPublication: request.headers.get('x-silentping-publish') === '1' } : null);
    if (!access) return json('Owner sign-in required.', 401);
    if (url.pathname === '/api/events' && access.kind === 'finder') {
      const state = JSON.parse(this.sql.exec('SELECT state FROM workspace').one().state);
      const item = state.items.find(item => item.qrSlug === access.slug);
      if (!access.key || !item || !state.pings.some(ping =>
        ping.itemId === item.id && ping.clientPingId === access.key)) {
        return json('A finder session is required for live updates.', 403);
      }
    }
    const response = await fetchResponse(this.api, request, url, access);
    if (access.kind === 'owner' && url.pathname === '/api/state' && request.method === 'GET') {
      response.headers.set('x-silentping-workspace', workspace);
      if (ownerName) response.headers.set('x-silentping-username', encodeURIComponent(ownerName));
    }
    return response;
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


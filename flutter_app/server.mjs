import { createRecoveryApi } from './recovery-api.mjs';
import { createServer } from 'node:http';
import { createReadStream } from 'node:fs';
import { mkdir, stat } from 'node:fs/promises';
import { extname, resolve, sep } from 'node:path';
import { DatabaseSync } from 'node:sqlite';
import { fileURLToPath } from 'node:url';

const webRoot = fileURLToPath(new URL('./build/web', import.meta.url));
const dataRoot = fileURLToPath(new URL('./data.local', import.meta.url));
const databasePath = process.env.SILENT_PING_DB ?? resolve(dataRoot, 'silent-ping.sqlite');
const port = Number(process.env.PORT ?? 8080);
const contentTypes = {
  '.html': 'text/html; charset=utf-8', '.js': 'text/javascript; charset=utf-8',
  '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png',
  '.svg': 'image/svg+xml', '.ttf': 'font/ttf', '.otf': 'font/otf',
};

await stat(resolve(webRoot, 'index.html'));
if (process.env.SILENT_PING_DB == null) await mkdir(dataRoot, { recursive: true });
const db = new DatabaseSync(databasePath);
db.exec(`
  PRAGMA busy_timeout = 5000;
  CREATE TABLE IF NOT EXISTS workspace (
    id INTEGER PRIMARY KEY CHECK (id = 1), revision INTEGER NOT NULL, state TEXT
  );
  INSERT OR IGNORE INTO workspace VALUES (1, 0, NULL);
`);
const readState = db.prepare('SELECT revision, state FROM workspace WHERE id = 1');
const saveState = db.prepare(`
  UPDATE workspace SET state = ?, revision = revision + 1
  WHERE id = 1 AND revision = ?
`);

const handleApi = createRecoveryApi(readState, saveState,
  Number(process.env.SILENT_PING_LOCATION_LEASE_MS ?? 25_000));

function reply(res, status, body) {
  res.writeHead(status, { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' });
  res.end(JSON.stringify(body));
}

async function handle(req, res) {
  const localPort = req.socket.localPort;
  if (![ `localhost:${localPort}`, `127.0.0.1:${localPort}`, `[::1]:${localPort}` ].includes(req.headers.host)) {
    return reply(res, 403, { error: 'Use localhost' });
  }
  const pathname = decodeURIComponent(new URL(req.url, 'http://localhost').pathname);
  if (pathname.startsWith('/api/')) {
    req.origin = `http://${req.headers.host}`;
    return handleApi(req, res, pathname);
  }
  if (req.method !== 'GET' && req.method !== 'HEAD') {
    return reply(res, 405, { error: 'Use GET or HEAD' });
  }

  const appRoute = pathname === '/' || pathname === '/scan' || /^\/s\/[a-zA-Z0-9_-]{3,32}\/?$/.test(pathname);
  const file = resolve(webRoot, appRoute ? 'index.html' : `.${pathname}`);
  if (!file.startsWith(`${webRoot}${sep}`)) return reply(res, 404, { error: 'Not found' });
  const info = await stat(file).catch(() => null);
  if (!info?.isFile()) return reply(res, 404, { error: 'Not found' });
  res.writeHead(200, {
    'Content-Type': contentTypes[extname(file)] ?? 'application/octet-stream',
    'Content-Length': info.size,
    'Cache-Control': 'no-cache',
  });
  if (req.method === 'HEAD') return res.end();
  createReadStream(file).on('error', () => res.destroy()).pipe(res);
}

function handleRequest(req, res) {
  handle(req, res).catch((error) => {
    if (error instanceof URIError) return reply(res, 400, { error: 'Invalid URL' });
    console.error(error);
    if (res.headersSent) return res.destroy();
    reply(res, 500, { error: 'Local server error' });
  });
}
const server = createServer(handleRequest);
server.listen(port, '127.0.0.1', () => {
  console.log(`Silent Ping is running at http://localhost:${server.address().port}`);
  const ipv6 = createServer(handleRequest);
  ipv6.on('error', error => {
    console.warn(`IPv6 loopback unavailable (${error.code}). The IPv4 loopback remains active.`);
  });
  ipv6.listen(server.address().port, '::1');
});

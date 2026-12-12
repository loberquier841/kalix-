// Serveur d'essai local : expose l'API de comptes (src/api.js) sur SQLite réel, pour tester le client Dart. Usage : SQLITE_FROM=… node test/serve.mjs 8787
import { createRequire } from 'node:module'; import fs from 'node:fs'; import http from 'node:http'; import path from 'node:path';
const require = createRequire(process.env.SQLITE_FROM || import.meta.url); const Database = require('better-sqlite3');
import { handleApi } from '../src/api.js';
const db = new Database(':memory:'); db.exec(fs.readFileSync(new URL('../migrations/0001_comptes.sql', import.meta.url), 'utf8')); db.pragma('foreign_keys = ON');
const stmt = (sql, args = []) => ({ bind: (...a) => stmt(sql, a), first: async () => db.prepare(sql).get(...args) ?? null, all: async () => ({ results: db.prepare(sql).all(...args) }),
  run: async () => ({ meta: { changes: db.prepare(sql).run(...args).changes } }), _run: () => db.prepare(sql).run(...args) });
const env = { DB: { prepare: (s) => stmt(s), batch: async (l) => { db.transaction(() => l.forEach((x) => x._run()))(); return []; } } };
const PUB = process.env.STATIC_DIR; const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.css': 'text/css' };
http.createServer(async (rq, rs) => { const ch = []; for await (const c of rq) ch.push(c);
  if (PUB && !rq.url.startsWith('/api/')) { let f = path.join(PUB, decodeURIComponent(rq.url.split('?')[0])); if (f.endsWith('/')) f += 'index.html'; if (!f.startsWith(PUB) || !fs.existsSync(f)) { rs.writeHead(404); return rs.end(); } rs.writeHead(200, { 'content-type': MIME[path.extname(f)] || 'application/octet-stream' }); return rs.end(fs.readFileSync(f)); }
  const r = await handleApi(new Request('http://localhost' + rq.url, { method: rq.method, headers: rq.headers, body: ['GET', 'HEAD'].includes(rq.method) ? undefined : Buffer.concat(ch) }), env);
  rs.writeHead(r.status, { 'content-type': 'application/json' }); rs.end(await r.text()); }).listen(+process.argv[2] || 8787, () => console.log('prêt'));

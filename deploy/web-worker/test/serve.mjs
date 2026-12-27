// Serveur d'essai local : expose l'API de comptes (src/api.js) sur SQLite réel, pour tester le client Dart. Usage : node test/serve.mjs 8787
import fs from 'node:fs'; import http from 'node:http'; import path from 'node:path';
import { handleApi } from '../src/api.js';
import { makeD1 } from './d1.mjs';
// E-mails d'essai : rien n'est envoyé, le message s'affiche dans ce terminal.
const env = { DB: (await makeD1()).DB, RESEND_API_KEY: 'essai', MAIL_FROM: 'essai@kalix.test', DATA_KEY: 'essai-data', ESCROW_KEY: 'essai-escrow', ADMIN_EMAIL: process.env.ADMIN_EMAIL || 'claude@kalix.test',
  MAIL_FETCH: async (u, o) => { const m = JSON.parse(o.body); console.log('MAIL ' + m.to[0] + ' : ' + m.text.replace(/\n/g, ' ')); return { ok: true }; } };
const PUB = process.env.STATIC_DIR; const MIME = { '.html': 'text/html', '.js': 'text/javascript', '.json': 'application/json', '.wasm': 'application/wasm', '.png': 'image/png', '.css': 'text/css' };
http.createServer(async (rq, rs) => { const ch = []; for await (const c of rq) ch.push(c);
  if (PUB && !rq.url.startsWith('/api/')) { let f = path.join(PUB, decodeURIComponent(rq.url.split('?')[0])); if (f.endsWith('/')) f += 'index.html'; if (!f.startsWith(PUB) || !fs.existsSync(f)) { rs.writeHead(404); return rs.end(); } rs.writeHead(200, { 'content-type': MIME[path.extname(f)] || 'application/octet-stream' }); return rs.end(fs.readFileSync(f)); }
  const r = await handleApi(new Request('http://localhost' + rq.url, { method: rq.method, headers: rq.headers, body: ['GET', 'HEAD'].includes(rq.method) ? undefined : Buffer.concat(ch) }), env);
  rs.writeHead(r.status, { 'content-type': 'application/json' }); rs.end(await r.text()); }).listen(+process.argv[2] || 8787, () => console.log('prêt'));

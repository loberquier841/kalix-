// Base D1 d'essai sur le SQLite de Python : aucun module à installer.
import { spawn } from 'node:child_process';
import fs from 'node:fs';
import readline from 'node:readline';
import { fileURLToPath } from 'node:url';

export async function makeD1() {
  const py = spawn('python3', ['-I', fileURLToPath(new URL('sqlite_bridge.py', import.meta.url))], { stdio: ['pipe', 'pipe', 'inherit'] });
  const waiting = [];
  readline.createInterface({ input: py.stdout }).on('line', (l) => waiting.shift()(JSON.parse(l)));
  const ask = (q) => new Promise((res, rej) => { waiting.push((r) => r.error ? rej(new Error(r.error)) : res(r)); py.stdin.write(JSON.stringify(q) + '\n'); });
  const dir = new URL('../migrations/', import.meta.url);
  for (const f of fs.readdirSync(dir).sort()) await ask({ op: 'script', sql: fs.readFileSync(new URL(f, dir), 'utf8') });
  await ask({ op: 'script', sql: 'PRAGMA foreign_keys = ON' });
  const stmt = (sql, args = []) => ({
    sql, args,
    bind: (...a) => stmt(sql, a),
    first: async () => (await ask({ op: 'run', sql, args })).rows[0] ?? null,
    all: async () => ({ results: (await ask({ op: 'run', sql, args })).rows }),
    run: async () => ({ meta: { changes: (await ask({ op: 'run', sql, args })).changes } }),
  });
  return {
    DB: { prepare: (s) => stmt(s), batch: async (l) => { await ask({ op: 'batch', list: l.map((x) => [x.sql, x.args]) }); return []; } },
    query: async (sql, ...args) => (await ask({ op: 'run', sql, args })).rows,
    close: () => py.stdin.end(),
  };
}

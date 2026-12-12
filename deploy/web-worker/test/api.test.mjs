// Essais de l'API de comptes sur une vraie base SQLite (shim D1 minimal). Lancer : node test/api.test.mjs  (npm i better-sqlite3 dans un dossier voisin, voir README)
import { createRequire } from 'node:module'; import fs from 'node:fs'; import assert from 'node:assert/strict';
const require = createRequire(process.env.SQLITE_FROM || import.meta.url); const Database = require('better-sqlite3');
import { handleApi } from '../src/api.js';
const db = new Database(':memory:'); db.exec(fs.readFileSync(new URL('../migrations/0001_comptes.sql', import.meta.url), 'utf8')); db.pragma('foreign_keys = ON');
const stmt = (sql, args = []) => ({ bind: (...a) => stmt(sql, a),
  first: async () => db.prepare(sql).get(...args) ?? null, all: async () => ({ results: db.prepare(sql).all(...args) }),
  run: async () => ({ meta: { changes: db.prepare(sql).run(...args).changes } }), _run: () => db.prepare(sql).run(...args) });
const env = { DB: { prepare: (s) => stmt(s), batch: async (l) => { db.transaction(() => l.forEach((x) => x._run()))(); return []; } } };
let n = 0; const call = async (method, path, body, token, ip = '1.1.1.1') => {
  const r = await handleApi(new Request('https://x.test' + path, { method, headers: { 'content-type': 'application/json', 'cf-connecting-ip': ip, ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body ? JSON.stringify(body) : undefined }), env);
  return { s: r.status, j: await r.json() };
};
const ok = (name) => console.log('✔', ++n, name);
const B = (c) => Buffer.from(c.repeat(32)).toString('base64');
const reg = { email: 'Loic@Exemple.fr', salt: B('s').slice(0, 22), iter: 600000, authKey: B('a'), wrappedKey: B('w'), recoveryAuth: B('r'), wrappedKeyRecovery: B('x') };

let r = await call('POST', '/api/kdf', { email: 'inconnu@x.fr' }); assert.equal(r.s, 200); const f1 = r.j.salt; r = await call('POST', '/api/kdf', { email: 'inconnu@x.fr' }); assert.equal(r.j.salt, f1); ok('sel factice stable pour un e-mail inconnu');
r = await call('POST', '/api/register', { ...reg, iter: 10 }); assert.equal(r.s, 400); ok('itérations trop faibles refusées');
r = await call('POST', '/api/register', { ...reg, authKey: 'pas base64 !' }); assert.equal(r.s, 400); ok('champs invalides refusés');
r = await call('POST', '/api/register', reg); assert.equal(r.s, 201); let tok = r.j.token; ok('inscription');
r = await call('POST', '/api/register', reg, null, '2.2.2.2'); assert.equal(r.s, 409); ok('compte déjà existant refusé');
const row = db.prepare('select * from users').get(); assert.notEqual(row.auth_hash, reg.authKey); assert.ok(!JSON.stringify(row).includes(reg.authKey)); assert.equal(row.email, 'loic@exemple.fr'); ok('authKey jamais stockée en clair, e-mail normalisé');
r = await call('POST', '/api/kdf', { email: 'loic@exemple.fr' }); assert.equal(r.j.salt, reg.salt); ok('sel réel renvoyé');
r = await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: B('z') }); assert.equal(r.s, 401); ok('mauvais mot de passe refusé');
r = await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: reg.authKey, label: 'PC' }); assert.equal(r.s, 200); assert.equal(r.j.wrappedKey, reg.wrappedKey); const tok2 = r.j.token; ok('connexion + clé enveloppée');
r = await call('GET', '/api/sync'); assert.equal(r.s, 401); ok('synchro refusée sans session');
r = await call('GET', '/api/sync', null, tok); assert.deepEqual(r.j, { version: 0, blob: null, updatedAt: null }); ok('coffre vide au départ');
r = await call('PUT', '/api/sync', { baseVersion: 0, blob: B('1') }, tok); assert.equal(r.j.version, 1); ok('1re écriture v1');
r = await call('PUT', '/api/sync', { baseVersion: 0, blob: B('2') }, tok2); assert.equal(r.s, 409); assert.equal(r.j.version, 1); ok('conflit détecté (pas d’écrasement silencieux)');
r = await call('PUT', '/api/sync', { baseVersion: 1, blob: B('2') }, tok2); assert.equal(r.j.version, 2); r = await call('GET', '/api/sync', null, tok); assert.equal(r.j.blob, B('2')); ok('écriture v2 lisible depuis un autre appareil');
r = await call('PUT', '/api/sync', { baseVersion: 2, blob: 'A'.repeat(1_600_000) }, tok); assert.ok([413, 400].includes(r.s)); ok('blob trop gros refusé');
r = await call('GET', '/api/sessions', null, tok); assert.equal(r.j.sessions.length, 2); const other = r.j.sessions.find((x) => x.id !== r.j.current); ok('liste des appareils');
r = await call('DELETE', '/api/sessions/' + other.id, null, tok); r = await call('GET', '/api/sync', null, tok2); assert.equal(r.s, 401); ok('révocation d’un appareil');
for (let i = 0; i < 6; i++) await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: B('q') }, null, '9.9.9.9'); r = await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: reg.authKey }, null, '9.9.9.9'); assert.equal(r.s, 429); ok('limitation des tentatives (même avec le bon mot de passe)');
r = await call('POST', '/api/recover/start', { email: 'loic@exemple.fr', recoveryAuth: B('n') }, null, '3.3.3.3'); assert.equal(r.s, 401); ok('mauvaise clé de secours refusée');
r = await call('POST', '/api/recover/start', { email: 'loic@exemple.fr', recoveryAuth: reg.recoveryAuth }, null, '3.3.3.3'); assert.equal(r.j.wrappedKeyRecovery, reg.wrappedKeyRecovery); ok('clé de secours : clé enveloppée renvoyée');
r = await call('POST', '/api/recover/finish', { email: 'loic@exemple.fr', recoveryAuth: reg.recoveryAuth, newAuthKey: B('N'), newWrappedKey: B('M'), newSalt: B('t').slice(0, 22), newIter: 600000 }, null, '3.3.3.3'); assert.equal(r.j.ok, true); ok('nouveau mot de passe via clé de secours');
r = await call('GET', '/api/sync', null, tok); assert.equal(r.s, 401); ok('toutes les sessions révoquées après réinitialisation');
r = await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: reg.authKey }, null, '4.4.4.4'); assert.equal(r.s, 401); r = await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: B('N') }, null, '4.4.4.4'); assert.equal(r.s, 200); const tok3 = r.j.token; ok('ancien mot de passe invalide, nouveau valide');
r = await call('GET', '/api/sync', null, tok3); assert.equal(r.j.blob, B('2')); ok('données conservées après réinitialisation');
r = await call('DELETE', '/api/account', { authKey: B('z') }, tok3); assert.equal(r.s, 401); ok('suppression refusée avec un mauvais mot de passe');
r = await call('DELETE', '/api/account', { authKey: B('N') }, tok3); assert.equal(r.j.ok, true); assert.equal(db.prepare('select count(*) c from users').get().c + db.prepare('select count(*) c from vault').get().c + db.prepare('select count(*) c from sessions').get().c, 0); ok('suppression définitive du compte et des données');
r = await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: B('N') }, null, '5.5.5.5'); assert.equal(r.s, 401); ok('compte supprimé : connexion impossible');
r = await handleApi(new Request('https://x.test/api/sync', { method: 'GET' }), {}); assert.equal(r.status, 503); ok('sans base D1 : 503 propre');
console.log('\nTOUS LES ESSAIS RÉUSSIS :', n);

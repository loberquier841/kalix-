// Essais de l'API de comptes sur une vraie base SQLite. Lancer : node test/api.test.mjs
import assert from 'node:assert/strict';
import { handleApi } from '../src/api.js';
import { sendMail } from '../src/mail.js';
import { cleanup } from '../src/cleanup.js';
import { makeD1 } from './d1.mjs';
const d1 = await makeD1();
const env = { DB: d1.DB };
let n = 0; const call = async (method, path, body, token, ip = '1.1.1.1') => {
  const r = await handleApi(new Request('https://x.test' + path, { method, headers: { 'content-type': 'application/json', 'cf-connecting-ip': ip, ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body ? JSON.stringify(body) : undefined }), env);
  return { s: r.status, j: await r.json() };
};
const ok = (name) => console.log('✔', ++n, name);
const B = (c) => Buffer.from(c.repeat(32)).toString('base64');
const reg = { age16: true, email: 'Loic@Exemple.fr', salt: B('s').slice(0, 22), iter: 600000, authKey: B('a'), wrappedKey: B('w'), recoveryAuth: B('r'), wrappedKeyRecovery: B('x') };

let r = await call('POST', '/api/kdf', { email: 'inconnu@x.fr' }); assert.equal(r.s, 200); const f1 = r.j.salt; r = await call('POST', '/api/kdf', { email: 'inconnu@x.fr' }); assert.equal(r.j.salt, f1); ok('sel factice stable pour un e-mail inconnu');
for (const age16 of [undefined, false, 'oui']) { r = await call('POST', '/api/register', { ...reg, age16 }); assert.equal(r.j.error, 'age_requis'); } ok('inscription refusée sans confirmation des 16 ans');
r = await call('POST', '/api/register', { ...reg, iter: 10 }); assert.equal(r.s, 400); ok('itérations trop faibles refusées');
r = await call('POST', '/api/register', { ...reg, authKey: 'pas base64 !' }); assert.equal(r.s, 400); ok('champs invalides refusés');
r = await call('POST', '/api/register', reg); assert.equal(r.s, 201); let tok = r.j.token; ok('inscription');
r = await call('POST', '/api/register', reg, null, '2.2.2.2'); assert.equal(r.s, 409); ok('compte déjà existant refusé');
const [row] = await d1.query('select * from users'); assert.notEqual(row.auth_hash, reg.authKey); assert.ok(!JSON.stringify(row).includes(reg.authKey)); assert.equal(row.email, 'loic@exemple.fr'); ok('authKey jamais stockée en clair, e-mail normalisé');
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
r = await call('DELETE', '/api/account', { authKey: B('N') }, tok3); assert.equal(r.j.ok, true); for (const t of ['users', 'vault', 'sessions']) assert.equal((await d1.query('select count(*) c from ' + t))[0].c, 0); ok('suppression définitive du compte et des données');
r = await call('POST', '/api/login', { email: 'loic@exemple.fr', authKey: B('N') }, null, '5.5.5.5'); assert.equal(r.s, 401); ok('compte supprimé : connexion impossible');
r = await handleApi(new Request('https://x.test/api/sync', { method: 'GET' }), {}); assert.equal(r.status, 503); ok('sans base D1 : 503 propre');

// ---- e-mails, rôle créateur, avis
const mails = [];
const menv = { DB: d1.DB, RESEND_API_KEY: 'cle-essai', MAIL_FROM: 'KALIX <no-reply@exemple.fr>', ADMIN_EMAIL: 'chef@exemple.fr', MAIL_FETCH: async (u, o) => { mails.push(JSON.parse(o.body)); return { ok: true }; } };
const mc = async (method, path, body, token, ip = '6.6.6.6', e = menv) => {
  const res = await handleApi(new Request('https://x.test' + path, { method, headers: { 'content-type': 'application/json', 'cf-connecting-ip': ip, ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body ? JSON.stringify(body) : undefined }), e);
  return { s: res.status, j: await res.json() };
};
r = await mc('POST', '/api/register', { ...reg, email: 'chef@exemple.fr' }); const chef = r.j.token;
r = await mc('GET', '/api/me', null, chef); assert.equal(r.j.role, 'user'); assert.equal(r.j.verified, 0); ok('adresse du créateur non prouvée : aucun droit');
r = await mc('POST', '/api/email/send-code', {}, chef, '6.6.6.6', env); assert.equal(r.s, 503); ok('sans clé d’envoi : aucun e-mail, message clair');
r = await mc('POST', '/api/email/send-code', {}, chef); assert.equal(r.s, 200); assert.equal(mails.length, 1); assert.ok(!mails[0].attachments); ok('code envoyé, sans pièce jointe');
r = await mc('POST', '/api/email/send-code', {}, chef); assert.equal(r.s, 429); assert.equal(mails.length, 1); ok('second code demandé trop vite : refusé');
const code = mails[0].text.match(/\d{6}/)[0];
r = await mc('POST', '/api/email/verify', { code: code === '000000' ? '000001' : '000000' }, chef); assert.equal(r.s, 401); ok('mauvais code refusé');
r = await mc('POST', '/api/email/verify', { code }, chef); assert.equal(r.j.role, 'admin'); ok('bon code : adresse vérifiée, rôle créateur');
r = await mc('POST', '/api/feedback', { tag: 'idee', text: 'Un mode sombre !' }, null, '7.7.7.7'); assert.equal(r.s, 201);
r = await mc('POST', '/api/feedback', { tag: 'idee', text: 'un mode  sombre' }, null, '8.8.8.8'); assert.equal(r.s, 201);
r = await mc('POST', '/api/feedback', { tag: 'autre', text: 'x' }); assert.equal(r.s, 400); ok('avis anonyme accepté, étiquette inconnue refusée');
r = await mc('GET', '/api/admin/feedback', null, chef); assert.equal(r.j.items.length, 1); assert.equal(r.j.items[0].count, 2); ok('avis identiques regroupés');
assert.deepEqual(Object.keys((await d1.query('select * from feedback'))[0]).sort(), ['created_at', 'tag', 'text']); ok('aucun identifiant attaché aux avis');
r = await mc('GET', '/api/admin/stats', null, chef); assert.equal(r.j.comptes, 1); assert.ok(!JSON.stringify(r.j).includes('@')); ok('statistiques sans adresse');
r = await mc('POST', '/api/register', { ...reg, email: 'autre@exemple.fr' }, null, '11.0.0.1'); const autre = r.j.token;
r = await mc('GET', '/api/admin/stats', null, autre); assert.equal(r.s, 403); ok('compte normal : espace créateur interdit');
r = await mc('PUT', '/api/admin/premium', { email: 'autre@exemple.fr', premium: true }, chef); assert.equal(r.s, 200); r = await mc('GET', '/api/me', null, autre); assert.equal(r.j.premium, 1); ok('drapeau premium modifiable par le créateur seulement');
// ---- attaques contre notre propre serveur
for (const raw of ['null', '[]', '12', '"x"', '{', '']) {
  for (const path of ['/api/login', '/api/register', '/api/kdf', '/api/feedback', '/api/recover/start', '/api/recover/finish']) {
    const res = await handleApi(new Request('https://x.test' + path, { method: 'POST', headers: { 'content-type': 'application/json', 'cf-connecting-ip': '12.' + raw.length + '.0.1' }, body: raw }), menv);
    assert.ok(res.status >= 400 && res.status < 500, path + ' ' + raw + ' ' + res.status);
  }
}
ok('corps de requête absurdes : refus propre, jamais d’erreur 500');
r = await mc('POST', '/api/login', { email: "' OR 1=1 --@x.fr", authKey: B('a') }, null, '12.0.0.2'); assert.ok(r.s === 400 || r.s === 401); assert.equal((await d1.query('select count(*) c from users'))[0].c, 2); ok('injection SQL sans effet');
r = await mc('GET', '/api/me', null, 'x'.repeat(500)); assert.equal(r.s, 401); ok('jeton démesuré refusé');
const before = mails.length;
r = await mc('POST', '/api/logout', {}, autre); assert.equal(mails.length, before); ok('adresse non prouvée : aucun e-mail au dernier appareil déconnecté');
await d1.query("delete from mail_log");
r = await mc('POST', '/api/logout', {}, chef); assert.equal(mails.length, before + 1); assert.match(mails.at(-1).text, /https:\/\/x\.test\/recuperer\.html/); ok('dernier appareil déconnecté : lien de récupération envoyé');
r = await mc('POST', '/api/login', { email: 'chef@exemple.fr', authKey: reg.authKey }, null, '12.0.0.3'); const again = r.j.token;
for (let i = 0; i < 6; i++) await mc('DELETE', '/api/account', { authKey: B('z') }, again);
r = await mc('DELETE', '/api/account', { authKey: reg.authKey }, again); assert.equal(r.s, 429); ok('suppression de compte : essais limités');
// ---- adresses à part et réinitialisation par e-mail
await d1.query('delete from attempts'); await d1.query('delete from mail_log');
const kenv = { ...menv, DATA_KEY: 'secret-data', ESCROW_KEY: 'secret-escrow' };
const k = (method, path, body, token, ip = '13.0.0.1') => mc(method, path, body, token, ip, kenv);
r = await k('POST', '/api/register', { ...reg, email: 'zoe@exemple.fr' }); assert.equal(r.s, 201); const zoe = r.j.token;
const dump = async () => JSON.stringify([await d1.query('select * from users'), await d1.query('select * from vault'), await d1.query('select * from contacts'), await d1.query('select * from escrow')]);
assert.ok(!(await dump()).includes('zoe@')); ok('adresse absente en clair de toute la base');
r = await k('POST', '/api/register', { ...reg, email: 'ZOE@exemple.fr' }, null, '13.0.0.2'); assert.equal(r.s, 409); ok('compte en double refusé même avec adresse chiffrée');
r = await k('GET', '/api/me', null, zoe); assert.equal(r.j.email, 'zoe@exemple.fr'); assert.equal(r.j.escrow, false); ok('adresse relue par son propriétaire');
r = await k('PUT', '/api/escrow', { dataKey: B('k') }, zoe); assert.equal(r.s, 403); ok('clé séquestrée refusée tant que l’adresse n’est pas prouvée');
const n0 = mails.length;
r = await k('POST', '/api/reset/start', { email: 'zoe@exemple.fr' }); assert.equal(r.s, 200); assert.equal(mails.length, n0); ok('sans activation : aucun e-mail de réinitialisation');
await k('POST', '/api/email/send-code', {}, zoe); r = await k('POST', '/api/email/verify', { code: mails.at(-1).text.match(/\d{6}/)[0] }, zoe); assert.equal(r.s, 200);
r = await k('PUT', '/api/escrow', { dataKey: B('k') }, zoe); assert.equal(r.s, 200); assert.ok(!(await dump()).includes(B('k'))); ok('clé séquestrée chiffrée par le secret du serveur');
await d1.query('delete from mail_log');
r = await k('POST', '/api/reset/start', { email: 'inconnu@exemple.fr' }); assert.equal(r.s, 200); ok('adresse inconnue : même réponse');
r = await k('POST', '/api/reset/start', { email: 'zoe@exemple.fr' }); const rc = mails.at(-1).text.match(/\d{6}/)[0];
r = await k('POST', '/api/reset/open', { email: 'zoe@exemple.fr', code: rc === '000000' ? '000001' : '000000' }); assert.equal(r.s, 401); ok('mauvais code : aucune clé');
r = await k('POST', '/api/reset/open', { email: 'zoe@exemple.fr', code: rc }); assert.equal(r.j.dataKey, B('k')); ok('bon code : la clé est rendue');
r = await k('POST', '/api/reset/finish', { email: 'zoe@exemple.fr', code: rc, newAuthKey: B('Z'), newWrappedKey: B('Y'), newSalt: B('t').slice(0, 22), newIter: 600000 }); assert.equal(r.s, 200); assert.equal((await k('GET', '/api/me', null, zoe)).s, 401); ok('nouveau mot de passe, anciens appareils déconnectés');
r = await k('POST', '/api/reset/open', { email: 'zoe@exemple.fr', code: rc }); assert.equal(r.s, 401); ok('code à usage unique');
r = await k('POST', '/api/login', { email: 'zoe@exemple.fr', authKey: B('Z') }); const z2 = r.j.token; await k('DELETE', '/api/escrow', {}, z2); await d1.query('delete from mail_log'); const n1 = mails.length; await k('POST', '/api/reset/start', { email: 'zoe@exemple.fr' }); assert.equal(mails.length, n1); ok('désactivation : plus de réinitialisation par e-mail');
{ // Palier d'e-mails à 80 % : une seule alerte, vers l'administrateur.
  const month = 'mails:' + new Date().toISOString().slice(0, 7);
  await d1.query('delete from mail_log'); await d1.query(`insert or replace into meta(k,v) values('${month}','2399')`);
  const before = mails.length;
  assert.equal(await sendMail(menv, 'no_device', 'q1', 'a@exemple.fr', { link: 'x' }), 'ok');
  assert.equal(await sendMail(menv, 'no_device', 'q2', 'b@exemple.fr', { link: 'x' }), 'ok');
  const alerts = mails.slice(before).filter((m) => m.subject.includes('quota'));
  assert.equal(alerts.length, 1); assert.deepEqual(alerts[0].to, ['chef@exemple.fr']); assert.match(alerts[0].text, /2400 .* 3000/); ok('alerte à 80 % du palier d’e-mails');
}
d1.close();
// ── Banque (Bridge simulé) ──
{
  const d2 = await makeD1(), sent = [];
  const reply = (o, s = 200) => new Response(JSON.stringify(o), { status: s, headers: { 'content-type': 'application/json' } });
  const owners = {};
  const fake = async (url, o) => {
    const u = new URL(url), body = o.body ? JSON.parse(o.body) : null, who = (o.headers.Authorization || '').slice(7);
    sent.push({ url: u.href, method: o.method, headers: o.headers, body });
    if (o.method === 'DELETE') return new Response(null, { status: 204 });
    if (u.pathname.endsWith('/users')) return reply({}, 201);
    if (u.pathname.endsWith('/token')) return reply({ access_token: body.external_user_id, user: { uuid: 'u-' + body.external_user_id } });
    if (u.pathname.endsWith('/items')) return reply({ resources: [{ id: 3, status: 1010, status_code_description: 'Code demandé par la banque.' }], pagination: {} });
    if (u.pathname.endsWith('/connect-sessions')) return reply({ url: 'https://connect.bridgeapi.io/s/abc' }, 201);
    owners[who] ||= Object.keys(owners).length + 1;
    if (u.pathname.endsWith('/accounts')) return reply({ resources: [{ id: owners[who], item_id: 30 + owners[who], name: 'Compte', balance: 12.34, currency_code: 'EUR' }], pagination: {} });
    return reply({ resources: [{ id: 7, amount: -5.5, booking_date: '2026-12-01', clean_description: 'Boulangerie' }, { id: 8, amount: 1, deleted: true }], pagination: { next_uri: 'https://ailleurs.example/vol' } });
  };
  const benv = { DB: d2.DB, BRIDGE_CLIENT_ID: 'cid', BRIDGE_CLIENT_SECRET: 'csecret', BRIDGE_FETCH: fake };
  const bc = async (method, path, body, token, ip, e = benv) => {
    const res = await handleApi(new Request('https://x.test' + path, { method, headers: { 'content-type': 'application/json', 'cf-connecting-ip': ip || '7.7.7.7', ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body ? JSON.stringify(body) : undefined }), e);
    return { s: res.status, j: await res.json() };
  };
  const ana = (await bc('POST', '/api/register', { ...reg, email: 'ana@exemple.fr' }, null, '7.1.1.1')).j.token;
  const bo = (await bc('POST', '/api/register', { ...reg, email: 'bo@exemple.fr' }, null, '7.2.2.2')).j.token;
  let b = await bc('GET', '/api/bank/health'); assert.equal(b.s, 401); ok('banque : refusée sans compte KALIX');
  b = await bc('GET', '/api/bank/health', null, ana, null, { DB: d2.DB }); assert.equal(b.s, 503); assert.equal(b.j.error.summary, 'banque_non_activee'); ok('banque : sans identifiants Bridge, annoncée comme non activée');
  b = await bc('POST', '/api/bank/sessions', { institutionId: 'x' }, ana); assert.equal(b.s, 201); const sid = b.j.sessionId; assert.ok(b.j.link.startsWith('https://')); assert.ok(!sent.some((x) => JSON.stringify(x.body || '').includes('ana@exemple.fr'))); ok('banque : page officielle ouverte, adresse de la personne non transmise');
  b = await bc('GET', '/api/bank/sessions/' + sid, null, ana); assert.equal(b.j.status, 'linked'); const acc = b.j.accounts[0];
  b = await bc('GET', '/api/bank/sessions/' + sid, null, bo); assert.equal(b.s, 404); b = await bc('GET', `/api/bank/accounts/${acc}/details`, null, bo); assert.equal(b.s, 404); ok('banque : impossible de lire les comptes d’un autre');
  b = await bc('GET', `/api/bank/accounts/${acc}/balances`, null, ana); assert.equal(b.j.balances[0].amount, 1234);
  b = await bc('GET', `/api/bank/accounts/${acc}/transactions?date_from=2026-12-01&date_to=x`, null, ana); assert.deepEqual(b.j.transactions.map((t) => [t.amount, t.label]), [[-550, 'Boulangerie']]); assert.ok(sent.every((x) => x.url.startsWith('https://api.bridgeapi.io/'))); assert.ok(!JSON.stringify(b.j).includes('csecret')); ok('banque : soldes et opérations en centimes, secrets gardés par le serveur');
  b = await bc('GET', '/api/bank/sessions/' + sid, null, ana); assert.equal(b.j.problem, 'Code demandé par la banque.'); ok('banque : problème signalé par Bridge transmis');
  const gone = () => sent.filter((x) => x.method === 'DELETE').map((x) => new URL(x.url).pathname);
  b = await bc('DELETE', `/api/bank/sessions/${sid}?accounts=999`, null, ana); assert.equal(b.s, 200); assert.deepEqual(gone(), []);
  b = await bc('DELETE', `/api/bank/sessions/${sid}?accounts=${acc}`, null, ana); assert.equal(b.s, 200); assert.deepEqual(gone(), ['/v3/aggregation/items/31']); ok('banque : déconnecter retire la banque chez Bridge, la sienne seulement');
  b = await bc('DELETE', '/api/account', { authKey: reg.authKey }, ana); assert.equal(b.s, 200); assert.match(gone().at(-1), /\/v3\/aggregation\/users\/u-kalix-/); ok('banque : supprimer le compte efface l’utilisateur chez Bridge');
  d2.close();
}
{
  const d3 = await makeD1();
  const fenv = { DB: d3.DB };
  const fc = async (method, path, body, token, ip = '8.8.8.8') => {
    const res = await handleApi(new Request('https://x.test' + path, { method, headers: { 'content-type': 'application/json', 'cf-connecting-ip': ip, ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body ? JSON.stringify(body) : undefined }), fenv);
    return { s: res.status, j: await res.json() };
  };
  const [ana, bo, zed] = await Promise.all(['ana', 'bo', 'zed'].map(async (x, i) => (await fc('POST', '/api/register', { ...reg, email: x + '@exemple.fr' }, null, '8.0.0.' + i)).j.token));
  const keys = { pub: B('p'), priv: B('v'), wrapped: B('k'), blob: B('1') };
  let f = await fc('GET', '/api/family'); assert.equal(f.s, 401); ok('famille : refusée sans compte');
  const gid = (await fc('POST', '/api/family', keys, ana)).j.id;
  f = await fc('PUT', `/api/family/${gid}/data`, { version: 1, blob: B('2') }, bo); assert.equal(f.s, 404); ok('famille : un étranger ne voit pas le groupe');
  const inv = (await fc('POST', `/api/family/${gid}/invites`, { role: 'membre' }, ana)).j.token;
  f = await fc('POST', '/api/family/join', { token: inv, pub: B('q'), priv: B('s') }, bo); assert.equal(f.s, 201);
  f = await fc('POST', '/api/family/join', { token: inv, pub: B('q'), priv: B('s') }, zed); assert.equal(f.s, 404); ok('famille : invitation à usage unique');
  f = await fc('GET', '/api/family', null, bo); assert.equal(f.j.groups[0].blob, null); const boId = f.j.me; ok('famille : rien à lire avant que l’admin donne la clé');
  f = await fc('PUT', `/api/family/${gid}/members/${boId}`, { wrapped: B('m') }, bo); assert.equal(f.s, 403);
  await fc('PUT', `/api/family/${gid}/members/${boId}`, { wrapped: B('m') }, ana);
  f = await fc('PUT', `/api/family/${gid}/data`, { version: 1, blob: B('2') }, bo); assert.equal(f.j.version, 2);
  f = await fc('PUT', `/api/family/${gid}/data`, { version: 1, blob: B('3') }, ana); assert.equal(f.s, 409); ok('famille : écriture partagée sans écrasement');
  f = await fc('POST', `/api/family/${gid}/invites`, { role: 'membre' }, bo); assert.equal(f.s, 403); f = await fc('DELETE', `/api/family/${gid}`, null, bo); assert.equal(f.s, 403); ok('famille : seul l’admin invite ou dissout');
  const inv2 = (await fc('POST', `/api/family/${gid}/invites`, { role: 'lecteur' }, ana)).j.token;
  await fc('POST', '/api/family/join', { token: inv2, pub: B('y'), priv: B('u') }, zed);
  const zedId = (await fc('GET', '/api/family', null, zed)).j.me;
  await fc('PUT', `/api/family/${gid}/members/${zedId}`, { wrapped: B('n') }, ana);
  f = await fc('PUT', `/api/family/${gid}/data`, { version: 2, blob: B('3') }, zed); assert.equal(f.s, 403); ok('famille : le rôle lecture ne modifie rien');
  const anaId = (await fc('GET', '/api/family', null, ana)).j.me;
  f = await fc('POST', `/api/family/${gid}/rotate`, { remove: boId, version: 2, blob: B('4'), keys: { [anaId]: B('K') } }, ana); assert.equal(f.s, 400); ok('famille : retrait refusé si un membre restant n’a pas la nouvelle clé');
  f = await fc('POST', `/api/family/${gid}/rotate`, { remove: boId, version: 2, blob: B('4'), keys: { [anaId]: B('K'), [zedId]: B('Z') } }, ana); assert.equal(f.s, 200);
  f = await fc('GET', '/api/family', null, bo); assert.equal(f.j.groups.length, 0); f = await fc('GET', '/api/family', null, zed); assert.equal(f.j.groups[0].wrapped, B('Z')); ok('famille : membre retiré coupé, nouvelle clé pour les autres');
  await fc('DELETE', '/api/account', { authKey: reg.authKey }, ana);
  for (const t of ['family_groups', 'family_members', 'family_invites']) assert.equal((await d3.query('select count(*) c from ' + t))[0].c, 0); ok('famille : supprimer le compte de l’admin efface le groupe');
  d3.close();
}
{
  const d4 = await makeD1();
  const cenv = { DB: d4.DB };
  const res = await handleApi(new Request('https://x.test/api/register', { method: 'POST', headers: { 'content-type': 'application/json' }, body: JSON.stringify(reg) }), cenv);
  assert.equal(res.status, 201);
  const count = async () => (await d4.query('select count(*) c from sessions'))[0].c;
  await cleanup(cenv); assert.equal(await count(), 1);
  await cleanup(cenv, Date.now() + 40 * 24 * 3600e3); assert.equal(await count(), 0); ok('entretien : les sessions expirées sont effacées, pas les autres');
  d4.close();
}
{
  const d5 = await makeD1();
  const uenv = { DB: d5.DB };
  const send = (counts, ip) => handleApi(new Request('https://x.test/api/usage', { method: 'POST', headers: { 'content-type': 'application/json', 'cf-connecting-ip': ip }, body: JSON.stringify({ counts }) }), uenv);
  assert.equal((await send({ 'ecran:Budget': 2, 'plateforme:web': 1 }, '2.2.2.2')).status, 201);
  assert.equal((await send({ 'ecran:Budget': 3 }, '3.3.3.3')).status, 201);
  assert.equal((await d5.query("select n from usage_counts where key='ecran:Budget'"))[0].n, 5); ok('usage : compteurs additionnés sans compte');
  for (const bad of [{}, { 'solde:1200': 1 }, { 'ecran:Budget': -1 }, { 'ecran:a@b.fr': 1 }]) assert.equal((await send(bad, '4.4.4.4')).status, 400); ok('usage : clés ou nombres inattendus refusés');
  d5.close();
}
console.log('\nTOUS LES ESSAIS RÉUSSIS :', n);

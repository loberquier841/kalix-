// KALIX Web — API de comptes (Cloudflare Worker + D1). Même origine que l'application : pas de CORS, pas de cookies.
// Chiffrement de bout en bout : le client dérive deux clés du mot de passe (authKey, encKey). Le serveur ne reçoit que
// authKey (vérifiée par un second hachage), des clés enveloppées et un blob chiffré. Il ne peut pas lire les données.
import { handleBank, bankReady, forgetBank } from './bank.js';
import { handleFamily, forgetFamily } from './family.js';
import { sendMail } from './mail.js';
import { lock, unlock, emailIndex } from './vaultkeys.js';

const enc = new TextEncoder();
const MAX_BLOB = 1_500_000;            // D1 : ligne ≤ 2 Mo
const SESSION_MS = 30 * 24 * 3600e3;
const MAX_FAILS = 6, WINDOW_MS = 15 * 60e3;
const b64re = /^[A-Za-z0-9+/_-]+={0,2}$/;

const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });
const err = (status, code) => json({ error: code }, status);
const b64 = (u8) => btoa(String.fromCharCode(...u8));
const unb64 = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
const rand = (n) => crypto.getRandomValues(new Uint8Array(n));
const now = () => Date.now();

async function pbkdf2(secret, saltB64, iter = 100000) {
  const k = await crypto.subtle.importKey('raw', enc.encode(secret), 'PBKDF2', false, ['deriveBits']);
  return b64(new Uint8Array(await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt: unb64(saltB64), iterations: iter }, k, 256)));
}
async function sha256(s) { return b64(new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode(s)))); }
function safeEq(a, b) { if (a.length !== b.length) return false; let r = 0; for (let i = 0; i < a.length; i++) r |= a.charCodeAt(i) ^ b.charCodeAt(i); return r === 0; }
const okB64 = (s, max = 4096) => typeof s === 'string' && s.length > 0 && s.length <= max && b64re.test(s);
const CODE_MS = 10 * 60e3;
const norm = (t) => t.toLowerCase().normalize('NFD').replace(/[^a-z0-9]+/g, ' ').trim();
const okEmail = (e) => typeof e === 'string' && e.length <= 254 && /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(e);

async function pepper(env) {
  const r = await env.DB.prepare("SELECT v FROM meta WHERE k='pepper'").first();
  if (r) return r.v;
  const v = b64(rand(32));
  await env.DB.prepare("INSERT OR IGNORE INTO meta(k,v) VALUES('pepper',?)").bind(v).run();
  return (await env.DB.prepare("SELECT v FROM meta WHERE k='pepper'").first()).v;
}
// Sel factice stable pour un e-mail inconnu : ne révèle pas l'existence d'un compte.
async function fakeSalt(env, email) { return b64(new Uint8Array(await crypto.subtle.digest('SHA-256', enc.encode((await pepper(env)) + '|' + email))).slice(0, 16)); }

async function limited(env, key) {
  const since = now() - WINDOW_MS;
  await env.DB.prepare('DELETE FROM attempts WHERE at < ?').bind(since).run();
  const r = await env.DB.prepare('SELECT COUNT(*) c FROM attempts WHERE k=? AND at>=?').bind(key, since).first();
  return r.c >= MAX_FAILS;
}
const fail = (env, key) => env.DB.prepare('INSERT INTO attempts(k,at) VALUES(?,?)').bind(key, now()).run();

// Avec DATA_KEY, l'adresse n'est pas dans `users`. Les anciens comptes en clair restent trouvés.
async function findUser(env, email) {
  if (env.DATA_KEY) {
    const u = await env.DB.prepare('SELECT * FROM users WHERE email=?').bind(await emailIndex(env.DATA_KEY, email)).first();
    if (u) return u;
  }
  return email.startsWith('h:') ? null : env.DB.prepare('SELECT * FROM users WHERE email=?').bind(email).first();
}
async function emailOf(env, userId) {
  const u = await env.DB.prepare('SELECT email FROM users WHERE id=?').bind(userId).first();
  if (!u.email.startsWith('h:')) return u.email;
  const c = await env.DB.prepare('SELECT email_enc FROM contacts WHERE user_id=?').bind(userId).first();
  return unlock(env.DATA_KEY, 'contact', userId, c.email_enc);
}
async function newCode(env, kind, mailKind, userId, email) {
  const code = String(crypto.getRandomValues(new Uint32Array(1))[0] % 1000000).padStart(6, '0');
  const sent = await sendMail(env, mailKind, userId, email, { code });
  if (sent === 'ok') await env.DB.prepare('INSERT OR REPLACE INTO codes(user_id,code_hash,expires_at,tries) VALUES(?,?,?,0)')
    .bind(userId, await sha256(kind + userId + code), now() + CODE_MS).run();
  return sent;
}
// Un code de vérification ne peut pas servir de code de réinitialisation, et inversement.
async function checkCode(env, kind, userId, code) {
  const c = await env.DB.prepare('SELECT code_hash,expires_at,tries FROM codes WHERE user_id=?').bind(userId).first();
  if (!c || c.expires_at < now() || c.tries >= 5) return 'code_expire';
  if (safeEq(await sha256(kind + userId + String(code || '').trim()), c.code_hash)) return null;
  await env.DB.prepare('UPDATE codes SET tries=tries+1 WHERE user_id=?').bind(userId).run();
  return 'code_invalide';
}

// Plus aucun appareil connecté : on indique comment récupérer ses données (adresse prouvée seulement).
async function noDevice(env, userId, origin) {
  const left = await env.DB.prepare('SELECT COUNT(*) c FROM sessions WHERE user_id=? AND expires_at>=?').bind(userId, now()).first();
  if (left.c) return;
  const u = await env.DB.prepare('SELECT verified FROM users WHERE id=?').bind(userId).first();
  if (u && u.verified) await sendMail(env, 'no_device', userId, await emailOf(env, userId), { link: origin + '/recuperer.html' });
}

async function auth(request, env) {
  const h = request.headers.get('authorization') || '';
  if (!h.startsWith('Bearer ') || h.length > 200) return null;
  const th = await sha256(h.slice(7));
  const s = await env.DB.prepare('SELECT id,user_id,expires_at FROM sessions WHERE token_hash=?').bind(th).first();
  if (!s || s.expires_at < now()) return null;
  await env.DB.prepare('UPDATE sessions SET last_seen=? WHERE id=?').bind(now(), s.id).run();
  return s;
}
async function newSession(env, userId, label) {
  const token = b64(rand(32)).replace(/[+/=]/g, 'x'), id = b64(rand(9)).replace(/[+/=]/g, 'x');
  await env.DB.prepare('INSERT INTO sessions(id,user_id,token_hash,label,created_at,last_seen,expires_at) VALUES(?,?,?,?,?,?,?)')
    .bind(id, userId, await sha256(token), String(label || '').slice(0, 60), now(), now(), now() + SESSION_MS).run();
  return { token, sessionId: id };
}

export async function handleApi(request, env) {
  if (new URL(request.url).pathname === '/api/status') {            // l'app vérifie d'avance que les comptes sont installés
    let ready = false;
    if (env.DB) { try { await env.DB.prepare('SELECT 1 FROM users LIMIT 1').first(); ready = true; } catch { ready = false; } }
    return json({ comptes: true, base: !!env.DB, tables: ready, reinit: !!env.ESCROW_KEY, banque: bankReady(env) });
  }
  if (!env.DB) return err(503, 'compte_indisponible');
  const url = new URL(request.url), path = url.pathname, m = request.method;
  let body = {};
  if (m === 'POST' || m === 'PUT' || m === 'DELETE') {
    if (!(request.headers.get('content-type') || '').includes('application/json')) return err(415, 'json_requis');
    const raw = await request.text();
    if (raw.length > MAX_BLOB * 1.4) return err(413, 'trop_gros');
    try { body = JSON.parse(raw || '{}'); } catch { return err(400, 'json_invalide'); }
    if (!body || typeof body !== 'object' || Array.isArray(body)) return err(400, 'json_invalide');
  }
  const ip = request.headers.get('cf-connecting-ip') || 'local';

  if (path === '/api/kdf' && m === 'POST') {                       // sel public pour dériver les clés côté client
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email)) return err(400, 'email_invalide');
    const u = await findUser(env, email);
    return json(u ? { salt: u.kdf_salt, iter: u.kdf_iter } : { salt: await fakeSalt(env, email), iter: 600000 });
  }

  if (path === '/api/register' && m === 'POST') {
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email)) return err(400, 'email_invalide');
    if (!okB64(body.salt, 64) || !okB64(body.authKey, 128) || !okB64(body.wrappedKey) || !okB64(body.recoveryAuth, 128) || !okB64(body.wrappedKeyRecovery)) return err(400, 'champs_invalides');
    if (body.age16 !== true) return err(400, 'age_requis');          // déclaration, pas une preuve d'âge
    const iter = Number(body.iter);
    if (!Number.isInteger(iter) || iter < 200000 || iter > 5000000) return err(400, 'iterations_invalides');
    if (await limited(env, 'reg:' + ip)) return err(429, 'trop_de_tentatives');
    await fail(env, 'reg:' + ip);                                    // limite aussi les créations en rafale
    const id = b64(rand(12)).replace(/[+/=]/g, 'x'), aSalt = b64(rand(16)), rSalt = b64(rand(16));
    if (await findUser(env, email)) return err(409, 'compte_existant');
    const stored = env.DATA_KEY ? await emailIndex(env.DATA_KEY, email) : email;
    try {
      await env.DB.prepare('INSERT INTO users(id,email,kdf_salt,kdf_iter,auth_salt,auth_hash,wrapped_key,recovery_salt,recovery_hash,wrapped_key_recovery,created_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)')
        .bind(id, stored, body.salt, iter, aSalt, await pbkdf2(body.authKey, aSalt), body.wrappedKey, rSalt, await pbkdf2(body.recoveryAuth, rSalt), body.wrappedKeyRecovery, now()).run();
    } catch { return err(409, 'compte_existant'); }
    if (env.DATA_KEY) await env.DB.prepare('INSERT INTO contacts(user_id,email_enc) VALUES(?,?)').bind(id, await lock(env.DATA_KEY, 'contact', id, email)).run();
    return json({ ok: true, ...(await newSession(env, id, body.label)) }, 201);
  }

  if (path === '/api/login' && m === 'POST') {
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email) || !okB64(body.authKey, 128)) return err(400, 'champs_invalides');
    const key = 'login:' + email + ':' + ip;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    const u = await findUser(env, email);
    const good = u ? safeEq(await pbkdf2(body.authKey, u.auth_salt), u.auth_hash) : (await pbkdf2(body.authKey, b64(rand(16))), false);
    if (!good) { await fail(env, key); return err(401, 'identifiants_invalides'); }
    return json({ ok: true, wrappedKey: u.wrapped_key, ...(await newSession(env, u.id, body.label)) });
  }

  if (path === '/api/recover/start' && m === 'POST') {            // prouve la clé de secours, renvoie la clé enveloppée de secours
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email) || !okB64(body.recoveryAuth, 128)) return err(400, 'champs_invalides');
    const key = 'rec:' + email + ':' + ip;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    const u = await findUser(env, email);
    if (!u || !safeEq(await pbkdf2(body.recoveryAuth, u.recovery_salt), u.recovery_hash)) { await fail(env, key); return err(401, 'identifiants_invalides'); }
    return json({ wrappedKeyRecovery: u.wrapped_key_recovery, salt: u.kdf_salt, iter: u.kdf_iter });
  }
  if (path === '/api/recover/finish' && m === 'POST') {           // nouveau mot de passe ; toutes les sessions sont révoquées
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email) || !okB64(body.recoveryAuth, 128) || !okB64(body.newAuthKey, 128) || !okB64(body.newWrappedKey) || !okB64(body.newSalt, 64)) return err(400, 'champs_invalides');
    const iter = Number(body.newIter); if (!Number.isInteger(iter) || iter < 200000 || iter > 5000000) return err(400, 'iterations_invalides');
    const key = 'rec:' + email + ':' + ip;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    const u = await findUser(env, email);
    if (!u || !safeEq(await pbkdf2(body.recoveryAuth, u.recovery_salt), u.recovery_hash)) { await fail(env, key); return err(401, 'identifiants_invalides'); }
    const aSalt = b64(rand(16));
    await env.DB.batch([
      env.DB.prepare('UPDATE users SET kdf_salt=?,kdf_iter=?,auth_salt=?,auth_hash=?,wrapped_key=? WHERE id=?').bind(body.newSalt, iter, aSalt, await pbkdf2(body.newAuthKey, aSalt), body.newWrappedKey, u.id),
      env.DB.prepare('DELETE FROM sessions WHERE user_id=?').bind(u.id)]);
    await sendMail(env, 'reset', u.id, email);
    return json({ ok: true });
  }

  if (path === '/api/feedback' && m === 'POST') {                 // anonyme : aucun compte, aucune adresse conservée
    const tag = String(body.tag || ''), text = String(body.text || '').trim();
    if (!['bug', 'idee', 'question'].includes(tag) || !text || text.length > 2000) return err(400, 'champs_invalides');
    const key = 'fb:' + await sha256(ip + (await pepper(env)));
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    await fail(env, key);
    await env.DB.prepare('INSERT INTO feedback(tag,text,created_at) VALUES(?,?,?)').bind(tag, text, now()).run();
    return json({ ok: true }, 201);
  }

  // Statistiques d'usage, envoyées seulement sur demande : des compteurs additionnés par jour, sans compte ni adresse.
  if (path === '/api/usage' && m === 'POST') {
    const counts = body.counts;
    if (!counts || typeof counts !== 'object' || Array.isArray(counts)) return err(400, 'champs_invalides');
    const rows = Object.entries(counts);
    if (!rows.length || rows.length > 60 || !rows.every(([k, n]) => /^(ecran|module|plateforme):[\p{L}\p{N} ()_.'’-]{1,40}$/u.test(k) && Number.isInteger(n) && n > 0 && n <= 1000)) return err(400, 'champs_invalides');
    const key = 'us:' + await sha256(ip + (await pepper(env)));
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    await fail(env, key);
    const day = new Date().toISOString().slice(0, 10);
    for (const [k, n] of rows) await env.DB.prepare('INSERT INTO usage_counts(day,key,n) VALUES(?,?,?) ON CONFLICT(day,key) DO UPDATE SET n=n+excluded.n').bind(day, k, n).run();
    return json({ ok: true }, 201);
  }

  // ---- mot de passe oublié par e-mail : seulement pour les comptes qui l'ont activé
  if (path.startsWith('/api/reset/') && m === 'POST') {
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email)) return err(400, 'email_invalide');
    if (!env.ESCROW_KEY) return err(503, 'reinit_indisponible');
    const key = 'reset:' + email + ':' + ip;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    const u = await findUser(env, email);
    const esc = u && await env.DB.prepare('SELECT blob FROM escrow WHERE user_id=?').bind(u.id).first();
    if (path === '/api/reset/start') {                              // réponse identique, compte ou pas
      await fail(env, key);
      if (esc) await newCode(env, 'reset:', 'reset', u.id, email);
      return json({ ok: true });
    }
    const bad = esc ? await checkCode(env, 'reset:', u.id, body.code) : 'code_expire';
    if (bad) { await fail(env, key); return err(401, bad); }
    if (path === '/api/reset/open') return json({ dataKey: await unlock(env.ESCROW_KEY, 'escrow', u.id, esc.blob) });
    if (path === '/api/reset/finish') {
      if (!okB64(body.newAuthKey, 128) || !okB64(body.newWrappedKey) || !okB64(body.newSalt, 64)) return err(400, 'champs_invalides');
      const iter = Number(body.newIter); if (!Number.isInteger(iter) || iter < 200000 || iter > 5000000) return err(400, 'iterations_invalides');
      const aSalt = b64(rand(16));
      await env.DB.batch([
        env.DB.prepare('UPDATE users SET kdf_salt=?,kdf_iter=?,auth_salt=?,auth_hash=?,wrapped_key=? WHERE id=?').bind(body.newSalt, iter, aSalt, await pbkdf2(body.newAuthKey, aSalt), body.newWrappedKey, u.id),
        env.DB.prepare('DELETE FROM sessions WHERE user_id=?').bind(u.id),
        env.DB.prepare('DELETE FROM codes WHERE user_id=?').bind(u.id)]);
      await sendMail(env, 'reset', u.id, email);
      return json({ ok: true });
    }
    return err(404, 'introuvable');
  }

  // ---- routes authentifiées
  const s = await auth(request, env);
  if (!s) return err(401, 'non_connecte');

  if (path.startsWith('/api/bank/')) return handleBank(env, s.user_id, url, m);
  if (path === '/api/family' || path.startsWith('/api/family/')) return handleFamily(env, s.user_id, path, m, body, emailOf);
  if (path === '/api/logout' && m === 'POST') { await env.DB.prepare('DELETE FROM sessions WHERE id=?').bind(s.id).run(); await noDevice(env, s.user_id, url.origin); return json({ ok: true }); }
  if (path === '/api/sessions' && m === 'GET') {
    const r = await env.DB.prepare('SELECT id,label,created_at,last_seen FROM sessions WHERE user_id=? ORDER BY last_seen DESC').bind(s.user_id).all();
    return json({ current: s.id, sessions: r.results });
  }
  if (path.startsWith('/api/sessions/') && m === 'DELETE') {
    await env.DB.prepare('DELETE FROM sessions WHERE id=? AND user_id=?').bind(path.slice(14), s.user_id).run(); await noDevice(env, s.user_id, url.origin); return json({ ok: true });
  }
  if (path === '/api/sync' && m === 'GET') {
    const v = await env.DB.prepare('SELECT version,blob,updated_at FROM vault WHERE user_id=?').bind(s.user_id).first();
    return json(v ? { version: v.version, blob: v.blob, updatedAt: v.updated_at } : { version: 0, blob: null, updatedAt: null });
  }
  if (path === '/api/sync' && m === 'PUT') {                       // concurrence optimiste : jamais d'écrasement silencieux
    if (!okB64(body.blob, MAX_BLOB * 1.4)) return err(400, 'blob_invalide');
    if (body.blob.length > MAX_BLOB) return err(413, 'trop_gros');
    const base = Number(body.baseVersion);
    if (!Number.isInteger(base) || base < 0) return err(400, 'version_invalide');
    const cur = await env.DB.prepare('SELECT version FROM vault WHERE user_id=?').bind(s.user_id).first();
    const curV = cur ? cur.version : 0;
    if (curV !== base) return json({ error: 'conflit', version: curV }, 409);
    if (cur) {
      const r = await env.DB.prepare('UPDATE vault SET version=?,blob=?,updated_at=? WHERE user_id=? AND version=?').bind(curV + 1, body.blob, now(), s.user_id, curV).run();
      if (!r.meta.changes) return json({ error: 'conflit' }, 409);
    } else {
      try { await env.DB.prepare('INSERT INTO vault(user_id,version,blob,updated_at) VALUES(?,?,?,?)').bind(s.user_id, 1, body.blob, now()).run(); } catch { return json({ error: 'conflit' }, 409); }
    }
    return json({ ok: true, version: curV + 1 });
  }
  if (path === '/api/account' && m === 'DELETE') {                // suppression définitive, confirmée par le mot de passe
    if (!okB64(body.authKey, 128)) return err(400, 'champs_invalides');
    const u = await env.DB.prepare('SELECT auth_salt,auth_hash FROM users WHERE id=?').bind(s.user_id).first();
    const key = 'del:' + s.user_id;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    if (!u || !safeEq(await pbkdf2(body.authKey, u.auth_salt), u.auth_hash)) { await fail(env, key); return err(401, 'identifiants_invalides'); }
    await forgetFamily(env, s.user_id);
    await forgetBank(env, s.user_id);
    await env.DB.batch([env.DB.prepare('DELETE FROM vault WHERE user_id=?').bind(s.user_id), env.DB.prepare('DELETE FROM sessions WHERE user_id=?').bind(s.user_id), env.DB.prepare('DELETE FROM codes WHERE user_id=?').bind(s.user_id), env.DB.prepare('DELETE FROM escrow WHERE user_id=?').bind(s.user_id), env.DB.prepare('DELETE FROM contacts WHERE user_id=?').bind(s.user_id), env.DB.prepare('DELETE FROM users WHERE id=?').bind(s.user_id)]);
    return json({ ok: true });
  }
  if (path === '/api/me' && m === 'GET') {
    const u = await env.DB.prepare('SELECT created_at,verified,role,premium FROM users WHERE id=?').bind(s.user_id).first();
    const esc = await env.DB.prepare('SELECT COUNT(*) c FROM escrow WHERE user_id=?').bind(s.user_id).first();
    const mail = !!(env.RESEND_API_KEY && env.MAIL_FROM);
    return json({ ...u, email: await emailOf(env, s.user_id), mail, escrow: esc.c > 0, escrowAvailable: mail && !!env.ESCROW_KEY });
  }
  if (path === '/api/escrow' && m === 'PUT') {                    // demandé explicitement, adresse prouvée
    if (!env.ESCROW_KEY) return err(503, 'reinit_indisponible');
    if (!okB64(body.dataKey, 64)) return err(400, 'champs_invalides');
    const u = await env.DB.prepare('SELECT verified FROM users WHERE id=?').bind(s.user_id).first();
    if (!u.verified) return err(403, 'adresse_non_verifiee');
    await env.DB.prepare('INSERT OR REPLACE INTO escrow(user_id,blob) VALUES(?,?)').bind(s.user_id, await lock(env.ESCROW_KEY, 'escrow', s.user_id, body.dataKey)).run();
    return json({ ok: true });
  }
  if (path === '/api/escrow' && m === 'DELETE') {
    await env.DB.prepare('DELETE FROM escrow WHERE user_id=?').bind(s.user_id).run(); return json({ ok: true });
  }
  if (path === '/api/email/send-code' && m === 'POST') {
    const u = await env.DB.prepare('SELECT verified FROM users WHERE id=?').bind(s.user_id).first();
    if (u.verified) return json({ ok: true });
    const sent = await newCode(env, 'verify:', 'verification', s.user_id, await emailOf(env, s.user_id));
    if (sent === 'indisponible') return err(503, 'mail_indisponible');
    if (sent === 'trop_tot') return err(429, 'trop_de_tentatives');
    if (sent !== 'ok') return err(502, 'mail_echec');
    return json({ ok: true });
  }
  if (path === '/api/email/verify' && m === 'POST') {
    const bad = await checkCode(env, 'verify:', s.user_id, body.code);
    if (bad) return err(bad === 'code_invalide' ? 401 : 400, bad);
    // Le rôle créateur n'est donné qu'à l'adresse déclarée sur le serveur, et seulement une fois prouvée.
    const admin = env.ADMIN_EMAIL && (await emailOf(env, s.user_id)) === String(env.ADMIN_EMAIL).trim().toLowerCase();
    await env.DB.batch([
      env.DB.prepare('UPDATE users SET verified=1, role=? WHERE id=?').bind(admin ? 'admin' : 'user', s.user_id),
      env.DB.prepare('DELETE FROM codes WHERE user_id=?').bind(s.user_id)]);
    return json({ ok: true, role: admin ? 'admin' : 'user' });
  }
  if (path.startsWith('/api/admin/')) {
    const me = await env.DB.prepare('SELECT role FROM users WHERE id=?').bind(s.user_id).first();
    if (!me || me.role !== 'admin') return err(403, 'interdit');
    if (path === '/api/admin/stats' && m === 'GET') {             // des nombres, jamais d'adresses ni de données
      const n = async (sql, ...a) => (await env.DB.prepare(sql).bind(...a).first()).c;
      return json({
        comptes: await n('SELECT COUNT(*) c FROM users'),
        verifies: await n('SELECT COUNT(*) c FROM users WHERE verified=1'),
        premium: await n('SELECT COUNT(*) c FROM users WHERE premium=1'),
        appareils: await n('SELECT COUNT(*) c FROM sessions WHERE expires_at>=?', now()),
        avis: await n('SELECT COUNT(*) c FROM feedback'),
        nouveaux_7_jours: await n('SELECT COUNT(*) c FROM users WHERE created_at>=?', now() - 7 * 86400e3),
        nouveaux_30_jours: await n('SELECT COUNT(*) c FROM users WHERE created_at>=?', now() - 30 * 86400e3),
      });
    }
    if (path === '/api/admin/usage' && m === 'GET') {             // trente derniers jours, les plus fréquents d'abord
      const since = new Date(now() - 30 * 86400e3).toISOString().slice(0, 10);
      const r = await env.DB.prepare('SELECT key, SUM(n) n FROM usage_counts WHERE day>=? GROUP BY key ORDER BY n DESC LIMIT 100').bind(since).all();
      return json({ items: r.results });
    }
    if (path === '/api/admin/feedback' && m === 'GET') {          // avis identiques regroupés, les plus fréquents d'abord
      const r = await env.DB.prepare('SELECT tag,text,created_at FROM feedback ORDER BY created_at DESC LIMIT 500').all();
      const groups = new Map();
      for (const f of r.results) {
        const k = f.tag + '|' + norm(f.text), g = groups.get(k);
        if (g) g.count++; else groups.set(k, { tag: f.tag, text: f.text, count: 1, last: f.created_at });
      }
      return json({ items: [...groups.values()].sort((a, b) => b.count - a.count || b.last - a.last) });
    }
    if (path === '/api/admin/premium' && m === 'PUT') {
      const target = await findUser(env, String(body.email || '').trim().toLowerCase());
      if (!target) return err(404, 'introuvable');
      const r = await env.DB.prepare('UPDATE users SET premium=? WHERE id=?').bind(body.premium ? 1 : 0, target.id).run();
      return r.meta.changes ? json({ ok: true }) : err(404, 'introuvable');
    }
  }
  return err(404, 'introuvable');
}

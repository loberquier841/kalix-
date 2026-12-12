// KALIX Web — API de comptes (Cloudflare Worker + D1). Même origine que l'application : pas de CORS, pas de cookies.
// Chiffrement de bout en bout : le client dérive deux clés du mot de passe (authKey, encKey). Le serveur ne reçoit que
// authKey (vérifiée par un second hachage), des clés enveloppées et un blob chiffré. Il ne peut pas lire les données.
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
    return json({ comptes: true, base: !!env.DB, tables: ready });
  }
  if (!env.DB) return err(503, 'compte_indisponible');
  const url = new URL(request.url), path = url.pathname, m = request.method;
  let body = {};
  if (m === 'POST' || m === 'PUT' || m === 'DELETE') {
    if (!(request.headers.get('content-type') || '').includes('application/json')) return err(415, 'json_requis');
    const raw = await request.text();
    if (raw.length > MAX_BLOB * 1.4) return err(413, 'trop_gros');
    try { body = JSON.parse(raw || '{}'); } catch { return err(400, 'json_invalide'); }
  }
  const ip = request.headers.get('cf-connecting-ip') || 'local';

  if (path === '/api/kdf' && m === 'POST') {                       // sel public pour dériver les clés côté client
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email)) return err(400, 'email_invalide');
    const u = await env.DB.prepare('SELECT kdf_salt,kdf_iter FROM users WHERE email=?').bind(email).first();
    return json(u ? { salt: u.kdf_salt, iter: u.kdf_iter } : { salt: await fakeSalt(env, email), iter: 600000 });
  }

  if (path === '/api/register' && m === 'POST') {
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email)) return err(400, 'email_invalide');
    if (!okB64(body.salt, 64) || !okB64(body.authKey, 128) || !okB64(body.wrappedKey) || !okB64(body.recoveryAuth, 128) || !okB64(body.wrappedKeyRecovery)) return err(400, 'champs_invalides');
    const iter = Number(body.iter);
    if (!Number.isInteger(iter) || iter < 200000 || iter > 5000000) return err(400, 'iterations_invalides');
    if (await limited(env, 'reg:' + ip)) return err(429, 'trop_de_tentatives');
    await fail(env, 'reg:' + ip);                                    // limite aussi les créations en rafale
    const id = b64(rand(12)).replace(/[+/=]/g, 'x'), aSalt = b64(rand(16)), rSalt = b64(rand(16));
    try {
      await env.DB.prepare('INSERT INTO users(id,email,kdf_salt,kdf_iter,auth_salt,auth_hash,wrapped_key,recovery_salt,recovery_hash,wrapped_key_recovery,created_at) VALUES(?,?,?,?,?,?,?,?,?,?,?)')
        .bind(id, email, body.salt, iter, aSalt, await pbkdf2(body.authKey, aSalt), body.wrappedKey, rSalt, await pbkdf2(body.recoveryAuth, rSalt), body.wrappedKeyRecovery, now()).run();
    } catch { return err(409, 'compte_existant'); }
    return json({ ok: true, ...(await newSession(env, id, body.label)) }, 201);
  }

  if (path === '/api/login' && m === 'POST') {
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email) || !okB64(body.authKey, 128)) return err(400, 'champs_invalides');
    const key = 'login:' + email + ':' + ip;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    const u = await env.DB.prepare('SELECT * FROM users WHERE email=?').bind(email).first();
    const good = u ? safeEq(await pbkdf2(body.authKey, u.auth_salt), u.auth_hash) : (await pbkdf2(body.authKey, b64(rand(16))), false);
    if (!good) { await fail(env, key); return err(401, 'identifiants_invalides'); }
    return json({ ok: true, wrappedKey: u.wrapped_key, ...(await newSession(env, u.id, body.label)) });
  }

  if (path === '/api/recover/start' && m === 'POST') {            // prouve la clé de secours, renvoie la clé enveloppée de secours
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email) || !okB64(body.recoveryAuth, 128)) return err(400, 'champs_invalides');
    const key = 'rec:' + email + ':' + ip;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    const u = await env.DB.prepare('SELECT * FROM users WHERE email=?').bind(email).first();
    if (!u || !safeEq(await pbkdf2(body.recoveryAuth, u.recovery_salt), u.recovery_hash)) { await fail(env, key); return err(401, 'identifiants_invalides'); }
    return json({ wrappedKeyRecovery: u.wrapped_key_recovery, salt: u.kdf_salt, iter: u.kdf_iter });
  }
  if (path === '/api/recover/finish' && m === 'POST') {           // nouveau mot de passe ; toutes les sessions sont révoquées
    const email = String(body.email || '').trim().toLowerCase();
    if (!okEmail(email) || !okB64(body.recoveryAuth, 128) || !okB64(body.newAuthKey, 128) || !okB64(body.newWrappedKey) || !okB64(body.newSalt, 64)) return err(400, 'champs_invalides');
    const iter = Number(body.newIter); if (!Number.isInteger(iter) || iter < 200000 || iter > 5000000) return err(400, 'iterations_invalides');
    const key = 'rec:' + email + ':' + ip;
    if (await limited(env, key)) return err(429, 'trop_de_tentatives');
    const u = await env.DB.prepare('SELECT * FROM users WHERE email=?').bind(email).first();
    if (!u || !safeEq(await pbkdf2(body.recoveryAuth, u.recovery_salt), u.recovery_hash)) { await fail(env, key); return err(401, 'identifiants_invalides'); }
    const aSalt = b64(rand(16));
    await env.DB.batch([
      env.DB.prepare('UPDATE users SET kdf_salt=?,kdf_iter=?,auth_salt=?,auth_hash=?,wrapped_key=? WHERE id=?').bind(body.newSalt, iter, aSalt, await pbkdf2(body.newAuthKey, aSalt), body.newWrappedKey, u.id),
      env.DB.prepare('DELETE FROM sessions WHERE user_id=?').bind(u.id)]);
    return json({ ok: true });
  }

  // ---- routes authentifiées
  const s = await auth(request, env);
  if (!s) return err(401, 'non_connecte');

  if (path === '/api/logout' && m === 'POST') { await env.DB.prepare('DELETE FROM sessions WHERE id=?').bind(s.id).run(); return json({ ok: true }); }
  if (path === '/api/sessions' && m === 'GET') {
    const r = await env.DB.prepare('SELECT id,label,created_at,last_seen FROM sessions WHERE user_id=? ORDER BY last_seen DESC').bind(s.user_id).all();
    return json({ current: s.id, sessions: r.results });
  }
  if (path.startsWith('/api/sessions/') && m === 'DELETE') {
    await env.DB.prepare('DELETE FROM sessions WHERE id=? AND user_id=?').bind(decodeURIComponent(path.slice(14)), s.user_id).run(); return json({ ok: true });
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
    if (!u || !safeEq(await pbkdf2(body.authKey, u.auth_salt), u.auth_hash)) return err(401, 'identifiants_invalides');
    await env.DB.batch([env.DB.prepare('DELETE FROM vault WHERE user_id=?').bind(s.user_id), env.DB.prepare('DELETE FROM sessions WHERE user_id=?').bind(s.user_id), env.DB.prepare('DELETE FROM users WHERE id=?').bind(s.user_id)]);
    return json({ ok: true });
  }
  if (path === '/api/me' && m === 'GET') { const u = await env.DB.prepare('SELECT email,created_at FROM users WHERE id=?').bind(s.user_id).first(); return json(u); }
  return err(404, 'introuvable');
}

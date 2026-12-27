// Partage famille. Les droits sont vérifiés ici ; le contenu reste illisible pour le serveur.
const ROLES = ['membre', 'enfant', 'lecteur'];
const MAX_BLOB = 400_000, MAX_MEMBERS = 12, INVITE_MS = 7 * 24 * 3600e3;
const b64re = /^[A-Za-z0-9+/_-]+={0,2}$/;
const ok = (s, max = 512) => typeof s === 'string' && s.length > 0 && s.length <= max && b64re.test(s);
const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json; charset=utf-8', 'cache-control': 'no-store' } });
const err = (status, code) => json({ error: code }, status);
const rand = (n) => btoa(String.fromCharCode(...crypto.getRandomValues(new Uint8Array(n)))).replace(/[+/=]/g, 'x');
const sha = async (s) => btoa(String.fromCharCode(...new Uint8Array(await crypto.subtle.digest('SHA-256', new TextEncoder().encode(s)))));

const member = (env, g, u) => env.DB.prepare('SELECT * FROM family_members WHERE group_id=? AND user_id=?').bind(g, u).first();
const members = async (env, g) => (await env.DB.prepare('SELECT user_id,role,pub,wrapped,proof FROM family_members WHERE group_id=? ORDER BY joined_at').bind(g).all()).results;

export async function handleFamily(env, userId, path, method, body, emailOf) {
  const db = env.DB;
  if (path === '/api/family' && method === 'GET') {
    const mine = (await db.prepare('SELECT g.id,g.version,g.blob,m.role,m.priv,m.wrapped FROM family_members m JOIN family_groups g ON g.id=m.group_id WHERE m.user_id=? ORDER BY m.joined_at').bind(userId).all()).results;
    const groups = [];
    for (const g of mine) {
      const list = [];
      for (const m of await members(env, g.id)) list.push({ userId: m.user_id, role: m.role, pub: m.pub, ready: !!m.wrapped, proof: m.proof, email: await emailOf(env, m.user_id) });
      // Sans clé, pas de contenu.
      groups.push({ id: g.id, role: g.role, version: g.version, blob: g.wrapped ? g.blob : null, wrapped: g.wrapped, priv: g.priv, members: list });
    }
    return json({ me: userId, groups });
  }
  if (path === '/api/family' && method === 'POST') {
    if (!ok(body.pub) || !ok(body.priv) || !ok(body.wrapped) || !ok(body.blob, MAX_BLOB)) return err(400, 'champs_invalides');
    const c = await db.prepare('SELECT COUNT(*) c FROM family_members WHERE user_id=?').bind(userId).first();
    if (c.c >= 5) return err(429, 'trop_de_groupes');
    const id = rand(9);
    await db.batch([
      db.prepare('INSERT INTO family_groups(id,version,blob,created_at) VALUES(?,1,?,?)').bind(id, body.blob, Date.now()),
      db.prepare("INSERT INTO family_members(group_id,user_id,role,pub,priv,wrapped,joined_at) VALUES(?,?,'admin',?,?,?,?)").bind(id, userId, body.pub, body.priv, body.wrapped, Date.now()),
    ]);
    return json({ id }, 201);
  }
  if (path === '/api/family/join' && method === 'POST') {
    if (!ok(body.token, 64) || !ok(body.pub) || !ok(body.priv) || (body.proof != null && !ok(body.proof, 128))) return err(400, 'champs_invalides');
    const h = await sha(body.token);
    const inv = await db.prepare('SELECT * FROM family_invites WHERE token_hash=? AND expires_at>?').bind(h, Date.now()).first();
    if (!inv) return err(404, 'invitation_invalide');
    if (await member(env, inv.group_id, userId)) return err(409, 'deja_membre');
    if ((await members(env, inv.group_id)).length >= MAX_MEMBERS) return err(429, 'groupe_complet');
    // Usage unique : effacée avant l'ajout.
    const used = await db.prepare('DELETE FROM family_invites WHERE token_hash=?').bind(h).run();
    if (!used.meta.changes) return err(404, 'invitation_invalide');
    await db.prepare('INSERT INTO family_members(group_id,user_id,role,pub,priv,wrapped,proof,joined_at) VALUES(?,?,?,?,?,NULL,?,?)').bind(inv.group_id, userId, inv.role, body.pub, body.priv, body.proof ?? null, Date.now()).run();
    return json({ id: inv.group_id }, 201);
  }

  const [, , , id, action, target] = path.split('/');
  const me = id && await member(env, id, userId);
  if (!me) return err(404, 'introuvable');
  const admin = me.role === 'admin';

  if (action === 'invites' && method === 'POST') {
    if (!admin) return err(403, 'interdit');
    if (!ROLES.includes(body.role)) return err(400, 'role_invalide');
    const token = rand(12);
    await db.prepare('INSERT INTO family_invites(token_hash,group_id,role,expires_at) VALUES(?,?,?,?)').bind(await sha(token), id, body.role, Date.now() + INVITE_MS).run();
    return json({ token }, 201);
  }
  if (action === 'data' && method === 'PUT') {
    if (me.role === 'lecteur' || !me.wrapped) return err(403, 'interdit');
    if (!ok(body.blob, MAX_BLOB)) return err(400, 'blob_invalide');
    const r = await db.prepare('UPDATE family_groups SET version=version+1,blob=? WHERE id=? AND version=?').bind(body.blob, id, Number(body.version)).run();
    return r.meta.changes ? json({ ok: true, version: Number(body.version) + 1 }) : err(409, 'conflit');
  }
  if (action === 'members' && target && method === 'PUT') {          // donner la clé à un nouveau membre
    if (!admin) return err(403, 'interdit');
    if (!ok(body.wrapped)) return err(400, 'champs_invalides');
    const r = await db.prepare('UPDATE family_members SET wrapped=? WHERE group_id=? AND user_id=?').bind(body.wrapped, id, target).run();
    return r.meta.changes ? json({ ok: true }) : err(404, 'introuvable');
  }
  // Retrait : nouvelle clé pour ceux qui restent, contenu rechiffré, en une fois.
  if (action === 'rotate' && method === 'POST') {
    if (!admin) return err(403, 'interdit');
    if (body.remove === userId || !await member(env, id, String(body.remove))) return err(400, 'membre_invalide');
    const keys = body.keys && typeof body.keys === 'object' ? body.keys : {};
    const kept = (await members(env, id)).filter((m) => m.user_id !== body.remove && m.wrapped).map((m) => m.user_id).sort();
    if (JSON.stringify(Object.keys(keys).sort()) !== JSON.stringify(kept) || !Object.values(keys).every((k) => ok(k)) || !ok(body.blob, MAX_BLOB)) return err(400, 'champs_invalides');
    const g = await db.prepare('SELECT version FROM family_groups WHERE id=?').bind(id).first();
    if (g.version !== Number(body.version)) return err(409, 'conflit');
    await db.batch([
      db.prepare('UPDATE family_groups SET version=version+1,blob=? WHERE id=?').bind(body.blob, id),
      db.prepare('DELETE FROM family_members WHERE group_id=? AND user_id=?').bind(id, body.remove),
      db.prepare('DELETE FROM family_invites WHERE group_id=?').bind(id),
      ...kept.map((u) => db.prepare('UPDATE family_members SET wrapped=? WHERE group_id=? AND user_id=?').bind(keys[u], id, u)),
    ]);
    return json({ ok: true });
  }
  if (action === 'leave' && method === 'POST') {
    if (admin) return err(400, 'admin_doit_dissoudre');
    await db.prepare('DELETE FROM family_members WHERE group_id=? AND user_id=?').bind(id, userId).run();
    return json({ ok: true });
  }
  if (!action && method === 'DELETE') {
    if (!admin) return err(403, 'interdit');
    await dissolve(db, id);
    return json({ ok: true });
  }
  return err(404, 'introuvable');
}

const dissolve = (db, id) => db.batch(['family_members', 'family_invites'].map((t) => db.prepare(`DELETE FROM ${t} WHERE group_id=?`).bind(id)).concat(db.prepare('DELETE FROM family_groups WHERE id=?').bind(id)));

/** Suppression de compte : ses groupes d'admin sont dissous, les autres quittés. */
export async function forgetFamily(env, userId) {
  const mine = (await env.DB.prepare('SELECT group_id,role FROM family_members WHERE user_id=?').bind(userId).all()).results;
  for (const m of mine) {
    if (m.role === 'admin') await dissolve(env.DB, m.group_id);
  }
  await env.DB.prepare('DELETE FROM family_members WHERE user_id=?').bind(userId).run();
}

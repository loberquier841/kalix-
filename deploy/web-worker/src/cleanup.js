// Entretien quotidien, sans intervention : ce qui est expiré est effacé.
export async function cleanup(env, now = Date.now()) {
  if (!env.DB) return;
  const run = async (sql, ...args) => { try { await env.DB.prepare(sql).bind(...args).run(); } catch (e) { console.log('entretien', e.message); } };
  await run('DELETE FROM sessions WHERE expires_at < ?', now);
  await run('DELETE FROM attempts WHERE at < ?', now - 24 * 3600e3);
  await run('DELETE FROM codes WHERE expires_at < ?', now);
  await run('DELETE FROM family_invites WHERE expires_at < ?', now);
}

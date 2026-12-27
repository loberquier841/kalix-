// Seul point d'envoi d'e-mails. Vers les utilisateurs : trois motifs, pas un de plus
// (cahier jour 9). Le quatrième, « quota » (cahier jour 15), ne part que vers l'administrateur.
// Sans RESEND_API_KEY, rien n'est envoyé.
const MINUTE = 60e3, HOUR = 3600e3, DAY = 24 * HOUR;
export const MAIL_KINDS = {
  verification: (d) => ({ subject: 'KALIX : ton code de vérification', text: `Ton code : ${d.code}\nIl expire dans 10 minutes. Si tu n'as rien demandé, ignore ce message.` }),
  reset: (d) => d.code
    ? { subject: 'KALIX : code de réinitialisation', text: `Ton code : ${d.code}\nIl permet de changer le mot de passe et expire dans 10 minutes. Si tu n'as rien demandé, ignore ce message.` }
    : { subject: 'KALIX : mot de passe changé', text: `Le mot de passe de ton compte KALIX vient d'être changé. Si ce n'est pas toi, change-le avec ta clé de secours.` },
  quota: (d) => ({ subject: 'KALIX : quota d\'e-mails bientôt atteint', text: `${d.used} e-mails envoyés ${d.period}, sur ${d.max} gratuits.` }),
  no_device: (d) => ({ subject: 'KALIX : plus aucun appareil connecté', text: `Aucun appareil n'est plus connecté à ton compte KALIX.\n${d.link}` }),
};

async function count(env, k, since) {
  const r = await env.DB.prepare('SELECT COUNT(*) c FROM mail_log WHERE k=? AND at>=?').bind(k, since).first();
  return r.c;
}

/** Renvoie 'ok', 'indisponible', 'trop_tot' ou 'echec'. `who` est un identifiant de compte, jamais l'adresse. */
export async function sendMail(env, kind, who, to, data = {}) {
  if (!MAIL_KINDS[kind]) throw new Error('motif e-mail interdit : ' + kind);
  if (!env.RESEND_API_KEY || !env.MAIL_FROM) return 'indisponible';
  const t = Date.now();
  await env.DB.prepare('DELETE FROM mail_log WHERE at < ?').bind(t - DAY).run();
  // Une minute entre deux messages de même nature ; cinq par heure et par compte, tous motifs confondus.
  const same = who + ':' + kind + (data.code ? ':code' : '');
  if (await count(env, same, t - MINUTE) >= 1 || await count(env, who, t - HOUR) >= 5 || await count(env, '*', t - DAY) >= 95) return 'trop_tot';
  for (const k of [same, who, '*']) await env.DB.prepare('INSERT INTO mail_log(k,at) VALUES(?,?)').bind(k, t).run();
  const result = await post(env, to, MAIL_KINDS[kind](data));
  await watchQuota(env, t);
  return result;
}

async function post(env, to, message) {
  const send = env.MAIL_FETCH || fetch;
  try {
    const r = await send('https://api.resend.com/emails', {
      method: 'POST',
      headers: { authorization: 'Bearer ' + env.RESEND_API_KEY, 'content-type': 'application/json' },
      body: JSON.stringify({ from: env.MAIL_FROM, to: [to], ...message }),
    });
    return r.ok ? 'ok' : 'echec';
  } catch { return 'echec'; }
}

// Paliers gratuits de Resend : 100 par jour, 3000 par mois. Une alerte à 80 %.
export const DAY_ALERT = 76, MONTH_ALERT = 2400;

async function watchQuota(env, t) {
  const month = 'mails:' + new Date(t).toISOString().slice(0, 7);
  await env.DB.prepare("INSERT INTO meta(k,v) VALUES(?,'1') ON CONFLICT(k) DO UPDATE SET v=CAST(v AS INTEGER)+1").bind(month).run();
  if (!env.ADMIN_EMAIL) return;
  const sent = Number((await env.DB.prepare('SELECT v FROM meta WHERE k=?').bind(month).first()).v);
  const today = await count(env, '*', t - DAY);
  if (sent === MONTH_ALERT) await post(env, env.ADMIN_EMAIL, MAIL_KINDS.quota({ used: sent, max: 3000, period: 'ce mois-ci' }));
  else if (today === DAY_ALERT) await post(env, env.ADMIN_EMAIL, MAIL_KINDS.quota({ used: today, max: 100, period: 'sur 24 heures' }));
}

/* Banque : relais vers Bridge (bridgeapi.io), même contrat que connector/bin/server_bridge.dart.
   Sans état : chaque compte KALIX correspond à un utilisateur Bridge « kalix-<id> », donc personne ne peut lire
   les comptes d'un autre. Aucune opération bancaire n'est conservée sur le serveur. Les identifiants Bridge sont
   des secrets du Worker (BRIDGE_CLIENT_ID, BRIDGE_CLIENT_SECRET), jamais envoyés à l'application. */
const BASE = 'https://api.bridgeapi.io';
const VERSION = '2025-01-15';

const json = (o, status = 200) => new Response(JSON.stringify(o), { status, headers: { 'content-type': 'application/json' } });
const fail = (status, summary, detail) => json({ error: { status, summary, detail } }, status);
export const bankReady = (env) => !!(env.BRIDGE_CLIENT_ID && env.BRIDGE_CLIENT_SECRET);

class BridgeError extends Error { constructor(status) { super('bridge ' + status); this.status = status; } }

async function bridge(env, method, path, { token, body, allow, lang } = {}) {
  const headers = { 'Client-Id': env.BRIDGE_CLIENT_ID, 'Client-Secret': env.BRIDGE_CLIENT_SECRET, 'Bridge-Version': VERSION, Accept: 'application/json' };
  if (lang) headers['Accept-Language'] = lang;
  if (token) headers.Authorization = 'Bearer ' + token;
  if (body) headers['Content-Type'] = 'application/json';
  const r = await (env.BRIDGE_FETCH || fetch)(BASE + path, { method, headers, body: body ? JSON.stringify(body) : undefined });
  if (r.status === 204 || (allow && allow.includes(r.status))) return {};
  if (!r.ok) throw new BridgeError(r.status);
  return r.json();
}

async function list(env, token, path, lang) {
  const out = [];
  for (let page = 0; path && page < 50; page++) {
    const j = await bridge(env, 'GET', path, { token, lang });
    out.push(...(j.resources || []));
    const next = j.pagination && j.pagination.next_uri;
    // Seule la même origine est suivie : le jeton ne part pas ailleurs.
    path = next && new URL(next, BASE).origin === BASE ? new URL(next, BASE).pathname + new URL(next, BASE).search : null;
  }
  return out;
}

export const cents = (v) => Math.round(Number(v) * 100);
const text = (v) => (typeof v === 'string' && v.trim() ? v.trim() : null);

export function details(a) {
  return { id: String(a.id), currency: text(a.currency_code), iban: text(a.iban), name: text(a.name), displayName: text(a.name), ownerName: null, product: text(a.type), status: a.data_access === 'disabled' ? 'disabled' : null };
}
export function balances(a) {
  const make = (balanceType, v) => (v === null || v === undefined ? null : { balanceType, amount: cents(v), currency: text(a.currency_code), referenceDate: null });
  return { balances: [make('interimBooked', a.balance), make('interimAvailable', a.instant_balance)].filter(Boolean) };
}
export function transactions(rows) {
  const out = [], seen = new Set();
  for (const t of rows) {
    if (t.deleted === true) continue;
    const date = text(t.booking_date) || text(t.date) || text(t.value_date);
    const label = text(t.clean_description) || text(t.provider_description) || '';
    const amount = cents(t.amount);
    const id = t.id === undefined || t.id === null ? `${date}|${amount}|${label}` : String(t.id);
    if (seen.has(id)) continue;
    seen.add(id);
    out.push({ id, transactionId: id, amount, currency: text(t.currency_code), bookingDate: date, valueDate: text(t.value_date), label, bookingStatus: t.future === true ? 'pending' : 'booked', fingerprint: id });
  }
  return { transactions: out };
}

// États Bridge sans action à demander : à jour, en cours, solde seul modifié.
const HEALTHY = [0, -2, -3, 1009];
const externalId = (userId) => 'kalix-' + String(userId).replace(/[^A-Za-z0-9_-]/g, '').slice(0, 100);

/** Efface chez Bridge tout ce qui concerne ce compte KALIX. Au mieux : jamais bloquant. */
export async function forgetBank(env, userId) {
  if (!bankReady(env)) return;
  try {
    const t = await bridge(env, 'POST', '/v3/aggregation/authorization/token', { body: { external_user_id: externalId(userId) } });
    if (t.user && t.user.uuid) await bridge(env, 'DELETE', '/v3/aggregation/users/' + encodeURIComponent(t.user.uuid), { allow: [404] });
  } catch { /* aucun utilisateur Bridge, ou service injoignable */ }
}

export async function handleBank(env, userId, url, method) {
  if (!bankReady(env)) return fail(503, 'banque_non_activee', 'La connexion bancaire n’est pas encore activée.');
  const seg = url.pathname.split('/').filter(Boolean).slice(2); // après api/bank
  const ext = externalId(userId);
  const userToken = async () => (await bridge(env, 'POST', '/v3/aggregation/authorization/token', { body: { external_user_id: ext } })).access_token;
  try {
    if (method === 'GET' && seg[0] === 'health') return json({ status: 'ok' });
    if (method === 'GET' && seg[0] === 'institutions') return json({ country: 'FR', institutions: [] });
    if (method === 'POST' && seg.length === 1 && seg[0] === 'sessions') {
      await bridge(env, 'POST', '/v3/aggregation/users', { body: { external_user_id: ext }, allow: [409] });
      const token = await userToken();
      // Adresse factice : Bridge en exige une, la vraie adresse de la personne n'est pas transmise.
      const body = { user_email: env.BRIDGE_USER_EMAIL || `${ext}@example.invalid`, account_types: 'all' };
      if (env.BRIDGE_REDIRECT_URL) body.callback_url = env.BRIDGE_REDIRECT_URL;
      const s = await bridge(env, 'POST', '/v3/aggregation/connect-sessions', { token, body });
      if (!text(s.url) || !s.url.startsWith('https://')) return fail(502, 'reponse_invalide', 'Le service bancaire a mal répondu.');
      const id = `${ext}.${crypto.randomUUID().slice(0, 8)}`;
      return json({ sessionId: id, requisitionId: id, link: s.url, status: 'created' }, 201);
    }
    if (seg.length === 2 && seg[0] === 'sessions') {
      if (decodeURIComponent(seg[1]).split('.')[0] !== ext) return fail(404, 'introuvable', 'Connexion inconnue.');
      if (method === 'DELETE') {
        const wanted = (url.searchParams.get('accounts') || '').split(',').filter((v) => /^\d+$/.test(v));
        if (wanted.length) {
          const token = await userToken();
          const rows = await list(env, token, '/v3/aggregation/accounts');
          const items = new Set(rows.filter((a) => wanted.includes(String(a.id)) && /^\d+$/.test(String(a.item_id))).map((a) => String(a.item_id)));
          for (const item of items) await bridge(env, 'DELETE', '/v3/aggregation/items/' + item, { token, allow: [404] });
        }
        return json({ deleted: true });
      }
      const token = await userToken();
      const accounts = await list(env, token, '/v3/aggregation/accounts');
      let items = [];
      try { items = await list(env, token, '/v3/aggregation/items', 'fr'); } catch { /* l'état est un complément */ }
      const bad = items.find((i) => typeof i.status === 'number' && !HEALTHY.includes(i.status));
      return json({ sessionId: decodeURIComponent(seg[1]), requisitionId: decodeURIComponent(seg[1]), status: accounts.length ? 'linked' : 'pending', accounts: accounts.map((a) => String(a.id)), problem: bad ? text(bad.status_code_description) || 'Ta banque demande une action sur la connexion.' : null });
    }
    if (method === 'GET' && seg.length === 3 && seg[0] === 'accounts') {
      const [, accountId, what] = seg;
      if (!/^\d+$/.test(accountId)) return fail(404, 'introuvable', 'Compte inconnu.');
      const token = await userToken();
      const account = (await list(env, token, '/v3/aggregation/accounts')).find((a) => String(a.id) === accountId);
      if (!account) return fail(404, 'introuvable', 'Compte inconnu.');
      if (what === 'details') return json(details(account));
      if (what === 'balances') return json(balances(account));
      if (what === 'transactions') {
        const q = new URLSearchParams({ account_id: accountId });
        for (const [from, to] of [['date_from', 'min_date'], ['date_to', 'max_date']]) {
          const v = url.searchParams.get(from);
          if (v && /^\d{4}-\d\d-\d\d$/.test(v)) q.set(to, v);
        }
        return json(transactions(await list(env, token, '/v3/aggregation/transactions?' + q)));
      }
    }
    return fail(404, 'introuvable', 'Adresse inconnue.');
  } catch (e) {
    return fail(502, 'banque_indisponible', 'Le service bancaire ne répond pas. Réessaie plus tard.');
  }
}

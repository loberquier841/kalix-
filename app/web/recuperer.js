'use strict';
// Même chiffrement que lib/services/kalix_cloud_service.dart.
const te = new TextEncoder(), td = new TextDecoder();
const $ = (id) => document.getElementById(id);
const say = (t) => { $('message').textContent = t; };
const b64 = (u8) => btoa(String.fromCharCode(...u8));
const unb64 = (s) => Uint8Array.from(atob(s.replace(/-/g, '+').replace(/_/g, '/')), (c) => c.charCodeAt(0));
let token = null, authKey = null, backup = null;

async function api(method, path, body) {
  const r = await fetch(path, { method, headers: { 'content-type': 'application/json', ...(token ? { authorization: 'Bearer ' + token } : {}) }, body: body ? JSON.stringify(body) : undefined });
  const j = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(j.error === 'identifiants_invalides' ? 'E-mail ou mot de passe incorrect.' : j.error === 'trop_de_tentatives' ? 'Trop de tentatives. Réessaie dans 15 minutes.' : 'Le serveur ne répond pas comme prévu (' + r.status + ').');
  return j;
}

async function derive(password, salt, iter) {
  if (!(iter >= 200000 && iter <= 5000000)) throw new Error('Paramètres de chiffrement refusés.');
  const base = await crypto.subtle.importKey('raw', te.encode(password), 'PBKDF2', false, ['deriveBits']);
  const master = await crypto.subtle.deriveBits({ name: 'PBKDF2', hash: 'SHA-256', salt, iterations: iter }, base, 256);
  const hk = await crypto.subtle.importKey('raw', master, 'HKDF', false, ['deriveBits']);
  const sub = async (info) => new Uint8Array(await crypto.subtle.deriveBits({ name: 'HKDF', hash: 'SHA-256', salt: new Uint8Array(0), info: te.encode(info) }, hk, 256));
  return { auth: b64(await sub('kalix-auth-v1')), enc: await sub('kalix-enc-v1') };
}

async function open(keyBytes, sealed) {
  const all = unb64(sealed);
  const key = await crypto.subtle.importKey('raw', keyBytes, 'AES-GCM', false, ['decrypt']);
  return new Uint8Array(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: all.slice(0, 12) }, key, all.slice(12)));
}

function save(name, text, type) {
  const a = document.createElement('a');
  a.href = URL.createObjectURL(new Blob([text], { type }));
  a.download = name;
  a.click();
  URL.revokeObjectURL(a.href);
}

// Une cellule qui commence par = + - @ serait lue comme une formule par un tableur.
const cell = (v) => { let s = String(v ?? ''); if (/^[=+\-@\t\r]/.test(s) && !/^-?\d+([.,]\d+)?$/.test(s)) s = "'" + s; return '"' + s.replace(/"/g, '""') + '"'; };

$('entrer').addEventListener('click', async () => {
  try {
    say('Connexion…');
    const email = $('email').value.trim().toLowerCase();
    const kdf = await api('POST', '/api/kdf', { email });
    const keys = await derive($('mdp').value, unb64(kdf.salt), kdf.iter);
    const session = await api('POST', '/api/login', { email, authKey: keys.auth, label: 'Page de récupération' });
    token = session.token; authKey = keys.auth;
    const dataKey = await open(keys.enc, session.wrappedKey);
    const remote = await api('GET', '/api/sync');
    backup = remote.blob ? td.decode(await open(dataKey, remote.blob)) : null;
    $('mdp').value = '';
    $('connexion').hidden = true; $('compte').hidden = false;
    $('json').hidden = $('csv').hidden = backup === null;
    say(backup === null ? 'Le compte ne contient aucune sauvegarde.' : 'Données déchiffrées sur cet appareil.');
  } catch (e) { say(e.message || 'Déchiffrement impossible.'); }
});

$('json').addEventListener('click', () => save('kalix-sauvegarde.json', backup, 'application/json'));
$('csv').addEventListener('click', () => {
  const doc = JSON.parse(backup), rows = (doc.data || doc).transactions || [];
  const head = ['date', 'type', 'amount', 'category', 'description', 'accountId'];
  save('kalix-operations.csv', [head.join(';'), ...rows.map((t) => head.map((k) => cell(t[k])).join(';'))].join('\n'), 'text/csv');
});
$('supprimer').addEventListener('click', async () => {
  if ($('confirmation').value.trim() !== 'SUPPRIMER') return say('Tape SUPPRIMER pour confirmer.');
  try {
    await api('DELETE', '/api/account', { authKey });
    token = authKey = backup = null;
    $('compte').hidden = true;
    say('Compte supprimé.');
  } catch (e) { say(e.message); }
});

// Secrets du serveur (jamais dans la base) :
// DATA_KEY  : les adresses sont rangées à part, chiffrées ; `users` ne garde qu'une empreinte.
// ESCROW_KEY: protège la clé de données des personnes qui ont demandé la réinitialisation par e-mail.
const enc = new TextEncoder(), dec = new TextDecoder();
const b64 = (u8) => btoa(String.fromCharCode(...u8));
const unb64 = (s) => Uint8Array.from(atob(s), (c) => c.charCodeAt(0));

async function aesKey(secret, label) {
  const raw = await crypto.subtle.digest('SHA-256', enc.encode(label + '|' + secret));
  return crypto.subtle.importKey('raw', raw, 'AES-GCM', false, ['encrypt', 'decrypt']);
}
/** `owner` est authentifié avec le bloc : il ne peut pas être recollé sur un autre compte. */
export async function lock(secret, label, owner, text) {
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const out = new Uint8Array(await crypto.subtle.encrypt({ name: 'AES-GCM', iv, additionalData: enc.encode(owner) }, await aesKey(secret, label), enc.encode(text)));
  return b64(new Uint8Array([...iv, ...out]));
}
export async function unlock(secret, label, owner, blob) {
  const u = unb64(blob);
  return dec.decode(await crypto.subtle.decrypt({ name: 'AES-GCM', iv: u.slice(0, 12), additionalData: enc.encode(owner) }, await aesKey(secret, label), u.slice(12)));
}
export async function emailIndex(secret, email) {
  const k = await crypto.subtle.importKey('raw', enc.encode(secret), { name: 'HMAC', hash: 'SHA-256' }, false, ['sign']);
  return 'h:' + b64(new Uint8Array(await crypto.subtle.sign('HMAC', k, enc.encode(email))));
}

// Vérifications statiques de dist/ : liens, ancres, marque, ids, images, boutons, jetons.
// Usage : node tests/verify.mjs   (après node build.mjs)
import { readdirSync, readFileSync, existsSync, statSync } from 'node:fs';
import { join, dirname, resolve, extname } from 'node:path';
import { fileURLToPath } from 'node:url';

const DIST = resolve(fileURLToPath(new URL('../dist', import.meta.url)));
const errors = [];
const warn = [];
const err = (f, m) => errors.push(`${f} — ${m}`);

const walk = (d) => readdirSync(d).flatMap((n) => { const p = join(d, n); return statSync(p).isDirectory() ? walk(p) : [p]; });
const files = walk(DIST);
const htmls = files.filter((f) => f.endsWith('.html'));
if (!htmls.length) { console.error('dist/ vide : lancez node build.mjs'); process.exit(1); }

const rel = (f) => f.slice(DIST.length + 1);
const LANGS = ['fr', 'en', 'de', 'nl', 'es', 'pt', 'it', 'pl', 'ru'];
const langOf = (name) => { const m = name.match(/^(en|de|nl|es|pt|it|pl|ru)\//); return m ? m[1] : 'fr'; };
// Mots français très courants : leur présence en nombre dans une page traduite signale un segment oublié.
const FR_WORDS = /(?<![\p{L}])(les|une|est|pour|avec|vos|votre|sont|aucun|aucune|être|dans le|dans la)(?![\p{L}])/giu;
const idsOf = {};
const read = (f) => readFileSync(f, 'utf8');

// Ids par page (dont ceux créés dynamiquement par les scripts de page : ignorés pour les ancres de la même page)
for (const f of htmls) idsOf[rel(f)] = new Set([...read(f).matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]));

// Marque interdite côté public
const BANNED = [/TEN[ΛA]\b/u, /\bTENA\b/i, /\bNOVA\b/, /Λ/u];
const scanFiles = files.filter((f) => ['.html', '.css', '.js', '.json', '.svg', '.txt', '.xml'].includes(extname(f)) || /_headers|_redirects/.test(f));
for (const f of scanFiles) {
  const t = read(f);
  for (const re of BANNED) {
    const m = t.match(re);
    if (m) { const i = t.indexOf(m[0]); err(rel(f), `marque interdite « ${m[0]} » : …${t.slice(Math.max(0, i - 30), i + 30).replace(/\s+/g, ' ')}…`); break; }
  }
  if (/\{\{|\}\}/.test(t) && extname(f) === '.html') err(rel(f), 'jeton {{…}} non résolu');
  if (/undefined|\[object Object\]|NaN/.test(t) && extname(f) === '.html') warn.push(`${rel(f)} — « undefined/NaN/[object Object] » présent dans le HTML`);
}

for (const f of htmls) {
  const name = rel(f);
  const html = read(f);

  const lg = langOf(name);
  if (!new RegExp(`<html lang="${lg}"`).test(html)) err(name, `lang="${lg}" absent`);
  if (lg !== 'fr') {
    if (!/<body[^>]*data-root="\.\.\/"/.test(html)) err(name, 'body[data-root="../"] attendu sur une page traduite');
    const dj = html.match(/<script type="application\/json" id="kalix-i18n">([\s\S]*?)<\/script>/);
    if (!dj) err(name, 'dictionnaire JS (kalix-i18n) absent');
    else { try { const o = JSON.parse(dj[1]); if (!o || !Object.keys(o).length) err(name, 'dictionnaire JS vide'); } catch (e) { err(name, 'dictionnaire JS : JSON invalide'); } }
    const text = html.replace(/<(script|style|svg)[\s\S]*?<\/\1>/g, ' ').replace(/<[^>]+>/g, ' ');
    const fr = (text.match(FR_WORDS) || []);
    if (fr.length > 3) warn.push(`${name} — ${fr.length} mots français courants dans une page ${lg} (${[...new Set(fr.map((x) => x.toLowerCase()))].slice(0, 6).join(', ')})`);
  }
  if (!/<title>[^<]{5,}<\/title>/.test(html)) err(name, 'title manquant');
  if (!/<meta name="description" content="[^"]{20,}"/.test(html)) err(name, 'meta description manquante');
  if ((html.match(/<h1[\s>]/g) || []).length !== 1) err(name, `un seul <h1> attendu (trouvé ${(html.match(/<h1[\s>]/g) || []).length})`);
  if (/<script(?![^>]*\bsrc=)(?![^>]*application\/(?:ld\+)?json)[^>]*>/.test(html)) err(name, 'script inline interdit par la CSP');
  if (/\son[a-z]+="/.test(html)) err(name, 'gestionnaire d’événement inline (onclick…) interdit par la CSP');

  // ids dupliqués
  const ids = [...html.matchAll(/\sid="([^"]+)"/g)].map((m) => m[1]);
  const dup = ids.filter((x, i) => ids.indexOf(x) !== i);
  if (dup.length) err(name, `ids dupliqués : ${[...new Set(dup)].join(', ')}`);

  // images : alt obligatoire
  for (const m of html.matchAll(/<img\b[^>]*>/g)) if (!/\balt="/.test(m[0])) err(name, `<img> sans alt : ${m[0].slice(0, 80)}`);

  // boutons : type ou rôle clair, jamais vides
  for (const m of html.matchAll(/<button\b([^>]*)>([\s\S]*?)<\/button>/g)) {
    const txt = m[2].replace(/<svg[\s\S]*?<\/svg>/g, '').replace(/<[^>]+>/g, '').trim();
    if (!txt && !/aria-label="[^"]+"/.test(m[1])) err(name, `bouton sans nom accessible : <button${m[1].slice(0, 80)}>`);
    if (!/\btype="/.test(m[1])) err(name, `bouton sans type : <button${m[1].slice(0, 80)}>`);
  }

  // liens
  for (const m of html.matchAll(/<a\b([^>]*)>/g)) {
    const attrs = m[1];
    const h = (attrs.match(/\bhref="([^"]*)"/) || [])[1];
    if (h === undefined) { err(name, `<a> sans href : <a${attrs.slice(0, 80)}>`); continue; }
    if (h === '' || h === '#') { err(name, `lien mort href="${h}"`); continue; }
    if (/^(mailto:|tel:)/.test(h)) continue;
    if (/^https?:\/\//.test(h)) {
      if (!/rel="[^"]*noopener/.test(attrs) && /target="_blank"/.test(attrs)) err(name, `lien externe sans rel=noopener : ${h}`);
      continue;
    }
    if (/target="_blank"/.test(attrs) && !/rel="[^"]*noopener/.test(attrs)) err(name, `target=_blank sans noopener : ${h}`);
    const [pathPart, anchor] = h.split('#');
    const target = pathPart ? resolve(dirname(f), pathPart) : f;
    if (!existsSync(target) || !statSync(target).isFile()) { err(name, `lien cassé → ${h}`); continue; }
    if (anchor && target.endsWith('.html') && anchor !== '' && !anchor.startsWith('/')) {
      const set = idsOf[rel(target)];
      if (set && !set.has(anchor) && !(target === f && /data-dynamic-ids/.test(html))) err(name, `ancre introuvable → ${h}`);
    }
  }

  // ressources locales (css, js, img)
  for (const m of html.matchAll(/\b(?:src|href)="([^"#?]+\.(?:css|js|png|svg|json|webmanifest))(?:\?[^"]*)?"/g)) {
    if (/^https?:/.test(m[1])) continue;
    if (!existsSync(resolve(dirname(f), m[1]))) err(name, `ressource introuvable → ${m[1]}`);
  }

  // aria-labelledby / aria-controls pointent vers des ids existants (hors ids créés par JS)
  for (const m of html.matchAll(/aria-(?:labelledby|controls|describedby)="([^"]+)"/g))
    for (const id of m[1].split(/\s+/)) if (!idsOf[name].has(id)) warn.push(`${name} — aria référence l’id « ${id} » absent du HTML statique (OK s’il est créé par JS)`);
}

// fichiers attendus
for (const need of ['index.html', '404.html', '_headers', '_redirects', 'manifest.json', 'robots.txt', 'favicon.svg', 'assets/img/icon-192.png', 'assets/img/icon-512.png', 'assets/img/apple-touch-icon.png', 'assets/img/og-kalix.png'])
  if (!existsSync(join(DIST, need))) err(need, 'fichier attendu absent');

// Les pages du menu principal existent
for (const lg of LANGS) {
  const ip = lg === 'fr' ? 'index.html' : `${lg}/index.html`;
  if (!existsSync(join(DIST, ip))) { err(ip, 'page d’accueil absente'); continue; }
  const idx = read(join(DIST, ip));
  for (const need of ['decouvrir.html', 'fonctionnalites.html', 'ia-kalix.html', 'banque-kalix.html', 'confidentialite-securite.html', 'compatibilite.html', 'aide.html'])
    if (!idx.includes(`href="${need}"`)) err(ip, `entrée de menu absente → ${need}`);
  // sélecteur de langue : les 7 langues sont proposées
  for (const other of LANGS) if (other !== lg && !new RegExp(`hreflang="${other}"`).test(idx)) err(ip, `sélecteur de langue : ${other} absent`);
}

// Téléchargements : aucun lien vers un binaire inexistant ni faux bouton « Télécharger »
for (const f of htmls) {
  const html = read(f);
  for (const m of html.matchAll(/<a\b[^>]*href="([^"]+\.(?:apk|aab|dmg|pkg|exe|msi|zip|appimage|deb|ipa))"/gi))
    if (!existsSync(resolve(dirname(f), m[1]))) err(rel(f), `téléchargement annoncé mais fichier absent → ${m[1]}`);
}

// Compatibilité : 7 catégories
for (const lg of LANGS) {
  const cp = lg === 'fr' ? 'compatibilite.html' : `${lg}/compatibilite.html`;
  if (!existsSync(join(DIST, cp))) { err(cp, 'page absente'); continue; }
  const nDev = (read(join(DIST, cp)).match(/class="card device-card/g) || []).length;
  if (nDev < 7) err(cp, `7 appareils attendus, ${nDev} cartes trouvées`);
}

console.log(`Pages vérifiées : ${htmls.length} · fichiers : ${files.length}`);
if (warn.length) { console.log(`\nAvertissements (${warn.length}) :`); [...new Set(warn)].slice(0, 25).forEach((w) => console.log('  ⚠ ' + w)); }
if (errors.length) { console.error(`\n✘ ${errors.length} erreur(s) :`); errors.forEach((e) => console.error('  ✘ ' + e)); process.exit(1); }
console.log('✔ Aucune erreur (liens, ancres, marque, ids, images, boutons, CSP inline).');

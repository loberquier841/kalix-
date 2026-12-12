#!/usr/bin/env node
// Transforme les lots de traduction src/i18n/work/*.json en dictionnaires par langue.
// Chaque lot est un tableau de lignes : [indice, en, de, nl, es, pt, it]
// où « indice » renvoie à src/i18n/catalog.json (texte français d'origine) et
// « = » signifie « identique au français » (noms propres, termes techniques).
import { readFileSync, readdirSync, writeFileSync, mkdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..', 'src', 'i18n');
const LANGS = ['en', 'de', 'nl', 'es', 'pt', 'it'];
const catalog = JSON.parse(readFileSync(join(ROOT, 'catalog.json'), 'utf8'));
const out = Object.fromEntries(LANGS.map((l) => [l, {}]));
let rows = 0;
for (const f of readdirSync(join(ROOT, 'work')).filter((x) => x.endsWith('.json')).sort()) {
  const lot = JSON.parse(readFileSync(join(ROOT, 'work', f), 'utf8'));
  for (const r of lot) {
    const e = catalog[r[0]];
    if (!e) { console.error(`${f}: indice inconnu ${r[0]}`); process.exit(1); }
    if (r.length !== 7) { console.error(`${f}: ligne ${r[0]} : 6 langues attendues, ${r.length - 1} reçues`); process.exit(1); }
    LANGS.forEach((l, i) => { out[l][e.fr] = r[i + 1] === '=' ? e.fr : r[i + 1]; });
    rows++;
  }
}
for (const l of LANGS) {
  mkdirSync(join(ROOT, l), { recursive: true });
  writeFileSync(join(ROOT, l, 'dictionnaire.json'), JSON.stringify(out[l], null, 1) + '\n');
}
console.log(`${rows} lignes → ${LANGS.length} dictionnaires (${Object.keys(out.en).length} entrées chacun).`);

#!/usr/bin/env node
/* ============================================================================
   KALIX — génération du site statique.
   Aucune dépendance : Node 18+ uniquement.

     node build.mjs                    → dist/
     SITE_URL=https://… node build.mjs → active canonical, og:url, og:image et sitemap.xml

   Principe : src/pages/*.html contiennent le contenu propre à chaque page ;
   l'en-tête, le pied de page, les statuts, plateformes, fonctionnalités, FAQ et
   articles d'aide viennent de src/data/*.mjs, pour n'être écrits qu'une fois.
   ========================================================================== */
import { readFileSync, writeFileSync, mkdirSync, cpSync, rmSync, existsSync, readdirSync } from 'node:fs';
import { join, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';
import { site, STATUS, pages, headerCta, footerColumns, legacyRedirects } from './src/data/site.mjs';
import { platforms, webSupport } from './src/data/platforms.mjs';
import { featureCategories, siteTools, allFeatures } from './src/data/features.mjs';
import { faq, faqCategories } from './src/data/faq.mjs';
import { helpArticles, helpCategories } from './src/data/help.mjs';
import { icons, deviceArt } from './src/data/icons.mjs';
import { translateHtml, placeholdersOf } from './src/i18n/segment.mjs';

const ROOT = dirname(fileURLToPath(import.meta.url));
const SRC = join(ROOT, 'src');
const DIST = join(ROOT, 'dist');
const V = site.assetVersion;

/* ------------------------------------------------------------------ langues */
// Français à la racine ; chaque autre langue dans son dossier (/en/, /de/…).
const LANGS = [
  { code: 'fr', name: 'Français', locale: 'fr_FR', tag: 'fr-FR' },
  { code: 'en', name: 'English', locale: 'en_GB', tag: 'en-GB' },
  { code: 'de', name: 'Deutsch', locale: 'de_DE', tag: 'de-DE' },
  { code: 'nl', name: 'Nederlands', locale: 'nl_NL', tag: 'nl-NL' },
  { code: 'es', name: 'Español', locale: 'es_ES', tag: 'es-ES' },
  { code: 'pt', name: 'Português', locale: 'pt_PT', tag: 'pt-PT' },
  { code: 'it', name: 'Italiano', locale: 'it_IT', tag: 'it-IT' },
  { code: 'pl', name: 'Polski', locale: 'pl_PL', tag: 'pl-PL' },
  { code: 'ru', name: 'Русский', locale: 'ru_RU', tag: 'ru-RU' },
];
// Pages traduites. Les autres (laboratoire, formules, tutoriels,
// pages légales, journal, 404) restent en français : les liens y renvoient.
const TRANSLATED = new Set(['index', 'decouvrir', 'fonctionnalites', 'ia', 'banque', 'securite', 'compatibilite', 'telechargement', 'faq', 'aide', 'simulateur', 'mentions', 'confidentialite', 'laboratoire', 'tutoriels']);
const TRANSLATED_FILES = new Set([...TRANSLATED].map((k) => pages[k].file));
let L = LANGS[0];
const STRICT = process.env.I18N_STRICT === '1';
const CATALOG = process.env.I18N_CATALOG === '1';
const catalog = new Map();   // clé française → { pages:Set, words }
const missing = {};          // langue → Map(clé → pages)

function loadDict(code) {
  const dict = {};
  const add = (f) => Object.assign(dict, JSON.parse(readFileSync(f, 'utf8')));
  const shared = join(ROOT, 'src', 'i18n', '_shared.json');
  if (existsSync(shared)) add(shared);
  const dir = join(ROOT, 'src', 'i18n', code);
  if (existsSync(dir)) for (const f of readdirSync(dir).filter((x) => x.endsWith('.json')).sort()) {
    try { add(join(dir, f)); } catch (e) { fail(`Dictionnaire invalide ${code}/${f} : ${e.message}`); }
  }
  return dict;
}

const esc = (s) => String(s).replace(/[&<>"']/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]));
const errors = [];
const fail = (m) => errors.push(m);

/* ------------------------------------------------------------------ composants */
const icon = (name, cls = 'icon') => {
  if (!icons[name]) { fail(`Icône inconnue : ${name}`); return ''; }
  return `<svg class="${cls}" viewBox="0 0 24 24" aria-hidden="true" focusable="false">${icons[name]}</svg>`;
};
const badge = (key) => {
  const s = STATUS[key];
  if (!s) { fail(`Statut inconnu : ${key}`); return ''; }
  return `<span class="badge ${s.cls}">${s.label}</span>`;
};
const href = (key) => {
  if (!pages[key]) { fail(`Page inconnue dans {{href:${key}}}`); return '#'; }
  return pages[key].file;
};

function featureFiche(f) {
  const link = f.link ? `<p class="fiche-link"><a href="${href(f.link)}">${f.link === 'simulateur' ? 'Voir dans le simulateur' : 'En savoir plus'} →</a></p>` : '';
  return `<details class="fiche" id="f-${f.id}">
  <summary><span class="feature-icon" aria-hidden="true">${icon(f.icon)}</span><span class="fiche-head"><span class="fiche-name">${esc(f.name)} ${badge(f.status)}</span><span class="fiche-short">${esc(f.short)}</span></span></summary>
  <div class="fiche-body">
    <dl>
      <dt>Explication</dt><dd>${esc(f.detail)}</dd>
      <dt>Utilité</dt><dd>${esc(f.utility)}</dd>
      <dt>Exemple <span class="badge badge-fict">fictif</span></dt><dd>${esc(f.example)}</dd>
    </dl>${link}
  </div>
</details>`;
}

const renderers = {
  'platforms:cards': () => platforms.map((p) => `<article class="card device-card" id="p-${p.id}">
  <div class="device-art" aria-hidden="true">${deviceArt(p.id)}</div>
  <h3 style="margin:0">${esc(p.name)}</h3>
  <p class="small muted" style="margin:2px 0 8px">${esc(p.kind)}</p>
  <p style="margin:0 0 12px">${badge(p.status)}</p>
  <p>${esc(p.detail)}</p>
  <dl class="spec">
    <dt>Exigences connues</dt><dd>${esc(p.requirements)}</dd>
    <dt>Particularités</dt><dd><ul>${p.particularities.map((x) => `<li>${esc(x)}</li>`).join('')}</ul></dd>
    <dt>Téléchargement</dt><dd>${p.download ? `<a class="btn btn-primary btn-sm" href="${esc(p.download.url)}" download>Télécharger la version ${esc(p.download.version)}</a>` : '<span class="muted">Aucun fichier publié pour le moment.</span>'}</dd>
  </dl>
</article>`).join('\n'),

  'platforms:summary': () => `<div class="grid grid-4">${platforms.map((p) => `<a class="card card-link card-hover device-mini" href="${href('compatibilite')}#p-${p.id}"><span class="device-mini-art" aria-hidden="true">${deviceArt(p.id)}</span><span class="row-between"><strong>${esc(p.name)}</strong></span>${badge(p.status)}</a>`).join('')}</div>`,

  'platforms:download': () => platforms.map((p) => `<div class="card dl-card" id="d-${p.id}">
  <div class="row"><span class="feature-icon" aria-hidden="true">${icon(p.icon)}</span><h3 style="margin:0">${esc(p.name)}</h3></div>
  <p style="margin:6px 0 4px">${badge(p.status)}</p>
  <p class="small muted" style="margin:10px 0 12px">Version : ${p.download ? esc(p.download.version) : 'aucune publiée'} · Taille : ${p.download ? esc(p.download.size) : '—'} · Date : ${p.download ? esc(p.download.date) : '—'}</p>
  ${p.download ? `<a class="btn btn-primary" href="${esc(p.download.url)}" download>Télécharger</a><p class="small muted">Empreinte SHA-256 : <code>${esc(p.download.sha256 || 'non publiée')}</code></p>` : '<button type="button" class="btn" disabled aria-disabled="true">Pas encore disponible</button>'}
</div>`).join('\n'),

  'features:site': () => `<div class="grid grid-3">${siteTools.map((t) => `<a class="card card-link card-hover" href="${href(t.page)}"><span class="feature-icon" aria-hidden="true">${icon(t.icon)}</span><h3>${esc(t.name)} ${badge(t.status)}</h3><p class="muted">${esc(t.text)}</p></a>`).join('')}</div>`,

  'features:sections': () => featureCategories.map((c) => `<section class="section-tight" id="${c.id}" aria-labelledby="h-${c.id}">
  <div class="container">
    <div class="section-head"><span class="eyebrow">${esc(c.name)}</span><h2 id="h-${c.id}">${esc(c.intro)}</h2></div>
    <div class="fiches">${c.items.map(featureFiche).join('\n')}</div>
  </div>
</section>`).join('\n'),

  'features:toc': () => `<nav class="toc-inline" aria-label="Catégories de fonctionnalités"><ul>${featureCategories.map((c) => `<li><a href="#${c.id}">${icon(c.icon)}${esc(c.name)}</a></li>`).join('')}</ul></nav>`,

  'features:table': () => `<div class="table-wrap"><table class="table"><caption class="visually-hidden">Fonctionnalités de l’application et statut</caption><thead><tr><th scope="col">Fonction</th><th scope="col">Catégorie</th><th scope="col">Statut</th></tr></thead><tbody>${allFeatures.map((f) => `<tr><td data-label="Fonction"><a href="${href('fonctionnalites')}#f-${f.id}">${esc(f.name)}</a></td><td data-label="Catégorie">${esc(featureCategories.find((c) => c.id === f.category).name)}</td><td data-label="Statut">${badge(f.status)}</td></tr>`).join('')}</tbody></table></div>`,

  'status:legend': () => `<ul class="legend-status">${Object.entries(STATUS).map(([k, s]) => `<li>${badge(k)} <span class="small muted">${esc(s.meaning)}</span></li>`).join('')}</ul>`,

  'faq:home': () => `<div class="accordion">${faq.filter((f) => f.home).map(faqItem).join('')}</div>`,
  'faq:all': () => `<div class="accordion" id="faq-list">${faq.map(faqItem).join('\n')}<p class="empty" data-filter-empty hidden>Aucune question ne correspond. Essayez le <a href="${href('aide')}">centre d’aide</a>.</p></div>`,
  'faq:chips': () => chips([{ id: 'all', label: 'Toutes' }, ...faqCategories], 'Catégories de questions'),

  'help:list': () => `<div class="accordion" id="help-list">${helpArticles.map(helpItem).join('\n')}<p class="empty" data-filter-empty hidden>Aucun article ne correspond. Essayez la <a href="${href('faq')}">FAQ</a>.</p></div>`,
  'help:chips': () => chips([{ id: 'all', label: 'Tous' }, ...helpCategories], 'Catégories d’articles'),
  'help:cards': () => `<div class="grid grid-4">${helpCategories.slice(0, 8).map((c) => `<a class="card card-link card-hover" href="#help-list" data-jump-cat="${c.id}"><h3 style="font-size:1.05rem">${esc(c.label)}</h3><p class="small muted">${helpArticles.filter((a) => a.cat.split(' ').includes(c.id)).length} article(s)</p></a>`).join('')}</div>`,
};

function chips(list, label) {
  return `<div class="lab-filters" role="group" aria-label="${esc(label)}">${list.map((c, i) => `<button type="button" class="chip" data-filter-cat="${c.id}" aria-pressed="${i === 0}">${esc(c.label)}</button>`).join('')}</div>`;
}
function faqItem(f) {
  return `<details data-filter-item data-cat="${f.cat}" id="q-${f.id}"><summary>${esc(f.q)}</summary><div class="acc-body">${f.a}</div></details>`;
}
function helpItem(a) {
  const rel = (a.related || []).map((id) => helpArticles.find((x) => x.id === id)).filter(Boolean);
  return `<details data-filter-item data-cat="${a.cat}" id="a-${a.id}"><summary>${esc(a.title)}</summary><div class="acc-body"><p><em>Résumé : ${esc(a.summary)}</em></p>${a.body}${rel.length ? `<p class="small muted">Articles liés : ${rel.map((r) => `<a href="#a-${r.id}">${esc(r.title)}</a>`).join(' · ')}</p>` : ''}<p class="small muted">Mis à jour le ${site.updated}.</p></div></details>`;
}

/* ------------------------------------------------------------------ jetons {{…}} */
function expand(html, ctx, depth = 0) {
  if (depth > 4) return html;
  const out = html.replace(/\{\{\s*([a-zA-Z_-]+)(?::([^}]*?))?\s*\}\}/g, (m, name, arg) => {
    const key = arg !== undefined ? `${name}:${arg}` : name;
    if (renderers[key]) return renderers[key](ctx);
    switch (name) {
      case 'href': return esc(href(arg));
      case 'status': return badge(arg);
      case 'fstatus': { const f = allFeatures.find((x) => x.id === arg); if (!f) { fail(`Fonction inconnue : ${arg}`); return ''; } return badge(f.status); }
      case 'icon': return icon(arg);
      case 'brandmark': return brandMark;
      case 'updated': return site.updated;
      case 'version': return site.assetVersion;
      case 'year': return String(new Date().getFullYear());
      case 'device': return deviceArt(arg);
      case 'count': return arg === 'features' ? String(allFeatures.length) : arg === 'platforms' ? String(platforms.length) : m;
      default: fail(`Jeton inconnu : ${m} (${ctx.key})`); return '';
    }
  });
  return out.includes('{{') && out !== html ? expand(out, ctx, depth + 1) : out;
}

/* ------------------------------------------------------------------ gabarit */
const brandMark = '<span class="brand-mark" aria-hidden="true"><svg viewBox="0 0 24 24" width="20" height="20" focusable="false"><path d="M7.2 4.8v14.4M7.9 12.6l7-6.5M10.9 11.3l6.2 7.9" fill="none" stroke="#fff" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/><circle cx="17.2" cy="5.6" r="1.9" fill="#E3DCFF"/></svg></span>';
const brand = (extra = '') => `<a href="${pages.index.file}" class="brand"${extra}>${brandMark}<span class="brand-word">KALIX</span></a>`;

function langSwitch(key) {
  const file = TRANSLATED.has(key) ? pages[key].file : pages.index.file;
  const up = L.code === 'fr' ? '' : '../';
  const items = LANGS.map((c) => {
    const target = `${up}${c.code === 'fr' ? '' : c.code + '/'}${file}`;
    const cur = c.code === L.code;
    return `<li><a href="${cur ? file : target}" lang="${c.code}" hreflang="${c.code}"${cur ? ' aria-current="true"' : ''}>${c.name}</a></li>`;
  }).join('');
  return `<details class="lang-switch"><summary><span class="visually-hidden">Langue :</span>${icon('globe')}<span aria-hidden="true">${L.code.toUpperCase()}</span></summary><ul>${items}</ul></details>`;
}

function header(key, meta) {
  const cur = meta.nav || key;
  const items = Object.entries(pages).filter(([, p]) => p.nav).map(([k, p]) => `<li><a href="${p.file}"${k === cur ? ' aria-current="page"' : ''}>${esc(p.label)}</a></li>`).join('\n          ');
  const cta = pages[headerCta.page];
  const ctaCur = key === headerCta.page ? ' aria-current="page"' : '';
  return `<header class="site-header">
  <div class="container nav">
    <a href="${pages.index.file}" class="brand" aria-label="KALIX — accueil">${brandMark}<span class="brand-word">KALIX</span></a>
    <nav aria-label="Navigation principale" class="nav-wrap">
      <div class="nav-panel" id="nav-panel">
        <ul class="nav-menu">
          ${items}
        </ul>
        <div class="nav-cta-mobile"><a class="btn btn-primary" href="${cta.file}"${ctaCur}>${esc(headerCta.label)}</a></div>
      </div>
    </nav>
    <div class="nav-actions">
      ${langSwitch(key)}
      <a class="btn btn-primary btn-sm nav-cta" href="${cta.file}"${ctaCur}>${esc(headerCta.label)}</a>
      <button class="nav-toggle" type="button" aria-expanded="false" aria-controls="nav-panel" aria-label="Ouvrir le menu"><span></span></button>
    </div>
  </div>
</header>`;
}

function footer() {
  return `<footer class="site-footer">
  <div class="container">
    <div class="footer-grid">
      <div class="footer-brand">
        ${brand()}
        <p>Application de gestion financière personnelle, privée et locale. <strong>Elle est en développement : aucune version n’est publiée.</strong></p>
      </div>
      ${footerColumns.map((c) => `<div><h2>${esc(c.title)}</h2><ul>${c.links.map((k) => `<li><a href="${href(k)}">${esc(pages[k].label)}</a></li>`).join('')}</ul></div>`).join('\n      ')}
    </div>
    <div class="footer-bottom">
      <span>© <span data-year>${new Date().getFullYear()}</span> KALIX — site officiel · Mis à jour le ${site.updated}. Simulations pédagogiques, sans conseil financier.</span>
      <span><button type="button" class="btn btn-sm btn-ghost" data-motion-toggle style="min-height:32px">Réduire les animations</button></span>
    </div>
  </div>
</footer>`;
}

function crumbs(key, meta) {
  if (!meta.crumbs) return '';
  const parts = [`<li><a href="${pages.index.file}">Accueil</a></li>`, ...meta.crumbs.map((k) => `<li><a href="${href(k)}">${esc(pages[k].label)}</a></li>`), `<li aria-current="page">${esc(meta.crumbLabel || pages[key].label)}</li>`];
  return `<nav class="breadcrumb" aria-label="Fil d’Ariane"><ol>${parts.join('')}</ol></nav>`;
}

function pageUrl(key, code) {
  const p = pages[key];
  return `${site.url}/${code === 'fr' ? '' : code + '/'}${key === 'index' ? '' : p.file}`;
}

function head(key, meta) {
  const p = pages[key];
  const title = key === 'index' ? p.title : `${p.title} — KALIX`;
  const desc = meta.description || site.description;
  const abs = site.url ? pageUrl(key, L.code) : '';
  const og = site.url ? `${site.url}/assets/img/og-kalix.png` : '';
  const alt = site.url && TRANSLATED.has(key)
    ? LANGS.map((c) => `<link rel="alternate" hreflang="${c.code}" href="${pageUrl(key, c.code)}">`).join('\n  ') + `\n  <link rel="alternate" hreflang="x-default" href="${pageUrl(key, 'fr')}">`
    : '';
  const ld = { '@context': 'https://schema.org', '@type': 'WebSite', name: 'KALIX', inLanguage: L.tag, description: (L.dict && L.dict[site.description]) || site.description, ...(site.url ? { url: site.url } : {}) };
  return `<meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1, viewport-fit=cover">
  <title>${esc(title)}</title>
  <meta name="description" content="${esc(desc)}">
  ${meta.noindex ? '<meta name="robots" content="noindex">' : ''}
  ${abs ? `<link rel="canonical" href="${abs}">` : ''}
  ${alt}
  <meta name="theme-color" content="${site.themeColor}">
  <meta property="og:type" content="website">
  <meta property="og:locale" content="${L.locale}">
  <meta property="og:site_name" content="KALIX">
  <meta property="og:title" content="${esc(title)}">
  <meta property="og:description" content="${esc(desc)}">
  ${abs ? `<meta property="og:url" content="${abs}">` : ''}
  ${og ? `<meta property="og:image" content="${og}"><meta property="og:image:width" content="1200"><meta property="og:image:height" content="630"><meta property="og:image:alt" content="KALIX — Vos finances, plus claires.">` : ''}
  <meta name="twitter:card" content="${og ? 'summary_large_image' : 'summary'}">
  <link rel="icon" href="favicon.svg" type="image/svg+xml">
  <link rel="icon" href="assets/img/icon-192.png" type="image/png" sizes="192x192">
  <link rel="apple-touch-icon" href="assets/img/apple-touch-icon.png">
  <link rel="manifest" href="manifest.json">
  <link rel="stylesheet" href="assets/css/kalix.css?v=${V}">
  <script type="application/ld+json">${JSON.stringify(ld)}</script>`;
}

const jsKeys = (() => {
  const keys = new Set();
  for (const f of ['site.js', 'sim-start.js', 'ia-demo.js']) {
    const src = readFileSync(join(SRC, 'assets', 'js', f), 'utf8');
    for (const m of src.matchAll(/KT\((?:'((?:\\.|[^'\\])*)'|"((?:\\.|[^"\\])*)")\)/g)) keys.add((m[1] ?? m[2]).replace(/\\'/g, "'").replace(/\\"/g, '"').replace(/\\n/g, '\n'));
  }
  return [...keys];
})();

function renderPage(key) {
  const file = join(SRC, 'pages', `${key}.html`);
  if (!existsSync(file)) { fail(`Fragment manquant : src/pages/${key}.html`); return null; }
  let raw = readFileSync(file, 'utf8');
  let meta = {};
  const m = raw.match(/^<!--meta\s*([\s\S]*?)-->\s*/);
  if (m) { try { meta = JSON.parse(m[1]); } catch (e) { fail(`Meta JSON invalide dans ${key}.html : ${e.message}`); } raw = raw.slice(m[0].length); }
  const ctx = { key };
  let body = expand(raw, ctx);
  body = body.replace('<!--crumbs-->', crumbs(key, meta));
  const scripts = ['assets/js/site.js', ...(meta.scripts || [])].map((s) => `<script src="${s}?v=${V}" defer></script>`).join('\n');
  const jsDict = L.code === 'fr' ? '' : `<script type="application/json" id="kalix-i18n">${JSON.stringify(Object.fromEntries(jsKeys.filter((k) => L.dict[k] !== undefined).map((k) => [k, L.dict[k]]))).replace(/</g, '\\u003c')}</script>\n`;
  const doc = `<!doctype html>
<html lang="${L.code}" class="no-js">
<head>
  ${head(key, meta)}
</head>
<body data-page="${key}" data-root="${L.code === 'fr' ? '' : '../'}">
<div class="ambient" aria-hidden="true"></div><div class="grain" aria-hidden="true"></div><div id="cursor-glow" aria-hidden="true"></div><div id="nav-progress" aria-hidden="true"></div>
<a class="skip-link" href="#contenu">Aller au contenu</a>
${header(key, meta)}
<main id="contenu" class="page" tabindex="-1">
${body}
</main>
${footer()}
${jsDict}${scripts}
</body>
</html>
`;
  return finalize(doc, key);
}

/* ------------------------------------------------------------------ traduction d'une page */
const badKeys = new Set();
function finalize(doc, key) {
  if (L.code === 'fr' && !CATALOG) return doc;
  if (CATALOG && !TRANSLATED.has(key)) return doc;
  const lookup = (k) => {
    if (CATALOG) {
      const e = catalog.get(k) || { pages: new Set(), words: k.replace(/<[^>]+>/g, '').split(/\s+/).filter(Boolean).length };
      e.pages.add(key); catalog.set(k, e);
      return null;
    }
    const v = L.dict[k];
    if (v === undefined) { (missing[L.code] ||= new Map()).set(k, [...((missing[L.code].get(k)) || []), key]); return null; }
    if (placeholdersOf(v) !== placeholdersOf(k) && !badKeys.has(L.code + k)) { badKeys.add(L.code + k); fail(`[${L.code}] repères différents : « ${k.slice(0, 70)} »`); }
    if (/&(?![a-zA-Z#0-9]+;)/.test(v.replace(/<[^>]*>/g, ''))) fail(`[${L.code}] « & » non échappé : « ${v.slice(0, 70)} »`);
    return v;
  };
  const out = translateHtml(doc, lookup, { date: site.updated });
  if (CATALOG || L.code === 'fr') return doc;
  // Chemins : les ressources vivent à la racine ; les pages non traduites restent en français.
  return out
    .replace(/\b(href|src)="((?:assets\/|favicon\.svg|manifest\.json)[^"]*)"/g, '$1="../$2"')
    .replace(/\bhref="([a-z0-9-]+\.html)((?:#[^"]*)?)"/g, (m, f, h) => (TRANSLATED_FILES.has(f) ? m : `href="../${f}${h}"`));
}

/* ------------------------------------------------------------------ fichiers statiques */
function faviconSvg() {
  return `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64"><defs><linearGradient id="g" x1="0" y1="0" x2="64" y2="64" gradientUnits="userSpaceOnUse"><stop stop-color="#3158CF"/><stop offset=".6" stop-color="#5278F6"/><stop offset="1" stop-color="#8B75E8"/></linearGradient></defs><rect width="64" height="64" rx="16" fill="url(#g)"/><path d="M21 14v36M22.5 34 38 19M29 32l13 18" fill="none" stroke="#fff" stroke-width="6.2" stroke-linecap="round" stroke-linejoin="round"/><circle cx="45" cy="16" r="5" fill="#E3DCFF"/></svg>\n`;
}

function main() {
  rmSync(DIST, { recursive: true, force: true });
  mkdirSync(DIST, { recursive: true });
  cpSync(join(SRC, 'assets'), join(DIST, 'assets'), { recursive: true });

  // Téléchargements réels : un fichier annoncé doit exister (aucun bouton factice).
  for (const p of platforms) {
    if (p.download) {
      const rel = p.download.url.replace(/^\//, '');
      if (!existsSync(join(SRC, 'downloads', rel.replace(/^downloads\//, '')))) fail(`Téléchargement annoncé pour ${p.id} mais fichier absent : ${p.download.url}`);
    }
  }
  if (existsSync(join(SRC, 'downloads'))) cpSync(join(SRC, 'downloads'), join(DIST, 'downloads'), { recursive: true });

  const built = [];
  for (const lg of LANGS) {
    L = { ...lg, dict: lg.code === 'fr' ? {} : loadDict(lg.code) };
    const outDir = lg.code === 'fr' ? DIST : join(DIST, lg.code);
    mkdirSync(outDir, { recursive: true });
    for (const key of Object.keys(pages)) {
      if (lg.code !== 'fr' && !TRANSLATED.has(key)) continue;
      const html = renderPage(key);
      if (html == null) continue;
      writeFileSync(join(outDir, pages[key].file), html);
      if (lg.code === 'fr') built.push(key);
    }
  }
  L = { ...LANGS[0], dict: {} };

  writeFileSync(join(DIST, 'favicon.svg'), faviconSvg());
  writeFileSync(join(DIST, 'manifest.json'), JSON.stringify({
    name: 'KALIX — site officiel', short_name: 'KALIX', description: site.description, lang: 'fr',
    start_url: 'index.html', scope: './', display: 'browser', background_color: '#F7F9FC', theme_color: site.themeColor,
    icons: [{ src: 'favicon.svg', sizes: 'any', type: 'image/svg+xml' }, { src: 'assets/img/icon-192.png', sizes: '192x192', type: 'image/png' }, { src: 'assets/img/icon-512.png', sizes: '512x512', type: 'image/png' }],
  }, null, 2) + '\n');

  const indexable = built.filter((k) => k !== 'notfound');
  if (site.url) {
    const urls = indexable.flatMap((k) => LANGS.filter((c) => c.code === 'fr' || TRANSLATED.has(k)).map((c) => ({ k, c })));
    writeFileSync(join(DIST, 'sitemap.xml'), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls.map(({ k, c }) => `  <url><loc>${pageUrl(k, c.code)}</loc><lastmod>${site.updated}</lastmod></url>`).join('\n')}\n</urlset>\n`);
    writeFileSync(join(DIST, 'robots.txt'), `User-agent: *\nAllow: /\n\nSitemap: ${site.url}/sitemap.xml\n`);
  } else {
    writeFileSync(join(DIST, 'robots.txt'), '# Définir SITE_URL au build pour publier le sitemap.\nUser-agent: *\nAllow: /\n');
  }

  writeFileSync(join(DIST, '_headers'), readFileSync(join(SRC, 'cloudflare', '_headers'), 'utf8'));
  writeFileSync(join(DIST, '_redirects'), `# Anciennes adresses → nouvelles pages (Cloudflare Pages)\n${legacyRedirects.map(([a, b]) => `${a} ${b} 301`).join('\n')}\n`);

  // Pages sans fragment ou fragments orphelins
  const frags = readdirSync(join(SRC, 'pages')).map((f) => f.replace(/\.html$/, ''));
  for (const f of frags) if (!pages[f]) fail(`Fragment orphelin (absent de site.mjs) : ${f}.html`);

  if (CATALOG) {
    for (const k of jsKeys) catalog.set(k, { pages: new Set(['(scripts)']), words: k.split(/\s+/).length });
    const out = [...catalog.entries()].map(([k, v]) => ({ fr: k, pages: [...v.pages], words: v.words }));
    writeFileSync(join(ROOT, 'src', 'i18n', 'catalog.json'), JSON.stringify(out, null, 1));
    console.log(`Catalogue : ${out.length} segments, ${out.reduce((n, e) => n + e.words, 0)} mots.`);
  } else {
    for (const lg of LANGS.slice(1)) {
      const miss = missing[lg.code]?.size || 0;
      const have = Object.keys(loadDict(lg.code)).length;
      if (process.env.DUMP_MISSING && lg.code === 'en') writeFileSync(process.env.DUMP_MISSING, JSON.stringify([...(missing.en || new Map()).keys()], null, 1));
      console.log(`  ${lg.code} : ${have} entrées, ${miss} segment(s) non traduit(s) (français conservé)`);
      if (STRICT && miss) fail(`[${lg.code}] ${miss} segment(s) non traduit(s)`);
    }
    for (const k of jsKeys) for (const lg of LANGS.slice(1)) if (loadDict(lg.code)[k] === undefined) (missing[lg.code] ||= new Map()).set(k, ['(scripts)']);
  }

  if (errors.length) {
    console.error('\n✖ Build en erreur :\n' + errors.map((e) => '  - ' + e).join('\n'));
    process.exit(1);
  }
  console.log(`✔ ${built.length} pages générées dans dist/` + (site.url ? ` (URL : ${site.url})` : ' (SITE_URL non défini : pas de canonical ni de sitemap)'));
}

main();

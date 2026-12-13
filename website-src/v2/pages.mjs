// KALIX — nouvelles pages (modules + À propos) en 7 langues, générées depuis les gabarits existants.
import fs from 'node:fs'; import path from 'node:path';
const ROOT = process.env.SITE_DIR ? path.resolve(process.env.SITE_DIR) : path.resolve(path.dirname(new URL(import.meta.url).pathname), '../../website');
const esc = s => s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');
const C = { // chaînes communes : [accueil, fonctionnalités, module, conçu pour, limites, texte limites, essayer, lien labo, à propos eyebrow]
 fr:['Accueil','Fonctionnalités','Module','Ce pour quoi il est conçu','État actuel','KALIX est en développement et aucune version n’est publiée. Cette page décrit l’intention du module, pas une fonctionnalité disponible au téléchargement.','Essayer sans installer','Testez dès maintenant les calculs associés dans le laboratoire de simulations, directement dans votre navigateur.','Le projet'],
 en:['Home','Features','Module','What it is designed for','Current status','KALIX is in development and no version is published. This page describes the module’s intent, not a feature available to download.','Try without installing','Test the related calculations right now in the simulation lab, directly in your browser.','The project'],
 de:['Startseite','Funktionen','Modul','Wofür es gedacht ist','Aktueller Stand','KALIX befindet sich in Entwicklung, es ist keine Version veröffentlicht. Diese Seite beschreibt die Absicht des Moduls, keine herunterladbare Funktion.','Ohne Installation testen','Testen Sie die zugehörigen Berechnungen jetzt im Simulationslabor, direkt im Browser.','Das Projekt'],
 nl:['Home','Functies','Module','Waarvoor het bedoeld is','Huidige stand','KALIX is in ontwikkeling en er is geen versie gepubliceerd. Deze pagina beschrijft de bedoeling van de module, geen downloadbare functie.','Probeer zonder installatie','Test de bijbehorende berekeningen nu in het simulatielab, rechtstreeks in uw browser.','Het project'],
 es:['Inicio','Funciones','Módulo','Para qué está pensado','Estado actual','KALIX está en desarrollo y no hay ninguna versión publicada. Esta página describe la intención del módulo, no una función disponible para descargar.','Probar sin instalar','Prueba ahora los cálculos relacionados en el laboratorio de simulaciones, directamente en tu navegador.','El proyecto'],
 pt:['Início','Funcionalidades','Módulo','Para que foi pensado','Estado atual','O KALIX está em desenvolvimento e nenhuma versão foi publicada. Esta página descreve a intenção do módulo, não uma funcionalidade disponível para download.','Experimentar sem instalar','Teste já os cálculos associados no laboratório de simulações, diretamente no navegador.','O projeto'],
 it:['Home','Funzioni','Modulo','A cosa è destinato','Stato attuale','KALIX è in sviluppo e nessuna versione è pubblicata. Questa pagina descrive l’intento del modulo, non una funzione scaricabile.','Prova senza installare','Prova subito i calcoli collegati nel laboratorio di simulazioni, direttamente nel browser.','Il progetto']
};
// page : slug, titres/leads/puces par langue
// (seule « a-propos » reste ici : comptes-transactions/budgets/epargne/statistiques ont été retirées
// le 2026-12-13 car leur contenu fait doublon avec fonctionnalites.html — voir CHANGELOG.md)
export const P = {
 'a-propos': {
  fr:['À propos de KALIX','Un projet personnel, privé par conception, construit pas à pas et sans promesses creuses.',['Local d’abord : vos données restent sur votre appareil.','Aucun compte obligatoire, aucun suivi publicitaire sur ce site.','Transparence : l’état réel de chaque fonctionnalité est affiché.']],
  en:['About KALIX','A personal project, private by design, built step by step with no empty promises.',['Local first: your data stays on your device.','No mandatory account, no advertising tracking on this site.','Transparency: the real status of each feature is shown.']],
  de:['Über KALIX','Ein persönliches Projekt, privat von Grund auf, Schritt für Schritt und ohne leere Versprechen gebaut.',['Lokal zuerst: Ihre Daten bleiben auf Ihrem Gerät.','Kein Pflichtkonto, kein Werbe-Tracking auf dieser Website.','Transparenz: Der tatsächliche Stand jeder Funktion wird angezeigt.']],
  nl:['Over KALIX','Een persoonlijk project, privé door ontwerp, stap voor stap gebouwd zonder lege beloften.',['Lokaal eerst: uw gegevens blijven op uw toestel.','Geen verplicht account, geen advertentietracking op deze site.','Transparantie: de echte status van elke functie wordt getoond.']],
  es:['Acerca de KALIX','Un proyecto personal, privado por diseño, construido paso a paso y sin promesas vacías.',['Local primero: tus datos se quedan en tu dispositivo.','Sin cuenta obligatoria ni seguimiento publicitario en este sitio.','Transparencia: se muestra el estado real de cada función.']],
  pt:['Sobre o KALIX','Um projeto pessoal, privado por conceção, construído passo a passo e sem promessas vazias.',['Local primeiro: os seus dados ficam no seu dispositivo.','Sem conta obrigatória nem rastreio publicitário neste site.','Transparência: o estado real de cada funcionalidade é mostrado.']],
  it:['Informazioni su KALIX','Un progetto personale, privato per progettazione, costruito passo dopo passo e senza promesse vuote.',['Prima in locale: i tuoi dati restano sul tuo dispositivo.','Nessun account obbligatorio, nessun tracciamento pubblicitario su questo sito.','Trasparenza: viene mostrato lo stato reale di ogni funzione.']] }
};
export const langs = ['fr','en','de','nl','es','pt','it'];
export function generate() {
const out = [];
for (const lang of langs) {
  const dir = lang === 'fr' ? ROOT : path.join(ROOT, lang);
  const tpl = fs.readFileSync(path.join(dir, 'faq.html'), 'utf8');
  const i = tpl.indexOf('<main'), j = tpl.indexOf('</main>');
  const head = tpl.slice(0, i), tail = tpl.slice(j);
  const c = C[lang];
  for (const [slug, v] of Object.entries(P)) {
    const [name, lead, bullets] = v[lang];
    const isAbout = slug === 'a-propos';
    const main = `<main id="contenu" class="page" tabindex="-1">
<section class="page-hero"><div class="container container-narrow">
<nav class="breadcrumb" aria-label="Breadcrumb"><ol><li><a href="index.html">${esc(c[0])}</a></li>${isAbout?'':`<li><a href="fonctionnalites.html">${esc(c[1])}</a></li>`}<li aria-current="page">${esc(name)}</li></ol></nav>
<span class="eyebrow">${esc(isAbout?c[8]:c[2])}</span><h1>${esc(name)}</h1><p class="lead">${esc(lead)}</p></div></section>
<section class="section-tight"><div class="container container-narrow">
<h2>${esc(c[3])}</h2><ul class="check-list">${bullets.map(b=>`<li>${esc(b)}</li>`).join('')}</ul>
<div class="callout callout-warn" style="margin-top:24px"><p><strong>${esc(c[4])}.</strong> ${esc(c[5])}</p></div>
<div class="card" style="margin-top:24px"><h3>${esc(c[6])}</h3><p>${esc(c[7])}</p><p><a class="btn btn-primary" href="${lang==='fr'?'laboratoire.html':'simulateur.html'}">${esc(c[6])}</a></p></div>
</div></section>
`;
    let html = head + main + tail;
    html = html.replace(/<title>[\s\S]*?<\/title>/, `<title>${esc(name)} — KALIX</title>`)
      .replace(/<meta name="description" content="[^"]*"/, `<meta name="description" content="${esc(lead)}"`)
      .replace(/<meta property="og:title" content="[^"]*"/, `<meta property="og:title" content="${esc(name)} — KALIX"`)
      .replace(/<meta property="og:description" content="[^"]*"/, `<meta property="og:description" content="${esc(lead)}"`)
      .replace(/data-page="[^"]*"/, `data-page="${slug}"`)
      // le polonais n'a pas encore de version de ces pages : pas de lien mort, l'option est retirée du sélecteur.
      .replace(/<details class="lang-switch">[\s\S]*?<\/details>/, m => m.replace(/faq\.html/g, slug + '.html').replace(/<li><a href="[^"]*" lang="pl"[^>]*>[^<]*<\/a><\/li>/, ''));
    // canonical / hreflang / og:url restaient ceux de faq.html (gabarit de départ, jamais corrigés pour ces pages).
    const mIdx = html.indexOf('<main');
    html = html.slice(0, mIdx).replace(/((?:href|content)="[^"]*?)faq\.html(")/g, `$1${slug}.html$2`) + html.slice(mIdx);
    fs.writeFileSync(path.join(dir, slug + '.html'), html);
    out.push(`${lang}/${slug}`);
  }
}
return out.length;
}

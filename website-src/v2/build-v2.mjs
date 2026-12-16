// KALIX — applique la surcouche v2 (thème, logo, recherche) et régénère l'index de recherche.
// Idempotent. Usage : node _build/build-v2.mjs   (depuis website/). Aucune dépendance.
import fs from 'node:fs'; import path from 'node:path';
import { P as PAGES, generate } from './pages.mjs';
import { RAW } from './glossaire.mjs';
import { UI as UA, T as TA } from './glossaire-i18n-a.mjs';
import { T as TB } from './glossaire-i18n-b.mjs';
import { UI as UC, T as TC } from './glossaire-i18n-c.mjs';
const GU = { fr: { title:'Glossaire financier', eyebrow:'Comprendre l’argent', h1:n=>`Glossaire financier : ${n} termes expliqués simplement`, lead:'Des définitions courtes et neutres pour comprendre les mots des budgets, de l’épargne et du crédit. Information générale, sans conseil personnalisé.', label:'Rechercher un terme', ph:'ex. inflation, TAEG, amortissement…', empty:'Aucun terme ne correspond.', home:'Accueil', help:'Aide', desc:n=>`Glossaire financier KALIX : ${n} termes (budget, épargne, crédit, inflation, impôts) expliqués simplement.` }, ...UA, ...UC }; delete GU.fr.loc;
const GT = { ...TA, ...TB, ...TC };
import PL from './planner-i18n.mjs';
console.log('pages générées:', generate());
const ROOT = process.env.SITE_DIR ? path.resolve(process.env.SITE_DIR) : path.resolve(path.dirname(new URL(import.meta.url).pathname), '../../website');
const cfg = JSON.parse(fs.readFileSync(path.join(path.dirname(new URL(import.meta.url).pathname), 'site.config.json'), 'utf8'));
cfg.appUrl = (process.env.APP_URL || cfg.appUrl || '').replace(/\/$/, '');
if (cfg.appUrl && !/^https:\/\/[a-z0-9.-]+(\/.*)?$/i.test(cfg.appUrl)) throw new Error('APP_URL invalide (https requis) : ' + cfg.appUrl);
cfg.siteUrl = (process.env.SITE_URL || cfg.siteUrl || '').replace(/\/$/, '');
cfg.version = cfg.version + Date.now().toString(36);
const V = cfg.version;
const esc = s => s.replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;').replace(/"/g,'&quot;');

const LOGO = '<svg viewBox="0 0 64 64" width="36" height="36" focusable="false"><path d="M32 3 56 17 32 32z" fill="#E8D09A"/><path d="M56 17v28L32 32z" fill="#A98A4E"/><path d="M56 45 32 61 32 32z" fill="#C9A45C"/><path d="M32 61 8 45 32 32z" fill="#3A3B44"/><path d="M8 45V17l24 15z" fill="#23242A"/><path d="M8 17 32 3v29z" fill="#5A5C66"/><path d="M24 20v24M25 32l13-12M28 30l11 14" fill="none" stroke="#0B0C0F" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/></svg>';
const PRISM = '<div class="prism-bg prism-gem" aria-hidden="true">' + LOGO.replace('width="36" height="36"', 'width="100%" height="100%" class="kx-gem"') + '</div>';


const FACT = {fr:['simulateurs gratuits','langues','traceur publicitaire','calculs dans votre navigateur','Essayez le Planificateur','Comparez trois scénarios d’épargne côte à côte, avec graphique, export CSV et lien de partage. Tout reste sur votre appareil.','Ouvrir le Planificateur'],
en:['free simulators','languages','advertising trackers','calculations in your browser','Try the Planner','Compare three savings scenarios side by side, with chart, CSV export and a share link. Everything stays on your device.','Open the Planner'],
de:['kostenlose Simulatoren','Sprachen','Werbe-Tracker','Berechnungen im Browser','Sparplaner ausprobieren','Vergleichen Sie drei Sparszenarien nebeneinander, mit Diagramm, CSV-Export und Teilen-Link. Alles bleibt auf Ihrem Gerät.','Sparplaner öffnen'],
nl:['gratis simulators','talen','advertentietrackers','berekeningen in uw browser','Probeer de spaarplanner','Vergelijk drie spaarscenario’s naast elkaar, met grafiek, CSV-export en deellink. Alles blijft op uw toestel.','Planner openen'],
es:['simuladores gratuitos','idiomas','rastreadores publicitarios','cálculos en tu navegador','Prueba el planificador','Compara tres escenarios de ahorro lado a lado, con gráfico, exportación CSV y enlace para compartir. Todo queda en tu dispositivo.','Abrir el planificador'],
pt:['simuladores gratuitos','idiomas','rastreadores publicitários','cálculos no seu navegador','Experimente o planeador','Compare três cenários de poupança lado a lado, com gráfico, exportação CSV e ligação de partilha. Tudo fica no seu dispositivo.','Abrir o planeador'],
it:['simulatori gratuiti','lingue','tracker pubblicitari','calcoli nel tuo browser','Prova il pianificatore','Confronta tre scenari di risparmio affiancati, con grafico, esportazione CSV e link di condivisione. Tutto resta sul tuo dispositivo.','Apri il pianificatore']};
const KWH = {fr:['Essayez KALIX Web','La version web légère : vos données restent dans votre navigateur.','Découvrir KALIX Web'],en:['Try KALIX Web','The lightweight web version: your data stays in your browser.','Discover KALIX Web'],de:['KALIX Web testen','Die schlanke Webversion: Ihre Daten bleiben im Browser.','KALIX Web entdecken'],nl:['Probeer KALIX Web','De lichte webversie: uw gegevens blijven in uw browser.','KALIX Web ontdekken'],es:['Prueba KALIX Web','La versión web ligera: tus datos se quedan en tu navegador.','Descubrir KALIX Web'],pt:['Experimente o KALIX Web','A versão web leve: os seus dados ficam no seu navegador.','Descobrir o KALIX Web'],it:['Prova KALIX Web','La versione web leggera: i tuoi dati restano nel browser.','Scopri KALIX Web']};
const nSim = ['cat-budget','cat-epargne-credit','cat-vie','cat-avance','cat-pro'].reduce((n,f)=>n+(fs.readFileSync(path.join(ROOT,'assets/js/sim',f+'.js'),'utf8').match(/T\.register\(/g)||[]).length,0);
// Noms des simulateurs (français uniquement : les simulateurs ne sont pas traduits) pour que la recherche du site les trouve.
const simNames = ['cat-budget','cat-epargne-credit','cat-vie','cat-avance','cat-pro'].flatMap(f => {
  const text = fs.readFileSync(path.join(ROOT,'assets/js/sim',f+'.js'),'utf8');
  return [...text.matchAll(/id:\s*'[a-z0-9-]+'.*?name:\s*'([^']+)'/g)].map(m => m[1]);
}).join(' · ');
const switchTo = (cur, file) => (m) => m.replace(/<a href="[^"]*"(\s+lang="([a-z]{2})")/g, (x, y, l) => `<a href="${l===cur ? file : (cur==='fr' ? '' : '../') + (l==='fr' ? '' : l+'/') + file}"${y}`);
// Pages générées à partir du gabarit de faq.html (planificateur, kalix-web, glossaire) : canonical/hreflang/og:url
// restent sinon ceux de faq.html (copiés avec le gabarit). Corrigé en ne touchant que l'en-tête (avant <main>).
const fixSelfRefs = (h, file) => { const m = h.indexOf('<main'); return h.slice(0, m).replace(/((?:href|content)="[^"]*?)faq\.html(")/g, `$1${file}$2`) + h.slice(m); };
// Ces pages n'existent pas encore en polonais : retire l'option « Polski » du sélecteur de langue plutôt
// que de laisser un lien mort vers un fichier absent.
const dropLang = (code) => (h) => h.replace(new RegExp(`<li><a href="[^"]*" lang="${code}"[^>]*>[^<]*</a></li>`), '');
// ---- Page phare « Planificateur » : 7 langues, générée depuis le gabarit de la FAQ de chaque langue
{
  for (const lang of Object.keys(PL)) {
    const X = PL[lang], s = X.s, dir = lang === 'fr' ? ROOT : path.join(ROOT, lang), v = cfg.version;
    const tpl = fs.readFileSync(path.join(dir,'faq.html'),'utf8'); const i = tpl.indexOf('<main'), j = tpl.indexOf('</main>');
    const inp = ([id,l,hint]) => `<label for="${id}">${esc(l)}<input id="${id}" inputmode="decimal" autocomplete="off" aria-describedby="${id}-h"><small id="${id}-h" class="muted">${esc(hint)}</small></label>`;
    const main = `<main id="contenu" class="page" tabindex="-1"><section class="page-hero"><div class="container"><nav class="breadcrumb" aria-label="Breadcrumb"><ol><li><a href="index.html">${esc(s.home)}</a></li><li><a href="simulateur.html">${esc(s.sim)}</a></li><li aria-current="page">${esc(s.title)}</li></ol></nav><span class="eyebrow">${esc(s.eyebrow)}</span><h1>${esc(s.h1)}</h1><p class="lead">${esc(s.lead)}</p></div></section>
<section class="section-tight"><div class="container"><div class="pl-grid"><form class="card pl-form" onsubmit="return false" aria-label="${esc(s.form)}">
${s.f.map(inp).join('')}
<div class="pl-actions"><button type="button" class="btn btn-sm" id="pl-save">${esc(s.save)}</button><button type="button" class="btn btn-sm" id="pl-share">${esc(s.share)}</button><button type="button" class="btn btn-sm btn-ghost" id="pl-reset">${esc(s.reset)}</button></div></form>
<div style="display:grid;gap:18px"><div id="pl-warn"></div><div class="pl-kpis" id="pl-kpis"></div><div class="card"><div id="pl-chart" role="img" aria-label="${esc(s.chartLabel)}"></div><p class="muted small" id="pl-summary" aria-live="polite"></p></div>
<div class="card"><div class="table-wrap"><table class="pl-table"><caption class="visually-hidden">${esc(s.cap)}</caption><thead><tr>${s.th.map(t=>`<th>${esc(t)}</th>`).join('')}</tr></thead><tbody id="pl-tbody"></tbody></table></div><div class="pl-actions" style="margin-top:14px"><button type="button" class="btn btn-primary btn-sm" id="pl-csv">${esc(s.csv)}</button><button type="button" class="btn btn-sm" id="pl-print">${esc(s.print)}</button></div></div>
<div class="callout callout-warn"><p>${s.note}</p></div></div></div></div></section>
<script type="application/json" id="pl-i18n">${JSON.stringify({loc:X.loc,...X.r}).replace(/</g,'\\u003c')}</script>
<script src="${lang==='fr'?'':'../'}assets/js/sim/engine.js?v=${v}" defer></script><script src="${lang==='fr'?'':'../'}assets/js/sim/chart.js?v=${v}" defer></script><script src="${lang==='fr'?'':'../'}assets/js/planner.js?v=${v}" defer></script>
`;
    let h = tpl.slice(0,i) + main + tpl.slice(j);
    h = fixSelfRefs(h, 'planificateur.html');
    h = h.replace(/<title>[\s\S]*?<\/title>/, `<title>${esc(s.title)} — KALIX</title>`).replace(/<meta name="description" content="[^"]*"/, `<meta name="description" content="${esc(s.desc)}"`).replace(/<meta property="og:title" content="[^"]*"/, `<meta property="og:title" content="${esc(s.title)} — KALIX"`).replace(/<meta property="og:description" content="[^"]*"/, `<meta property="og:description" content="${esc(s.desc)}"`).replace(/data-page="[^"]*"/, 'data-page="planificateur"').replace(/<details class="lang-switch">[\s\S]*?<\/details>/, m => dropLang('pl')(switchTo(lang,'planificateur.html')(m)));
    fs.writeFileSync(path.join(dir,'planificateur.html'), h);
  }
}

// ---- KALIX Web : page de présentation de l'application web (7 langues) + lien configurable (APP_URL)
const KW = {
 fr:{t:'KALIX Web',d:'La version web légère de KALIX : l’essentiel dans votre navigateur, sans compte, avec vos données sur votre appareil.',e:'Version de test',l:'L’essentiel de KALIX dans votre navigateur, sur téléphone comme sur ordinateur.',p:['Vos données restent dans ce navigateur, jamais sur un serveur.','Aucun compte, aucune publicité, aucun traceur.','Reprend l’identité et les règles de l’application KALIX.'],h:'Limites actuelles',x:['Pas de compte ni de synchronisation entre appareils.','Pas de NFC ni de connexion bancaire (réservés à l’application native).','Protection de la clé plus faible que dans l’application native : faites des sauvegardes.'],o:'Ouvrir KALIX Web',s:'Bientôt disponible',home:'Accueil'},
 en:{t:'KALIX Web',d:'The lightweight web version of KALIX: the essentials in your browser, no account, your data stays on your device.',e:'Test version',l:'The essentials of KALIX in your browser, on phone and computer.',p:['Your data stays in this browser, never on a server.','No account, no ads, no trackers.','Same look and rules as the KALIX app.'],h:'Current limits',x:['No account and no sync between devices.','No NFC or bank connection (native app only).','Key protection is weaker than in the native app: make backups.'],o:'Open KALIX Web',s:'Coming soon',home:'Home'},
 de:{t:'KALIX Web',d:'Die schlanke Webversion von KALIX: das Wesentliche im Browser, ohne Konto, Ihre Daten bleiben auf Ihrem Gerät.',e:'Testversion',l:'Das Wesentliche von KALIX im Browser, auf Smartphone und Computer.',p:['Ihre Daten bleiben in diesem Browser, nie auf einem Server.','Kein Konto, keine Werbung, keine Tracker.','Gleiche Optik und Regeln wie die KALIX-App.'],h:'Aktuelle Grenzen',x:['Kein Konto und keine Synchronisierung zwischen Geräten.','Kein NFC und keine Bankanbindung (nur native App).','Schlüsselschutz schwächer als in der nativen App: bitte Sicherungen anlegen.'],o:'KALIX Web öffnen',s:'Demnächst verfügbar',home:'Startseite'},
 nl:{t:'KALIX Web',d:'De lichte webversie van KALIX: de essentie in uw browser, zonder account, uw gegevens blijven op uw apparaat.',e:'Testversie',l:'De essentie van KALIX in uw browser, op telefoon en computer.',p:['Uw gegevens blijven in deze browser, nooit op een server.','Geen account, geen advertenties, geen trackers.','Dezelfde stijl en regels als de KALIX-app.'],h:'Huidige beperkingen',x:['Geen account en geen synchronisatie tussen apparaten.','Geen NFC en geen bankkoppeling (alleen native app).','Sleutelbescherming zwakker dan in de native app: maak back-ups.'],o:'KALIX Web openen',s:'Binnenkort beschikbaar',home:'Home'},
 es:{t:'KALIX Web',d:'La versión web ligera de KALIX: lo esencial en tu navegador, sin cuenta, con tus datos en tu dispositivo.',e:'Versión de prueba',l:'Lo esencial de KALIX en tu navegador, en móvil y en ordenador.',p:['Tus datos se quedan en este navegador, nunca en un servidor.','Sin cuenta, sin publicidad, sin rastreadores.','Misma identidad y reglas que la aplicación KALIX.'],h:'Límites actuales',x:['Sin cuenta ni sincronización entre dispositivos.','Sin NFC ni conexión bancaria (solo app nativa).','Protección de la clave más débil que en la app nativa: haz copias de seguridad.'],o:'Abrir KALIX Web',s:'Próximamente',home:'Inicio'},
 pt:{t:'KALIX Web',d:'A versão web leve do KALIX: o essencial no seu navegador, sem conta, com os dados no seu dispositivo.',e:'Versão de teste',l:'O essencial do KALIX no seu navegador, no telemóvel e no computador.',p:['Os seus dados ficam neste navegador, nunca num servidor.','Sem conta, sem publicidade, sem rastreadores.','Mesma identidade e regras da aplicação KALIX.'],h:'Limites atuais',x:['Sem conta nem sincronização entre dispositivos.','Sem NFC nem ligação bancária (só app nativa).','Proteção da chave mais fraca do que na app nativa: faça cópias de segurança.'],o:'Abrir o KALIX Web',s:'Em breve',home:'Início'},
 it:{t:'KALIX Web',d:'La versione web leggera di KALIX: l’essenziale nel browser, senza account, con i dati sul tuo dispositivo.',e:'Versione di prova',l:'L’essenziale di KALIX nel browser, su telefono e computer.',p:['I tuoi dati restano in questo browser, mai su un server.','Nessun account, nessuna pubblicità, nessun tracker.','Stessa identità e stesse regole dell’app KALIX.'],h:'Limiti attuali',x:['Nessun account né sincronizzazione tra dispositivi.','Niente NFC né connessione bancaria (solo app nativa).','Protezione della chiave più debole che nell’app nativa: fai dei backup.'],o:'Apri KALIX Web',s:'Prossimamente',home:'Home'}};
{
  for (const lang of Object.keys(KW)) {
    const X = KW[lang], dir = lang === 'fr' ? ROOT : path.join(ROOT, lang);
    const tpl = fs.readFileSync(path.join(dir,'faq.html'),'utf8'); const i = tpl.indexOf('<main'), j = tpl.indexOf('</main>');
    const cta = cfg.appUrl ? `<a class="btn btn-primary" href="${esc(cfg.appUrl)}" rel="noopener">${esc(X.o)}</a>` : `<span class="btn" aria-disabled="true" style="opacity:.6;cursor:not-allowed">${esc(X.s)}</span>`;
    const main = `<main id="contenu" class="page" tabindex="-1"><section class="page-hero"><div class="container container-narrow"><nav class="breadcrumb" aria-label="Breadcrumb"><ol><li><a href="index.html">${esc(X.home)}</a></li><li aria-current="page">${esc(X.t)}</li></ol></nav><span class="eyebrow">${esc(X.e)}</span><h1>${esc(X.t)}</h1><p class="lead">${esc(X.l)}</p><div class="hero-actions">${cta}</div></div></section>
<section class="section-tight"><div class="container container-narrow"><ul class="check-list">${X.p.map(t=>`<li>${esc(t)}</li>`).join('')}</ul><div class="callout callout-warn" style="margin-top:22px"><div><strong>${esc(X.h)}</strong><ul>${X.x.map(t=>`<li>${esc(t)}</li>`).join('')}</ul></div></div></div></section>
`;
    let h = tpl.slice(0,i) + main + tpl.slice(j);
    h = fixSelfRefs(h, 'kalix-web.html');
    h = h.replace(/<title>[\s\S]*?<\/title>/, `<title>${esc(X.t)} — KALIX</title>`).replace(/<meta name="description" content="[^"]*"/, `<meta name="description" content="${esc(X.d)}"`).replace(/<meta property="og:title" content="[^"]*"/, `<meta property="og:title" content="${esc(X.t)} — KALIX"`);
    h = dropLang('pl')(switchTo(lang,'kalix-web.html')(h));
    fs.writeFileSync(path.join(dir,'kalix-web.html'), h);
  }
}
// ---- Glossaire : 7 langues, filtre instantané
{
  for (const lang of Object.keys(GU)) {
    const U = GU[lang], dir = lang === 'fr' ? ROOT : path.join(ROOT, lang), isFr = lang === 'fr';
    const terms = (isFr ? RAW : GT[lang]).slice().sort((a, b) => a[0].localeCompare(b[0], lang));
    const tpl = fs.readFileSync(path.join(dir,'faq.html'),'utf8'); const i = tpl.indexOf('<main'), j = tpl.indexOf('</main>');
    const slug = t => t.normalize('NFD').replace(/[\u0300-\u036f]/g,'').toLowerCase().replace(/[^a-z0-9]+/g,'-').replace(/^-|-$/g,'');
    const items = terms.map(([t,d]) => `<div class="card gl-item" data-filter-item id="${slug(t)}"><h3>${esc(t)}</h3><p>${esc(d)}</p></div>`).join('');
    const main = `<main id="contenu" class="page" tabindex="-1"><section class="page-hero"><div class="container container-narrow"><nav class="breadcrumb" aria-label="Breadcrumb"><ol><li><a href="index.html">${esc(U.home)}</a></li><li><a href="${isFr?'aide':'faq'}.html">${esc(U.help)}</a></li><li aria-current="page">${esc(U.title)}</li></ol></nav><span class="eyebrow">${esc(U.eyebrow)}</span><h1>${esc(U.h1(terms.length))}</h1><p class="lead">${esc(U.lead)}</p>
<div class="field search" style="max-width:640px;margin-top:20px"><label for="gl-q">${esc(U.label)}</label><input class="input" type="search" id="gl-q" data-filter-input="#gl-list" data-filter-count="#gl-count" autocomplete="off" placeholder="${esc(U.ph)}"></div></div></section>
<section class="section-tight"><div class="container container-narrow"><p class="muted" id="gl-count" aria-live="polite"></p><div class="gl-list" id="gl-list">${items}<p data-filter-empty hidden>${esc(U.empty)}</p></div></div></section>
`;
    let h = tpl.slice(0,i) + main + tpl.slice(j);
    h = fixSelfRefs(h, 'glossaire.html');
    h = h.replace(/<title>[\s\S]*?<\/title>/, `<title>${esc(U.title)} — KALIX</title>`).replace(/<meta name="description" content="[^"]*"/, `<meta name="description" content="${esc(U.desc(terms.length))}"`).replace(/<meta property="og:title" content="[^"]*"/, `<meta property="og:title" content="${esc(U.title)} — KALIX"`).replace(/data-page="[^"]*"/, 'data-page="glossaire"').replace(/<details class="lang-switch">[\s\S]*?<\/details>/, m => dropLang('pl')(switchTo(lang,'glossaire.html')(m)));
    fs.writeFileSync(path.join(dir,'glossaire.html'), h);
  }
}
const RM = {
 fr:{h:'Feuille de route par plateforme',e:'Ordre de publication visé',intro:'Ordre issu de la feuille de route du projet. Aucune date n’est promise : une plateforme passe à « Disponible » seulement quand un fichier réel, signé et vérifié existe.',pre:'Avant publication',
  c:[['Android (téléphone)','1','En développement','Première publication visée.','Clé de signature de release, tests sur appareil réel.'],['macOS','2','En développement','Deuxième publication visée.','Signature et notarisation Apple, tests sur Mac.'],['Windows','3','En développement','Packaging préparé dans le dépôt (Inno Setup, MSIX).','Tests sur Windows, signature du programme d’installation.'],['Linux','4','En développement','Sans ordre ni date à ce stade.','Choix du format de paquet, tests sur distributions courantes.'],['iPhone et iPad','—','Non disponible','Aucune version prévue pour l’instant.','Décision produit non prise.']]},
 en:{h:'Roadmap by platform',e:'Intended release order',intro:'Order taken from the project roadmap. No date is promised: a platform becomes “Available” only when a real, signed and verified file exists.',pre:'Before release',
  c:[['Android (phone)','1','In development','First intended release.','Release signing key, tests on a real device.'],['macOS','2','In development','Second intended release.','Apple signing and notarisation, tests on a Mac.'],['Windows','3','In development','Packaging prepared in the repository (Inno Setup, MSIX).','Tests on Windows, installer signing.'],['Linux','4','In development','No order or date at this stage.','Package format choice, tests on common distributions.'],['iPhone and iPad','—','Not available','No release planned for now.','No product decision yet.']]},
 de:{h:'Roadmap nach Plattform',e:'Geplante Reihenfolge der Veröffentlichung',intro:'Reihenfolge laut Projekt-Roadmap. Es wird kein Datum versprochen: Eine Plattform gilt erst als „Verfügbar“, wenn eine echte, signierte und geprüfte Datei existiert.',pre:'Vor der Veröffentlichung',
  c:[['Android (Smartphone)','1','In Entwicklung','Erste geplante Veröffentlichung.','Signaturschlüssel für das Release, Tests auf einem echten Gerät.'],['macOS','2','In Entwicklung','Zweite geplante Veröffentlichung.','Apple-Signatur und Notarisierung, Tests auf einem Mac.'],['Windows','3','In Entwicklung','Paketierung im Repository vorbereitet (Inno Setup, MSIX).','Tests unter Windows, Signatur des Installationsprogramms.'],['Linux','4','In Entwicklung','Derzeit ohne Reihenfolge oder Datum.','Wahl des Paketformats, Tests auf gängigen Distributionen.'],['iPhone und iPad','—','Nicht verfügbar','Derzeit keine Version geplant.','Produktentscheidung steht aus.']]},
 nl:{h:'Roadmap per platform',e:'Beoogde volgorde van release',intro:'Volgorde uit de projectroadmap. Er wordt geen datum beloofd: een platform wordt pas “Beschikbaar” als er een echt, ondertekend en gecontroleerd bestand bestaat.',pre:'Vóór release',
  c:[['Android (telefoon)','1','In ontwikkeling','Eerste beoogde release.','Ondertekeningssleutel voor de release, tests op een echt toestel.'],['macOS','2','In ontwikkeling','Tweede beoogde release.','Apple-ondertekening en notarisatie, tests op een Mac.'],['Windows','3','In ontwikkeling','Verpakking voorbereid in de repository (Inno Setup, MSIX).','Tests op Windows, ondertekening van het installatieprogramma.'],['Linux','4','In ontwikkeling','Voorlopig zonder volgorde of datum.','Keuze van pakketformaat, tests op gangbare distributies.'],['iPhone en iPad','—','Niet beschikbaar','Momenteel geen versie gepland.','Productbeslissing nog niet genomen.']]},
 es:{h:'Hoja de ruta por plataforma',e:'Orden de publicación previsto',intro:'Orden tomado de la hoja de ruta del proyecto. No se promete ninguna fecha: una plataforma pasa a «Disponible» solo cuando existe un archivo real, firmado y verificado.',pre:'Antes de publicar',
  c:[['Android (teléfono)','1','En desarrollo','Primera publicación prevista.','Clave de firma de la versión, pruebas en un dispositivo real.'],['macOS','2','En desarrollo','Segunda publicación prevista.','Firma y notarización de Apple, pruebas en un Mac.'],['Windows','3','En desarrollo','Empaquetado preparado en el repositorio (Inno Setup, MSIX).','Pruebas en Windows, firma del instalador.'],['Linux','4','En desarrollo','Sin orden ni fecha por ahora.','Elección del formato de paquete, pruebas en distribuciones habituales.'],['iPhone y iPad','—','No disponible','Ninguna versión prevista por ahora.','Decisión de producto pendiente.']]},
 pt:{h:'Roteiro por plataforma',e:'Ordem de publicação prevista',intro:'Ordem retirada do roteiro do projeto. Nenhuma data é prometida: uma plataforma só passa a «Disponível» quando existe um ficheiro real, assinado e verificado.',pre:'Antes da publicação',
  c:[['Android (telemóvel)','1','Em desenvolvimento','Primeira publicação prevista.','Chave de assinatura da versão, testes num dispositivo real.'],['macOS','2','Em desenvolvimento','Segunda publicação prevista.','Assinatura e notarização da Apple, testes num Mac.'],['Windows','3','Em desenvolvimento','Empacotamento preparado no repositório (Inno Setup, MSIX).','Testes no Windows, assinatura do instalador.'],['Linux','4','Em desenvolvimento','Sem ordem nem data nesta fase.','Escolha do formato de pacote, testes em distribuições comuns.'],['iPhone e iPad','—','Não disponível','Nenhuma versão prevista por agora.','Decisão de produto por tomar.']]},
 it:{h:'Roadmap per piattaforma',e:'Ordine di rilascio previsto',intro:'Ordine tratto dalla roadmap del progetto. Nessuna data è promessa: una piattaforma diventa «Disponibile» solo quando esiste un file reale, firmato e verificato.',pre:'Prima del rilascio',
  c:[['Android (telefono)','1','In sviluppo','Primo rilascio previsto.','Chiave di firma della release, test su un dispositivo reale.'],['macOS','2','In sviluppo','Secondo rilascio previsto.','Firma e notarizzazione Apple, test su un Mac.'],['Windows','3','In sviluppo','Pacchettizzazione preparata nel repository (Inno Setup, MSIX).','Test su Windows, firma del programma di installazione.'],['Linux','4','In sviluppo','Per ora senza ordine né data.','Scelta del formato del pacchetto, test sulle distribuzioni comuni.'],['iPhone e iPad','—','Non disponibile','Nessuna versione prevista per ora.','Decisione di prodotto non ancora presa.']]}
};
const cls = ['rm-dev','rm-dev','rm-dev','rm-dev','rm-study'];
function roadmap(lang) {
  const r = RM[lang]; if (!r) return '';
  const cards = r.c.map((c,i)=>`<div class="rm-card"><span class="rm-status ${cls[i]}">${esc(c[2])}</span><h3>${c[1]!=='—'?c[1]+'. ':''}${esc(c[0])}</h3><p>${esc(c[3])}</p><p class="rm-meta"><span>${esc(r.pre)} :</span><span>${esc(c[4])}</span></p></div>`).join('');
  return `<!--kalix-v2-roadmap--><section class="section-tight" aria-labelledby="rm-title"><div class="container"><div class="section-head"><span class="eyebrow">${esc(r.e)}</span><h2 id="rm-title">${esc(r.h)}</h2><p class="muted">${esc(r.intro)}</p></div><div class="roadmap">${cards}</div></div></section>`;
}
function walk(dir, out=[]) { for (const f of fs.readdirSync(dir,{withFileTypes:true})) { if (f.name.startsWith('_')||f.name==='node_modules') continue; const p=path.join(dir,f.name); if (f.isDirectory()) walk(p,out); else if (f.name.endsWith('.html')) out.push(p); } return out; }
const strip = h => h.replace(/<script[\s\S]*?<\/script>/g,'').replace(/<[^>]+>/g,' ').replace(/&nbsp;/g,' ').replace(/&amp;/g,'&').replace(/&#39;|&rsquo;/g,'’').replace(/\s+/g,' ').trim();
const index = []; let changed = 0;
for (const file of walk(ROOT)) {
  const rel = path.relative(ROOT, file).split(path.sep).join('/'); const sub = rel.includes('/'); const P = sub ? '../' : '';
  let s = fs.readFileSync(file,'utf8'); const orig = s;
  const lang = (s.match(/<html[^>]*lang="([a-z]{2})/)||[])[1]||'fr';
  // kalix-web/planificateur/glossaire/PAGES ne sont générées qu'en 7 langues (pas encore en polonais) :
  // en polonais, on renvoie vers la version française de ces pages plutôt qu'un lien mort (dossier pl/ sans ces fichiers).
  const modPrefix = lang === 'pl' ? '../' : '';
  if (!s.includes('kalix-v2.css')) {
    s = s.replace(/<span class="brand-mark"[^>]*>[\s\S]*?<\/svg><\/span>/g, `<span class="brand-mark" aria-hidden="true">${LOGO}</span>`);
    s = s.replace(/(\s*)(<link rel="stylesheet" href="[^"]*kalix\.css[^"]*">)/, `$1<script src="${P}assets/js/theme.js"></script>$1$2$1<link rel="stylesheet" href="${P}assets/css/kalix-v2.css?v=${V}">`);
    s = s.replace(/(<script src="[^"]*assets\/js\/site\.js[^"]*" defer><\/script>)/, `$1\n<script src="${P}assets/js/kalix-v2.js?v=${V}" defer></script>\n<script src="${P}assets/js/effects.js?v=${V}" defer></script>\n<script src="${P}assets/js/lite.js?v=${V}" defer></script>\n<script src="${P}assets/js/transitions.js?v=${V}" defer></script>\n<script src="${P}assets/js/text-lite.js?v=${V}" defer></script>\n<script src="${P}assets/js/pwa.js?v=${V}" defer></script>\n<script src="${P}assets/js/wow.js?v=${V}" defer></script>\n<script src="${P}assets/js/cursor.js?v=${V}" defer></script>\n<script src="${P}assets/js/assistant.js?v=${V}" defer></script>${rel.endsWith('simulateur.html') ? `\n<script src="${P}assets/js/demo-v2.js?v=${V}" defer></script>\n<script src="${P}assets/js/lab-anim.js?v=${V}" defer></script>` : ''}${rel.endsWith('laboratoire.html') ? `\n<script src="${P}assets/js/lab-i18n.js?v=${V}" defer></script>\n<script src="${P}assets/js/lab-anim.js?v=${V}" defer></script>` : ''}`);
  }
  if (rel.endsWith('telechargement.html') && !s.includes('kalix-v2-roadmap')) {
    const k = s.indexOf('dl-grid'); const e = s.indexOf('</section>', k);
    if (k>0 && e>0) s = s.slice(0,e+10) + '\n' + roadmap(lang) + s.slice(e+10);
  }
  if (!s.includes('kalix-v2-mods')) {
    const L = {fr:'Modules',en:'Modules',de:'Module',nl:'Modules',es:'Módulos',pt:'Módulos',it:'Moduli'}[lang]||'Modules';
    const li = `<li><a href="${modPrefix}kalix-web.html">KALIX Web</a></li>` + `<li><a href="${modPrefix}planificateur.html">` + (PL[lang]||PL.fr).s.title + '</a></li>' + `<li><a href="${modPrefix}glossaire.html">`+(GU[lang]||GU.fr).title+'</a></li>' + Object.keys(PAGES).map(sl => `<li><a href="${modPrefix}${sl}.html">${esc((PAGES[sl][lang]||PAGES[sl].fr)[0])}</a></li>`).join('');
    s = s.replace(/(\s*)(<\/div>\s*<div class="footer-bottom">)/, `$1  <div><!--kalix-v2-mods--><h2>${L}</h2><ul>${li}</ul></div>$1$2`);
  }
  if (rel.endsWith('index.html') && !s.includes('home-v2.js')) {
    const f = FACT[lang]||FACT.fr, isFr = lang==='fr';
    const band = `<!--kalix-v2-facts--><section class="section-tight" aria-label="KALIX en chiffres"><div class="container"><div class="facts"><div class="fact"><strong data-fact="${nSim}">${nSim}</strong><span>${f[0]}</span></div><div class="fact"><strong data-fact="8">8</strong><span>${f[1]}</span></div><div class="fact"><strong data-fact="0">0</strong><span>${f[2]}</span></div><div class="fact"><strong>100 %</strong><span>${f[3]}</span></div></div><div class="planner-cta"><div><h2>${f[4]}</h2><p>${f[5]}</p></div><div><a class="btn btn-primary" href="${modPrefix}planificateur.html">${f[6]}</a></div></div><div class="planner-cta kx-featured"><div><h2>${(KWH[lang]||KWH.fr)[0]}</h2><p>${(KWH[lang]||KWH.fr)[1]}</p></div><div>${cfg.appUrl ? `<a class="btn btn-primary app-open-hero" href="${esc(cfg.appUrl)}" rel="noopener" target="_blank">${({fr:'Ouvrir l’app',en:'Open the app',de:'App öffnen',nl:'App openen',es:'Abrir la app',pt:'Abrir a app',it:'Apri l’app'})[lang]||'Open the app'} ↗</a> ` : ''}<a class="btn" href="${modPrefix}kalix-web.html">${(KWH[lang]||KWH.fr)[2]}</a></div></div></div></section>`;
    s = s.replace(/(<\/section>)(\s*<section class="section-tight" aria-labelledby="etat-title">)/, `$1\n${band}$2`);
    s = s.replace(/(<script src="[^"]*kalix-v2\.js[^"]*" defer><\/script>)/, `$1\n<script src="${P}assets/js/home-v2.js?v=${V}" defer></script>`);
  }
  if (rel.endsWith('index.html') && !s.includes('prism-bg') && s.includes('hero-grid')) s = s.replace(/(<div class="container hero-grid">)/, `$1${PRISM}`);
  s = s.replace(/\?v=[0-9a-z]+(?=")/g, '?v=' + V).replace(/data-v="[0-9a-z]+"/g, 'data-v="' + V + '"');
  s = s.replace('<meta name="theme-color" content="#F7F9FC">', '<meta name="theme-color" content="#0B0C0F">');
  if (cfg.siteUrl && !s.includes('rel="canonical"')) { const u = cfg.siteUrl.replace(/\/$/,'')+'/'+rel; s = s.replace('</title>', `</title>\n  <link rel="canonical" href="${u}">\n  <meta property="og:url" content="${u}">\n  <meta property="og:image" content="${cfg.siteUrl.replace(/\/$/,'')}/assets/img/og-kalix.png">`); }
  // ---- Compatibilité : navigateurs recommandés + installation (PWA), peu de texte
  if (/(^|\/)compatibilite\.html$/.test(rel) && !s.includes('kx-pwa')) {
    const T = {
      fr:{h:'KALIX Web, installable (PWA)',s:'Sans magasin d’apps : ajoutez-la à l’écran d’accueil.',rec:'Recommandé',tst:'En test',pc:'PC · Mac',ph:'Android',ip:'iPhone',how:'Installer',a:'Menu ⋮ → Installer l’application',i:'Partager → Sur l’écran d’accueil',d:'Icône « Installer » dans la barre d’adresse',n:'Testé sur base Chromium. Safari et Firefox : à confirmer.'},
      en:{h:'KALIX Web, installable (PWA)',s:'No app store: add it to your home screen.',rec:'Recommended',tst:'Testing',pc:'PC · Mac',ph:'Android',ip:'iPhone',how:'Install',a:'Menu ⋮ → Install app',i:'Share → Add to Home Screen',d:'“Install” icon in the address bar',n:'Tested on Chromium. Safari and Firefox: to be confirmed.'},
      de:{h:'KALIX Web, installierbar (PWA)',s:'Ohne App-Store: zum Startbildschirm hinzufügen.',rec:'Empfohlen',tst:'Im Test',pc:'PC · Mac',ph:'Android',ip:'iPhone',how:'Installieren',a:'Menü ⋮ → App installieren',i:'Teilen → Zum Home-Bildschirm',d:'„Installieren“-Symbol in der Adressleiste',n:'Auf Chromium getestet. Safari und Firefox: noch zu bestätigen.'},
      nl:{h:'KALIX Web, installeerbaar (PWA)',s:'Zonder app-store: voeg toe aan het beginscherm.',rec:'Aanbevolen',tst:'In test',pc:'PC · Mac',ph:'Android',ip:'iPhone',how:'Installeren',a:'Menu ⋮ → App installeren',i:'Delen → Zet op beginscherm',d:'Pictogram “Installeren” in de adresbalk',n:'Getest op Chromium. Safari en Firefox: nog te bevestigen.'},
      es:{h:'KALIX Web, instalable (PWA)',s:'Sin tienda de apps: añádela a la pantalla de inicio.',rec:'Recomendado',tst:'En pruebas',pc:'PC · Mac',ph:'Android',ip:'iPhone',how:'Instalar',a:'Menú ⋮ → Instalar aplicación',i:'Compartir → Añadir a pantalla de inicio',d:'Icono «Instalar» en la barra de direcciones',n:'Probado en Chromium. Safari y Firefox: por confirmar.'},
      pt:{h:'KALIX Web, instalável (PWA)',s:'Sem loja de apps: adicione ao ecrã inicial.',rec:'Recomendado',tst:'Em teste',pc:'PC · Mac',ph:'Android',ip:'iPhone',how:'Instalar',a:'Menu ⋮ → Instalar aplicação',i:'Partilhar → Adicionar ao ecrã principal',d:'Ícone «Instalar» na barra de endereço',n:'Testado em Chromium. Safari e Firefox: a confirmar.'},
      it:{h:'KALIX Web, installabile (PWA)',s:'Senza store: aggiungila alla schermata Home.',rec:'Consigliato',tst:'In test',pc:'PC · Mac',ph:'Android',ip:'iPhone',how:'Installa',a:'Menu ⋮ → Installa app',i:'Condividi → Aggiungi a Home',d:'Icona «Installa» nella barra degli indirizzi',n:'Testato su Chromium. Safari e Firefox: da confermare.'}}[lang] || null;
    if (T) {
      const B = [['C','Chrome',T.rec,T.pc+' · '+T.ph,1],['E','Edge',T.rec,T.pc+' · '+T.ph,1],['S','Safari',T.tst,T.ip+' · Mac',0],['F','Firefox',T.tst,T.pc+' · '+T.ph,0]];
      const St = [['📱',T.ph,T.a],['',T.ip,T.i],['💻',T.pc,T.d]];
      const sec = `<section class="section-tight kx-pwa"><div class="container"><h2>${esc(T.h)}</h2><p class="lead">${esc(T.s)}</p><div class="kx-pwa-grid">${B.map(x=>`<div class="kx-b ${x[4]?'ok':''}"><span class="kx-b-i" aria-hidden="true">${x[0]}</span><strong>${x[1]}</strong><span class="kx-b-s">${esc(x[2])}</span><small>${esc(x[3])}</small></div>`).join('')}</div><div class="kx-pwa-steps">${St.map((x,i)=>`<div class="kx-st"><span class="kx-st-n" aria-hidden="true">${i+1}</span><strong>${esc(x[1])}</strong><span>${esc(x[2])}</span></div>`).join('')}</div><p class="kx-note">${esc(T.n)}</p>${cfg.appUrl ? `<a class="btn btn-primary app-open-hero" href="${esc(cfg.appUrl)}" rel="noopener" target="_blank">${esc(T.how)} ↗</a>` : ''}</div></section>`;
      s = s.replace(/(<main[\s\S]*?<\/section>)/, `$1\n${sec}`);
    }
  }
  // ---- Lien visible vers l'application web (APP_URL) : en-tête, accueil, menu
  if (cfg.appUrl && !s.includes('app-open')) {
    const AO = {fr:'Ouvrir l’app',en:'Open the app',de:'App öffnen',nl:'App openen',es:'Abrir la app',pt:'Abrir a app',it:'Apri l’app'}[lang] || 'Open the app';
    const u = esc(cfg.appUrl);
    if (rel === 'index.html' || /^[a-z]{2}\/index\.html$/.test(rel)) s = s.replace(/(<a class="btn" href="simulateur.html">[^<]*<\/a>)/, `$1<a class="btn btn-primary app-open app-open-hero" href="${u}" rel="noopener" target="_blank">${AO} ↗</a>`);
  }
  if (s!==orig) { fs.writeFileSync(file,s); changed++; }
  if (rel==='404.html') continue;
  const title = ((s.match(/<title>([\s\S]*?)<\/title>/)||[])[1]||'').replace(/\s*[—|-]\s*KALIX.*$/,'').trim()||'KALIX';
  const desc = (s.match(/<meta name="description" content="([^"]*)"/)||[])[1]||'';
  const heads = [...s.matchAll(/<h[23][^>]*>([\s\S]*?)<\/h[23]>/g)].map(m=>strip(m[1])).join(' · ').slice(0,420);
  const isFrSim = lang === 'fr' && rel === 'simulateur.html';
  index.push({l:lang,u:rel,t:title.replace(/&amp;/g,'&'),d:desc.replace(/&amp;/g,'&').slice(0,150),k:isFrSim ? (heads + ' · ' + simNames) : heads});
}
fs.writeFileSync(path.join(ROOT,'assets/search-index.json'), JSON.stringify(index));
console.log('pages modifiées:',changed,'· entrées d’index:',index.length);
// Index des questions/réponses de la FAQ (une par langue), pour l'assistant local (assistant.js) :
// relu directement depuis les pages faq.html déjà générées, aucun contenu dupliqué/inventé.
{
  const faqIndex = [];
  for (const file of walk(ROOT)) {
    const rel = path.relative(ROOT, file).split(path.sep).join('/');
    if (!/(^|\/)faq\.html$/.test(rel)) continue;
    const s = fs.readFileSync(file, 'utf8');
    const lang = (s.match(/<html[^>]*lang="([a-z]{2})/) || [])[1] || 'fr';
    const u = rel;
    for (const m of s.matchAll(/<details data-filter-item[^>]*id="(q-[^"]*)"[^>]*><summary>([\s\S]*?)<\/summary>([\s\S]*?)<\/details>/g)) {
      faqIndex.push({ l: lang, u, id: m[1], q: strip(m[2]), a: strip(m[3]).slice(0, 400) });
    }
  }
  // En plus de la FAQ : les sections (h2 avec id) des pages de contenu, pour que l'assistant local connaisse
  // tout le site (pas seulement les questions FAQ) — toujours une relecture du HTML déjà généré, rien d'inventé.
  const CONTENT_FILES = new Set(['decouvrir.html','fonctionnalites.html','ia-kalix.html','banque-kalix.html','confidentialite-securite.html','compatibilite.html','aide.html','tutoriels.html','telechargement.html']);
  for (const file of walk(ROOT)) {
    const rel = path.relative(ROOT, file).split(path.sep).join('/');
    const base = rel.split('/').pop();
    if (!CONTENT_FILES.has(base)) continue;
    const s = fs.readFileSync(file, 'utf8');
    const lang = (s.match(/<html[^>]*lang="([a-z]{2})/) || [])[1] || 'fr';
    const mi = s.indexOf('<main'), mj = s.indexOf('</main>');
    if (mi < 0 || mj < 0) continue;
    const main = s.slice(mi, mj);
    const heads = [...main.matchAll(/<h2[^>]*\bid="([^"]+)"[^>]*>([\s\S]*?)<\/h2>/g)];
    for (let i = 0; i < heads.length; i++) {
      const h = heads[i];
      const start = h.index + h[0].length;
      const end = i + 1 < heads.length ? heads[i + 1].index : main.length;
      const body = strip(main.slice(start, end)).slice(0, 400);
      if (!body) continue;
      faqIndex.push({ l: lang, u: rel, id: h[1], q: strip(h[2]), a: body });
    }
  }
  fs.writeFileSync(path.join(ROOT,'assets/faq-index.json'), JSON.stringify(faqIndex));
  console.log('faq-index.json : ', faqIndex.length, 'entrées (', [...new Set(faqIndex.map(x=>x.l))].length, 'langues)');
}
// Sitemap + robots : uniquement si une URL réelle est définie dans _build/site.config.json (rien d'inventé).
if (cfg.siteUrl) {
  const u = cfg.siteUrl.replace(/\/$/, '');
  // URLs « propres » (sans index.html), cohérentes avec canonical/hreflang générés par build.mjs.
  const pretty = p => p === 'index.html' ? '' : p.replace(/(^|\/)index\.html$/, '$1');
  const urls = index.map(e => `<url><loc>${u}/${pretty(e.u)}</loc></url>`).join('');
  fs.writeFileSync(path.join(ROOT,'sitemap.xml'), `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">${urls}</urlset>\n`);
  fs.writeFileSync(path.join(ROOT,'robots.txt'), `User-agent: *\nAllow: /\nSitemap: ${u}/sitemap.xml\n`);
  console.log('sitemap.xml + robots.txt générés pour', u);
} else console.log('siteUrl vide : sitemap/canonical non générés (à renseigner dans _build/site.config.json puis relancer).');
// ---- PWA : manifeste, service worker, page hors ligne
{
  const mf = JSON.parse(fs.readFileSync(path.join(ROOT,'manifest.json'),'utf8'));
  Object.assign(mf, { id: './', name: 'KALIX', short_name: 'KALIX', display: 'standalone', orientation: 'any', background_color: '#0B0C0F', theme_color: '#0B0C0F', start_url: 'index.html?source=pwa', categories: ['finance','productivity','education'],
    shortcuts: [ { name: 'Simulateur', url: 'simulateur.html' }, { name: 'Laboratoire', url: 'laboratoire.html' }, { name: 'Planificateur', url: 'planificateur.html' } ].map(s => ({ ...s, icons: [{ src: 'assets/img/icon-192.png', sizes: '192x192', type: 'image/png' }] })) });
  mf.icons = [ { src: 'favicon.svg', sizes: 'any', type: 'image/svg+xml' }, { src: 'assets/img/icon-192.png', sizes: '192x192', type: 'image/png', purpose: 'any' }, { src: 'assets/img/icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'any' }, { src: 'assets/img/icon-512.png', sizes: '512x512', type: 'image/png', purpose: 'maskable' } ];
  fs.writeFileSync(path.join(ROOT,'manifest.json'), JSON.stringify(mf, null, 2));
  const msgs = { fr: ['Hors ligne','Cette page n’est pas encore enregistrée. Reconnectez-vous puis réessayez.','Retour à l’accueil'], en: ['Offline','This page is not saved yet. Reconnect and try again.','Back to home'], de: ['Offline','Diese Seite ist noch nicht gespeichert. Verbinden Sie sich erneut und versuchen Sie es noch einmal.','Zur Startseite'], nl: ['Offline','Deze pagina is nog niet opgeslagen. Maak opnieuw verbinding en probeer het nog eens.','Terug naar home'], es: ['Sin conexión','Esta página aún no está guardada. Vuelve a conectarte e inténtalo de nuevo.','Volver al inicio'], pt: ['Sem ligação','Esta página ainda não está guardada. Volte a ligar-se e tente de novo.','Voltar ao início'], it: ['Offline','Questa pagina non è ancora salvata. Riconnettiti e riprova.','Torna alla home'] };
  const off = `<!DOCTYPE html><html lang="fr"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><meta name="robots" content="noindex"><title>KALIX</title><link rel="icon" href="favicon.svg"><style>html{color-scheme:dark}body{margin:0;min-height:100vh;display:grid;place-content:center;justify-items:center;gap:14px;background:#0B0C0F;color:#F2EFE8;font:16px system-ui,sans-serif;text-align:center;padding:24px}img{width:84px}a{color:#D8B878}h1{margin:0}</style></head><body><img src="assets/img/logo.svg" alt="KALIX"><h1 id="t"></h1><p id="m" style="max-width:420px;color:#B8B4AA"></p><a id="a" href="index.html"></a><script src="assets/js/offline.js"></script></body></html>`;
  fs.writeFileSync(path.join(ROOT,'offline.html'), off);
  fs.writeFileSync(path.join(ROOT,'assets/js/offline.js'), `(function(){var M=${JSON.stringify(msgs)},l=(navigator.language||'fr').slice(0,2),x=M[l]||M.fr;document.documentElement.lang=M[l]?l:'fr';document.getElementById('t').textContent=x[0];document.getElementById('m').textContent=x[1];document.getElementById('a').textContent=x[2];})();`);
  const sw = `/* KALIX — service worker généré. Pages : réseau d'abord, copie locale en secours ; ressources : cache d'abord. */
const V = 'kalix-${V}', CORE = ['index.html','offline.html','simulateur.html','laboratoire.html','planificateur.html','favicon.svg','assets/img/logo.svg','assets/img/icon-192.png'];
self.addEventListener('install', e => { e.waitUntil(caches.open(V).then(c => Promise.allSettled(CORE.map(u => c.add(u)))).then(() => self.skipWaiting())); });
self.addEventListener('activate', e => { e.waitUntil(caches.keys().then(k => Promise.all(k.filter(x => x !== V).map(x => caches.delete(x)))).then(() => self.clients.claim())); });
self.addEventListener('fetch', e => {
  const r = e.request; if (r.method !== 'GET') return; const u = new URL(r.url); if (u.origin !== location.origin) return;
  if (r.mode === 'navigate') { e.respondWith(fetch(r).then(res => { const cp = res.clone(); caches.open(V).then(c => c.put(r, cp)); return res; }).catch(() => caches.match(r).then(m => m || caches.match('offline.html')))); return; }
  e.respondWith(caches.match(r).then(m => m || fetch(r).then(res => { if (res.ok) { const cp = res.clone(); caches.open(V).then(c => c.put(r, cp)); } return res; })));
});
`;
  fs.writeFileSync(path.join(ROOT,'sw.js'), sw);
  const hp = path.join(ROOT,'_headers'); let h = fs.readFileSync(hp,'utf8'); if (!h.includes('/sw.js')) fs.writeFileSync(hp, h.replace('/assets/*', '/sw.js\n  Cache-Control: no-cache\n  Service-Worker-Allowed: /\n\n/manifest.json\n  Cache-Control: public, max-age=3600\n\n/assets/*'));
}

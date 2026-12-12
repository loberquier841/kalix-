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
export const P = {
 'comptes-transactions': {
  fr:['Comptes et transactions','Organiser ses comptes et suivre chaque mouvement, sur son appareil.',['Regrouper plusieurs comptes avec leur solde et leur devise.','Saisir revenus, dépenses et virements, avec catégories.','Importer et exporter ses transactions au format CSV.']],
  en:['Accounts and transactions','Organise your accounts and track every movement, on your own device.',['Group several accounts with their balance and currency.','Record income, expenses and transfers, with categories.','Import and export your transactions as CSV.']],
  de:['Konten und Transaktionen','Konten ordnen und jede Bewegung verfolgen, auf dem eigenen Gerät.',['Mehrere Konten mit Saldo und Währung bündeln.','Einnahmen, Ausgaben und Überweisungen mit Kategorien erfassen.','Transaktionen als CSV importieren und exportieren.']],
  nl:['Rekeningen en transacties','Rekeningen ordenen en elke beweging volgen, op uw eigen toestel.',['Meerdere rekeningen met saldo en valuta groeperen.','Inkomsten, uitgaven en overboekingen vastleggen, met categorieën.','Transacties als CSV importeren en exporteren.']],
  es:['Cuentas y transacciones','Organiza tus cuentas y sigue cada movimiento, en tu propio dispositivo.',['Agrupar varias cuentas con su saldo y su moneda.','Registrar ingresos, gastos y transferencias, con categorías.','Importar y exportar las transacciones en CSV.']],
  pt:['Contas e transações','Organize as suas contas e acompanhe cada movimento, no seu próprio dispositivo.',['Agrupar várias contas com o respetivo saldo e moeda.','Registar receitas, despesas e transferências, com categorias.','Importar e exportar transações em CSV.']],
  it:['Conti e transazioni','Organizza i tuoi conti e segui ogni movimento, sul tuo dispositivo.',['Raggruppare più conti con saldo e valuta.','Registrare entrate, spese e bonifici, con categorie.','Importare ed esportare le transazioni in CSV.']] },
 'budgets': {
  fr:['Budgets','Fixer des limites par catégorie et voir, en un coup d’œil, ce qu’il reste.',['Définir un budget mensuel par catégorie de dépenses.','Comparer le dépensé au prévu, avec un signalement des dépassements.','Garder l’historique pour repérer les mois difficiles.']],
  en:['Budgets','Set limits per category and see at a glance what is left.',['Define a monthly budget per spending category.','Compare spent against planned, with overspending flagged.','Keep history to spot difficult months.']],
  de:['Budgets','Grenzen je Kategorie festlegen und auf einen Blick sehen, was übrig ist.',['Ein Monatsbudget je Ausgabenkategorie definieren.','Ausgegebenes mit Geplantem vergleichen, Überschreitungen werden markiert.','Verlauf behalten, um schwierige Monate zu erkennen.']],
  nl:['Budgetten','Limieten per categorie instellen en in één oogopslag zien wat er overblijft.',['Een maandbudget per uitgavencategorie bepalen.','Uitgegeven bedrag met het geplande vergelijken, overschrijdingen worden gemarkeerd.','Geschiedenis bewaren om moeilijke maanden te herkennen.']],
  es:['Presupuestos','Fijar límites por categoría y ver de un vistazo lo que queda.',['Definir un presupuesto mensual por categoría de gasto.','Comparar lo gastado con lo previsto, con aviso de excesos.','Conservar el historial para detectar los meses difíciles.']],
  pt:['Orçamentos','Definir limites por categoria e ver, de relance, o que resta.',['Definir um orçamento mensal por categoria de despesa.','Comparar o gasto com o previsto, com aviso de excessos.','Manter o histórico para identificar os meses difíceis.']],
  it:['Budget','Fissare limiti per categoria e vedere a colpo d’occhio cosa resta.',['Definire un budget mensile per categoria di spesa.','Confrontare il speso con il previsto, con segnalazione dei superamenti.','Conservare lo storico per riconoscere i mesi difficili.']] },
 'epargne': {
  fr:['Épargne et objectifs','Se fixer un objectif, suivre sa progression et savoir où l’on en est.',['Créer plusieurs objectifs avec un montant cible et une date.','Suivre les contributions et la progression de chacun.','Estimer le temps restant avec les simulateurs du laboratoire.']],
  en:['Savings and goals','Set a goal, track progress and know where you stand.',['Create several goals with a target amount and a date.','Track contributions and progress for each one.','Estimate the time left with the lab’s simulators.']],
  de:['Sparen und Ziele','Ein Ziel setzen, den Fortschritt verfolgen und wissen, wo man steht.',['Mehrere Ziele mit Zielbetrag und Datum anlegen.','Einzahlungen und Fortschritt jedes Ziels verfolgen.','Die verbleibende Zeit mit den Simulatoren des Labors schätzen.']],
  nl:['Sparen en doelen','Een doel stellen, de voortgang volgen en weten waar u staat.',['Meerdere doelen met streefbedrag en datum aanmaken.','Stortingen en voortgang van elk doel volgen.','De resterende tijd schatten met de simulatoren van het lab.']],
  es:['Ahorro y objetivos','Fijarse un objetivo, seguir el progreso y saber en qué punto se está.',['Crear varios objetivos con importe meta y fecha.','Seguir las aportaciones y el progreso de cada uno.','Estimar el tiempo restante con los simuladores del laboratorio.']],
  pt:['Poupança e objetivos','Definir um objetivo, acompanhar o progresso e saber em que ponto se está.',['Criar vários objetivos com montante alvo e data.','Acompanhar as contribuições e o progresso de cada um.','Estimar o tempo restante com os simuladores do laboratório.']],
  it:['Risparmio e obiettivi','Darsi un obiettivo, seguire i progressi e sapere a che punto si è.',['Creare più obiettivi con importo target e data.','Seguire i versamenti e i progressi di ciascuno.','Stimare il tempo rimanente con i simulatori del laboratorio.']] },
 'statistiques': {
  fr:['Statistiques','Comprendre où va l’argent grâce à des graphiques clairs et honnêtes.',['Voir la répartition des dépenses par catégorie.','Comparer les mois entre eux et repérer les tendances.','Exporter un rapport pour le garder ou l’imprimer.']],
  en:['Statistics','Understand where the money goes with clear, honest charts.',['See spending split by category.','Compare months and spot trends.','Export a report to keep or print.']],
  de:['Statistiken','Verstehen, wohin das Geld fließt, mit klaren und ehrlichen Diagrammen.',['Die Verteilung der Ausgaben nach Kategorie sehen.','Monate vergleichen und Trends erkennen.','Einen Bericht zum Aufbewahren oder Drucken exportieren.']],
  nl:['Statistieken','Begrijpen waar het geld heen gaat met duidelijke, eerlijke grafieken.',['De verdeling van uitgaven per categorie zien.','Maanden vergelijken en trends herkennen.','Een rapport exporteren om te bewaren of af te drukken.']],
  es:['Estadísticas','Entender adónde va el dinero con gráficos claros y honestos.',['Ver el reparto de los gastos por categoría.','Comparar los meses entre sí y detectar tendencias.','Exportar un informe para guardarlo o imprimirlo.']],
  pt:['Estatísticas','Perceber para onde vai o dinheiro com gráficos claros e honestos.',['Ver a distribuição das despesas por categoria.','Comparar os meses entre si e identificar tendências.','Exportar um relatório para guardar ou imprimir.']],
  it:['Statistiche','Capire dove va il denaro con grafici chiari e onesti.',['Vedere la ripartizione delle spese per categoria.','Confrontare i mesi e riconoscere le tendenze.','Esportare un report da conservare o stampare.']] },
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
      .replace(/<details class="lang-switch">[\s\S]*?<\/details>/, m => m.replace(/faq\.html/g, slug + '.html'));
    fs.writeFileSync(path.join(dir, slug + '.html'), html);
    out.push(`${lang}/${slug}`);
  }
}
return out.length;
}

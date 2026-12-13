/* KALIX — Démonstration interactive (données 100 % fictives).
   Reprend et étend les modules de l’ancienne page de maquettes :
   tableau de bord, opérations, factures et échéances, enveloppes, objectifs, abonnements, statistiques, documents.
   Persistance facultative dans ce navigateur (clé kalix_demo_v1), séparée de toute autre donnée. */
(function () {
  'use strict';
  var d = document, SITE = window.KALIX_SITE, CH = window.KALIX_CHART;
  if (!SITE || !CH) return;
  var esc = SITE.esc, toast = SITE.toast, store = SITE.store, KEY = 'kalix_demo_v1';
  var root = d.getElementById('demo-app'); if (!root) return;

  /* ---------------------------------------------- Utilitaires */
  var nf = new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR' });
  function eur(c) { return nf.format(c / 100); }
  function toC(v) { var n = parseFloat(String(v).replace(/\s/g, '').replace(',', '.')); return isFinite(n) ? Math.round(n * 100) : NaN; }
  function uid() { return Math.random().toString(36).slice(2, 9) + Date.now().toString(36).slice(-3); }
  function iso(dt) { return dt.getFullYear() + '-' + String(dt.getMonth() + 1).padStart(2, '0') + '-' + String(dt.getDate()).padStart(2, '0'); }
  function parse(s) { var p = String(s).split('-').map(Number); return new Date(p[0], p[1] - 1, p[2]); }
  var MOIS = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  var dfmt = new Intl.DateTimeFormat('fr-FR', { day: 'numeric', month: 'short', year: 'numeric' });
  function fdate(s) { var x = parse(s); return isNaN(x) ? '—' : dfmt.format(x); }
  function ym(s) { return String(s).slice(0, 7); }
  function norm(s) { return String(s).toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''); }
  var CATS = ['Alimentation', 'Logement', 'Transport', 'Loisirs', 'Santé', 'Factures', 'Abonnements', 'Shopping', 'Revenus', 'Épargne', 'Autre'];
  var COLORS = [['blue', 'Bleu'], ['gold', 'Or'], ['green', 'Vert'], ['red', 'Rouge'], ['violet', 'Violet'], ['teal', 'Bleu canard'], ['slate', 'Ardoise']];
  var COLORHEX = { blue: '#2453C7', gold: '#C68A1E', green: '#0F7A47', red: '#B42318', violet: '#6B4FBB', teal: '#0E7490', slate: '#475569' };

  /* ---------------------------------------------- Données fictives initiales (relatives au mois courant) */
  function seed() {
    var now = new Date(), y = now.getFullYear(), m = now.getMonth(), at = function (mo, day) { var dt = new Date(y, m - mo, 1); dt.setDate(Math.min(day, new Date(dt.getFullYear(), dt.getMonth() + 1, 0).getDate())); return iso(dt); };
    var A = 'acc-courant', B = 'acc-livret', Cc = 'acc-commun', tx = [];
    for (var k = 0; k < 6; k++) {
      tx.push({ id: uid(), date: at(k, 1), label: 'Salaire (fictif)', cat: 'Revenus', acc: A, amt: 245000 });
      tx.push({ id: uid(), date: at(k, 3), label: 'Loyer', cat: 'Logement', acc: A, amt: -78000 });
      tx.push({ id: uid(), date: at(k, 6), label: 'Supermarché', cat: 'Alimentation', acc: A, amt: -(8400 + k * 530) });
      tx.push({ id: uid(), date: at(k, 13), label: 'Marché du samedi', cat: 'Alimentation', acc: Cc, amt: -(3600 + (k % 3) * 410) });
      tx.push({ id: uid(), date: at(k, 20), label: 'Supermarché', cat: 'Alimentation', acc: A, amt: -(9200 - k * 300) });
      tx.push({ id: uid(), date: at(k, 8), label: 'Abonnement transports', cat: 'Transport', acc: A, amt: -7500 });
      tx.push({ id: uid(), date: at(k, 10), label: 'Électricité', cat: 'Factures', acc: A, amt: -(6800 + (k % 2) * 1200) });
      tx.push({ id: uid(), date: at(k, 15), label: 'Box internet', cat: 'Abonnements', acc: A, amt: -3499 });
      tx.push({ id: uid(), date: at(k, 18), label: k % 2 ? 'Cinéma' : 'Restaurant', cat: 'Loisirs', acc: A, amt: -(k % 2 ? 2400 : 5600) });
      tx.push({ id: uid(), date: at(k, 25), label: 'Virement vers livret', cat: 'Épargne', acc: A, amt: -20000 });
      tx.push({ id: uid(), date: at(k, 25), label: 'Virement depuis compte courant', cat: 'Épargne', acc: B, amt: 20000 });
      if (k % 3 === 1) tx.push({ id: uid(), date: at(k, 22), label: 'Pharmacie', cat: 'Santé', acc: A, amt: -1890 });
      if (k === 0) tx.push({ id: uid(), date: at(0, 12), label: 'Librairie', cat: 'Shopping', acc: A, amt: -3290 });
    }
    var today = iso(now);
    tx = tx.filter(function (t) { return t.date <= today; });
    return {
      v: 1,
      accounts: [{ id: A, name: 'Compte courant (fictif)', color: 'blue', init: 52000 }, { id: B, name: 'Livret d’épargne (fictif)', color: 'green', init: 180000 }, { id: Cc, name: 'Compte commun (fictif)', color: 'gold', init: 40000 }],
      tx: tx,
      budgets: [{ id: uid(), cat: 'Alimentation', limit: 42000 }, { id: uid(), cat: 'Loisirs', limit: 15000 }, { id: uid(), cat: 'Transport', limit: 9000 }, { id: uid(), cat: 'Shopping', limit: 6000 }, { id: uid(), cat: 'Santé', limit: 4000 }],
      goals: [{ id: uid(), name: 'Réserve de sécurité', target: 300000, current: 180000 }, { id: uid(), name: 'Ordinateur portable', target: 120000, current: 45000 }, { id: uid(), name: 'Vacances d’été', target: 150000, current: 62000 }],
      bills: [{ id: uid(), name: 'Fournisseur d’énergie', amt: 7400, due: at(-1, 10), kind: 'Facture', paid: false }, { id: uid(), name: 'Opérateur télécom', amt: 3499, due: at(-1, 15), kind: 'Abonnement', paid: false }, { id: uid(), name: 'Assurance habitation', amt: 16500, due: at(-2, 5), kind: 'Facture', paid: false }, { id: uid(), name: 'Vidéo à la demande', amt: 1349, due: at(-1, 5), kind: 'Abonnement', paid: false }, { id: uid(), name: 'Musique en ligne', amt: 1099, due: at(-1, 12), kind: 'Abonnement', paid: false }, { id: uid(), name: 'Mutuelle santé', amt: 4200, due: at(0, 2), kind: 'Facture', paid: true }],
      docs: [{ id: uid(), name: 'Justificatif_domicile_exemple.pdf', size: '1,2 Mo', date: at(0, 1) }, { id: uid(), name: 'Facture_energie_exemple.pdf', size: '850 Ko', date: at(1, 28) }, { id: uid(), name: 'Contrat_assurance_exemple.pdf', size: '2,4 Mo', date: at(4, 12) }]
    };
  }
  var S = store.get(KEY, null);
  if (!S || S.v !== 1 || !Array.isArray(S.accounts)) S = seed();
  function save() { store.set(KEY, S); }
  var view = 'dashboard', month = ym(iso(new Date())), txFilter = { q: '', cat: 'all', acc: 'all', type: 'all', sort: 'date-desc' };

  function accName(id) { var a = S.accounts.filter(function (x) { return x.id === id; })[0]; return a ? a.name : 'Compte supprimé'; }
  function accColor(id) { var a = S.accounts.filter(function (x) { return x.id === id; })[0]; return a ? a.color : 'slate'; }
  function balance(id) { var a = S.accounts.filter(function (x) { return x.id === id; })[0]; return (a ? a.init : 0) + S.tx.filter(function (t) { return t.acc === id; }).reduce(function (s, t) { return s + t.amt; }, 0); }
  function monthTx(m) { return S.tx.filter(function (t) { return ym(t.date) === m; }); }
  function isTransfer(t) { return t.cat === 'Épargne' && /virement/i.test(t.label); }
  function spentIn(cat, m) { return -monthTx(m).filter(function (t) { return t.cat === cat && t.amt < 0; }).reduce(function (s, t) { return s + t.amt; }, 0); }
  function monthsList() { var set = {}; S.tx.forEach(function (t) { set[ym(t.date)] = 1; }); set[ym(iso(new Date()))] = 1; return Object.keys(set).sort().reverse(); }
  function mlabel(m) { var p = m.split('-'); return MOIS[Number(p[1]) - 1] + ' ' + p[0]; }

  /* ---------------------------------------------- Structure */
  var NAV = [['dashboard', 'Tableau de bord', '<path d="M4 13h6V4H4zM14 20h6v-9h-6zM14 4h6v4h-6zM4 20h6v-4H4z"/>'], ['accounts', 'Comptes', '<rect x="3" y="6" width="18" height="13" rx="2"/><path d="M3 10h18"/>'], ['tx', 'Opérations', '<path d="M7 7h13M7 12h13M7 17h13M3 7h.01M3 12h.01M3 17h.01"/>'], ['budgets', 'Enveloppes', '<path d="M3 7l9 6 9-6M3 7v10h18V7"/>'], ['goals', 'Objectifs', '<circle cx="12" cy="12" r="8"/><circle cx="12" cy="12" r="3"/>'], ['bills', 'Échéances', '<rect x="4" y="5" width="16" height="15" rx="2"/><path d="M8 3v4M16 3v4M4 10h16"/>'], ['stats', 'Statistiques', '<path d="M4 19V9M10 19V5M16 19v-7M22 19H2"/>'], ['docs', 'Documents', '<path d="M7 3h7l5 5v13H7z"/><path d="M14 3v5h5"/>']];
  root.innerHTML = '<div class="demo-banner" role="note"><span><strong>DÉMONSTRATION</strong> — interface fictive, données inventées. Ce n’est pas l’application KALIX et rien n’est relié à une banque.</span><span class="row"><button type="button" class="btn btn-sm" id="demo-tour">Visite guidée</button><button type="button" class="btn btn-sm btn-danger" id="demo-reset">Réinitialiser la démo</button></span></div>' +
    '<div class="demo-shell"><aside class="demo-side" aria-label="Navigation de la démonstration"><span class="brand"><span class="brand-mark" aria-hidden="true">K</span><span class="brand-word">KALIX <span class="brand-sub">démo</span></span></span><ul class="demo-nav" id="demo-nav">' + NAV.map(function (n) { return '<li><button type="button" data-view="' + n[0] + '"><svg class="icon" viewBox="0 0 24 24" aria-hidden="true">' + n[2] + '</svg>' + n[1] + '</button></li>'; }).join('') + '</ul></aside>' +
    '<div class="demo-main"><div class="demo-top"><h2 id="demo-title" tabindex="-1"></h2><div class="field search demo-search"><label class="visually-hidden" for="demo-q">Rechercher dans la démonstration</label><svg class="icon" viewBox="0 0 24 24" aria-hidden="true"><circle cx="11" cy="11" r="7"/><path d="M21 21l-4.3-4.3"/></svg><input class="input" type="search" id="demo-q" placeholder="Rechercher (opérations, comptes, objectifs…)" autocomplete="off"></div></div><div id="demo-view" aria-live="polite"></div></div></div>' +
    '<p class="small muted" style="margin-top:12px">Vos modifications fictives sont conservées dans ce navigateur (clé <code>' + KEY + '</code>) pour que vous puissiez revenir plus tard. « Réinitialiser la démo » efface tout et restaure l’exemple.</p>';
  var V = d.getElementById('demo-view'), title = d.getElementById('demo-title'), q = d.getElementById('demo-q');

  function applyView(v, focus) { view = v; d.querySelectorAll('#demo-nav [data-view]').forEach(function (b) { b.setAttribute('aria-current', String(b.getAttribute('data-view') === v)); }); render(); if (focus) title.focus(); }
  function setView(v, focus) {
    if (v === view || !d.startViewTransition || SITE.reduceMotion()) { applyView(v, focus); return; }
    d.startViewTransition(function () { applyView(v, focus); });
  }
  d.getElementById('demo-nav').addEventListener('click', function (e) { var b = e.target.closest('[data-view]'); if (b) { q.value = ''; setView(b.getAttribute('data-view'), true); } });
  q.addEventListener('input', function () { if (q.value.trim()) { view = 'search'; d.querySelectorAll('#demo-nav [data-view]').forEach(function (b) { b.setAttribute('aria-current', 'false'); }); } else if (view === 'search') view = 'dashboard'; render(); });

  /* ---------------------------------------------- Rendu */
  function monthSelect() { return '<div class="field" style="max-width:240px"><label for="demo-month">Mois affiché</label><select class="input" id="demo-month">' + monthsList().map(function (m) { return '<option value="' + m + '"' + (m === month ? ' selected' : '') + '>' + mlabel(m) + '</option>'; }).join('') + '</select></div>'; }
  function txRow(t) { var pos = t.amt > 0; return '<div class="demo-item"><span class="dot c-' + esc(accColor(t.acc)) + '" aria-hidden="true">' + esc(t.cat.charAt(0)) + '</span><div style="min-width:0"><div style="font-weight:650;overflow-wrap:anywhere">' + esc(t.label) + '</div><div class="meta">' + esc(t.cat) + ' · ' + esc(accName(t.acc)) + ' · ' + fdate(t.date) + '</div></div><span class="amt ' + (pos ? 'pos' : 'neg') + '">' + (pos ? '+' : '−') + ' ' + eur(Math.abs(t.amt)).replace('-', '') + '<span class="visually-hidden">' + (pos ? ' (entrée)' : ' (sortie)') + '</span></span><span class="acts"><button type="button" class="btn btn-sm btn-ghost" data-edit-tx="' + t.id + '" aria-label="Modifier ' + esc(t.label) + '">Modifier</button><button type="button" class="btn btn-sm btn-ghost btn-danger" data-del-tx="' + t.id + '" aria-label="Supprimer ' + esc(t.label) + '">Supprimer</button></span></div>'; }
  function progress(cur, max, label) { var pct = max > 0 ? cur / max * 100 : 0, over = cur > max; return '<div class="progress' + (over ? ' over' : '') + '" role="progressbar" aria-label="' + esc(label) + '" aria-valuemin="0" aria-valuemax="100" aria-valuenow="' + Math.round(Math.min(100, pct)) + '"><span style="width:' + Math.min(100, pct).toFixed(1) + '%"></span></div>'; }

  function render() {
    var T = { dashboard: 'Tableau de bord', accounts: 'Comptes', tx: 'Opérations', budgets: 'Enveloppes budgétaires', goals: 'Objectifs d’épargne', bills: 'Échéances et abonnements', stats: 'Statistiques', docs: 'Documents', search: 'Recherche' };
    title.textContent = T[view];
    ({ dashboard: rDash, accounts: rAcc, tx: rTx, budgets: rBud, goals: rGoals, bills: rBills, stats: rStats, docs: rDocs, search: rSearch })[view]();
    var ms = d.getElementById('demo-month'); if (ms) ms.addEventListener('change', function () { month = ms.value; render(); });
  }

  function rDash() {
    var mt = monthTx(month).filter(function (t) { return !isTransfer(t); }), inc = mt.filter(function (t) { return t.amt > 0; }).reduce(function (s, t) { return s + t.amt; }, 0), out = -mt.filter(function (t) { return t.amt < 0; }).reduce(function (s, t) { return s + t.amt; }, 0), tot = S.accounts.reduce(function (s, a) { return s + balance(a.id); }, 0);
    var recent = S.tx.slice().sort(function (a, b) { return b.date < a.date ? -1 : b.date > a.date ? 1 : 0; }).slice(0, 5), upcoming = S.bills.filter(function (b) { return !b.paid; }).sort(function (a, b) { return a.due < b.due ? -1 : 1; }).slice(0, 4);
    V.innerHTML = '<div class="row-between" style="margin-bottom:14px">' + monthSelect() + '<div class="row"><button type="button" class="btn btn-primary btn-sm" data-new-tx>+ Nouvelle opération</button><button type="button" class="btn btn-sm" data-goto="budgets">Voir les enveloppes</button></div></div>' +
      '<div class="kpi-grid" id="tour-kpis"><div class="kpi main"><div class="kpi-label">Solde de tous les comptes</div><div class="kpi-value">' + eur(tot) + '</div><div class="kpi-hint">' + S.accounts.length + ' compte(s) fictif(s)</div></div><div class="kpi pos"><div class="kpi-label">Revenus — ' + mlabel(month) + '</div><div class="kpi-value">' + eur(inc) + '</div></div><div class="kpi"><div class="kpi-label">Dépenses — ' + mlabel(month) + '</div><div class="kpi-value">' + eur(out) + '</div></div><div class="kpi ' + (inc - out >= 0 ? 'pos' : 'neg') + '"><div class="kpi-label">Capacité d’épargne</div><div class="kpi-value">' + eur(inc - out) + '</div><div class="kpi-hint">Hors virements internes</div></div></div>' +
      '<div class="chart-grid"><div class="card card-flat chart-card" id="ch-cat"></div><div class="card card-flat chart-card" id="ch-bal"></div></div>' +
      '<div class="grid grid-2" style="margin-top:8px"><div><h3 style="font-size:1rem">Dernières opérations</h3><div class="demo-list">' + (recent.map(txRow).join('') || '<div class="empty">Aucune opération.</div>') + '</div></div><div><h3 style="font-size:1rem">Prochaines échéances</h3><div class="demo-list">' + (upcoming.map(function (b) { return '<div class="demo-item"><span class="dot c-slate" aria-hidden="true">' + (b.kind === 'Facture' ? 'F' : 'A') + '</span><div><div style="font-weight:650">' + esc(b.name) + '</div><div class="meta">' + esc(b.kind) + ' · échéance ' + fdate(b.due) + '</div></div><span class="amt">' + eur(b.amt) + '</span><span></span></div>'; }).join('') || '<div class="empty">Aucune échéance à venir.</div>') + '</div>' +
      '<h3 style="font-size:1rem;margin-top:18px">Objectifs</h3>' + S.goals.slice(0, 3).map(function (g) { return '<div style="margin-bottom:12px"><div class="row-between small"><strong>' + esc(g.name) + '</strong><span class="num">' + eur(g.current) + ' / ' + eur(g.target) + '</span></div>' + progress(g.current, g.target, 'Progression ' + g.name) + '</div>'; }).join('') + '</div></div>';
    var cats = {}; mt.filter(function (t) { return t.amt < 0; }).forEach(function (t) { cats[t.cat] = (cats[t.cat] || 0) - t.amt; });
    var ck = Object.keys(cats).sort(function (a, b) { return cats[b] - cats[a]; });
    CH.render(d.getElementById('ch-cat'), { type: 'donut', title: 'Dépenses par catégorie — ' + mlabel(month), labels: ck, series: [{ name: 'Dépenses', data: ck.map(function (k) { return cats[k]; }) }], unit: 'money' });
    var ml = monthsList().slice(0, 6).reverse(), now = S.accounts.reduce(function (s, a) { return s + a.init; }, 0), pts = [];
    var allMonths = monthsList().slice().reverse(); var running = now, map = {}; allMonths.forEach(function (m) { running += monthTx(m).reduce(function (s, t) { return s + t.amt; }, 0); map[m] = running; });
    ml.forEach(function (m) { pts.push(map[m]); });
    CH.render(d.getElementById('ch-bal'), { type: 'line', title: 'Solde total en fin de mois', labels: ml.map(function (m) { return mlabel(m).replace(/^(\S{3,4})\S*/, '$1.'); }), series: [{ name: 'Solde total', data: pts }], unit: 'money' });
  }

  function rAcc() {
    V.innerHTML = '<p><button type="button" class="btn btn-primary btn-sm" data-new-acc>+ Nouveau compte fictif</button></p><div class="grid grid-3">' + S.accounts.map(function (a) { var n = S.tx.filter(function (t) { return t.acc === a.id; }).length; return '<article class="card"><div class="row-between"><h3 style="margin:0;font-size:1.05rem"><span class="acc-color c-' + esc(a.color) + '" aria-hidden="true"></span>' + esc(a.name) + '</h3></div><p class="kpi-value" style="margin:10px 0">' + eur(balance(a.id)) + '</p><p class="small muted">Solde initial ' + eur(a.init) + ' · ' + n + ' opération(s)</p><div class="row"><button type="button" class="btn btn-sm" data-edit-acc="' + a.id + '">Modifier</button><button type="button" class="btn btn-sm" data-filter-acc="' + a.id + '">Voir les opérations</button><button type="button" class="btn btn-sm btn-danger" data-del-acc="' + a.id + '">Supprimer</button></div></article>'; }).join('') + '</div>' + (S.accounts.length ? '' : '<div class="empty">Aucun compte. Créez-en un pour commencer.</div>');
  }

  function rTx() {
    var f = txFilter, qq = norm(f.q), list = S.tx.filter(function (t) { return (f.cat === 'all' || t.cat === f.cat) && (f.acc === 'all' || t.acc === f.acc) && (f.type === 'all' || (f.type === 'in' ? t.amt > 0 : t.amt < 0)) && (!qq || norm(t.label + ' ' + t.cat).indexOf(qq) >= 0); });
    var sorters = { 'date-desc': function (a, b) { return a.date < b.date ? 1 : a.date > b.date ? -1 : 0; }, 'date-asc': function (a, b) { return a.date < b.date ? -1 : a.date > b.date ? 1 : 0; }, 'amt-desc': function (a, b) { return Math.abs(b.amt) - Math.abs(a.amt); }, 'amt-asc': function (a, b) { return Math.abs(a.amt) - Math.abs(b.amt); }, 'label': function (a, b) { return a.label.localeCompare(b.label, 'fr'); } };
    list.sort(sorters[f.sort]);
    var sumIn = list.filter(function (t) { return t.amt > 0; }).reduce(function (s, t) { return s + t.amt; }, 0), sumOut = list.filter(function (t) { return t.amt < 0; }).reduce(function (s, t) { return s - t.amt; }, 0);
    V.innerHTML = '<div class="row-between" style="margin-bottom:12px"><button type="button" class="btn btn-primary btn-sm" data-new-tx>+ Nouvelle opération</button><span class="small muted" aria-live="polite">' + list.length + ' opération(s) · entrées ' + eur(sumIn) + ' · sorties ' + eur(sumOut) + '</span></div>' +
      '<div class="demo-filters"><div class="field"><label for="tf-q">Rechercher</label><input class="input" type="search" id="tf-q" value="' + esc(f.q) + '" placeholder="Libellé…"></div><div class="field"><label for="tf-cat">Catégorie</label><select class="input" id="tf-cat"><option value="all">Toutes</option>' + CATS.map(function (c) { return '<option' + (f.cat === c ? ' selected' : '') + '>' + c + '</option>'; }).join('') + '</select></div><div class="field"><label for="tf-acc">Compte</label><select class="input" id="tf-acc"><option value="all">Tous</option>' + S.accounts.map(function (a) { return '<option value="' + a.id + '"' + (f.acc === a.id ? ' selected' : '') + '>' + esc(a.name) + '</option>'; }).join('') + '</select></div><div class="field"><label for="tf-type">Type</label><select class="input" id="tf-type"><option value="all">Entrées et sorties</option><option value="in"' + (f.type === 'in' ? ' selected' : '') + '>Entrées</option><option value="out"' + (f.type === 'out' ? ' selected' : '') + '>Sorties</option></select></div><div class="field"><label for="tf-sort">Trier par</label><select class="input" id="tf-sort">' + [['date-desc', 'Date (récent d’abord)'], ['date-asc', 'Date (ancien d’abord)'], ['amt-desc', 'Montant (plus grand)'], ['amt-asc', 'Montant (plus petit)'], ['label', 'Libellé (A→Z)']].map(function (o) { return '<option value="' + o[0] + '"' + (f.sort === o[0] ? ' selected' : '') + '>' + o[1] + '</option>'; }).join('') + '</select></div></div>' +
      '<div class="demo-list">' + (list.map(txRow).join('') || '<div class="empty">Aucune opération ne correspond aux filtres.</div>') + '</div>';
    ['q', 'cat', 'acc', 'type', 'sort'].forEach(function (k) { var e = d.getElementById('tf-' + k); e.addEventListener(k === 'q' ? 'input' : 'change', function () { txFilter[k] = e.value; var pos = k === 'q' ? e.selectionStart : null; rTx(); var ne = d.getElementById('tf-' + k); ne.focus(); if (pos != null) try { ne.setSelectionRange(pos, pos); } catch (er) {} }); });
  }

  function rBud() {
    V.innerHTML = '<div class="row-between" style="margin-bottom:14px">' + monthSelect() + '<button type="button" class="btn btn-primary btn-sm" data-new-bud>+ Nouvelle enveloppe</button></div><div class="grid grid-2">' + S.budgets.map(function (b) { var sp = spentIn(b.cat, month), over = sp > b.limit; return '<article class="card"><div class="row-between"><h3 style="margin:0;font-size:1.05rem">' + esc(b.cat) + '</h3>' + (over ? '<span class="badge" style="color:var(--danger);background:var(--danger-soft)">Dépassement de ' + eur(sp - b.limit) + '</span>' : '<span class="badge badge-ok">Reste ' + eur(b.limit - sp) + '</span>') + '</div><p class="small muted" style="margin:10px 0 6px">' + eur(sp) + ' dépensés sur ' + eur(b.limit) + ' — ' + mlabel(month) + '</p>' + progress(sp, b.limit, 'Consommation de l’enveloppe ' + b.cat) + '<div class="row" style="margin-top:12px"><button type="button" class="btn btn-sm" data-edit-bud="' + b.id + '">Modifier</button><button type="button" class="btn btn-sm btn-danger" data-del-bud="' + b.id + '">Supprimer</button></div></article>'; }).join('') + '</div>' + (S.budgets.length ? '' : '<div class="empty">Aucune enveloppe.</div>');
  }

  function rGoals() {
    V.innerHTML = '<p><button type="button" class="btn btn-primary btn-sm" data-new-goal>+ Nouvel objectif</button></p><div class="grid grid-2">' + S.goals.map(function (g) { var pct = g.target ? Math.min(100, g.current / g.target * 100) : 0; return '<article class="card"><h3 style="margin:0 0 6px;font-size:1.05rem">' + esc(g.name) + '</h3><p class="small muted" style="margin:0 0 8px">' + eur(g.current) + ' sur ' + eur(g.target) + ' — ' + Math.round(pct) + ' %' + (g.current >= g.target ? ' · <strong>atteint</strong>' : ' · reste ' + eur(g.target - g.current)) + '</p>' + progress(g.current, g.target, 'Progression ' + g.name) + '<div class="row" style="margin-top:12px"><button type="button" class="btn btn-sm btn-primary" data-contrib="' + g.id + '">Verser (simulé)</button><button type="button" class="btn btn-sm" data-edit-goal="' + g.id + '">Modifier</button><button type="button" class="btn btn-sm btn-danger" data-del-goal="' + g.id + '">Supprimer</button></div></article>'; }).join('') + '</div>' + (S.goals.length ? '' : '<div class="empty">Aucun objectif.</div>');
  }

  function rBills() {
    var list = S.bills.slice().sort(function (a, b) { return a.due < b.due ? -1 : 1; }), totM = S.bills.filter(function (b) { return b.kind === 'Abonnement'; }).reduce(function (s, b) { return s + b.amt; }, 0);
    V.innerHTML = '<div class="row-between" style="margin-bottom:12px"><button type="button" class="btn btn-primary btn-sm" data-new-bill>+ Nouvelle échéance</button><span class="small muted">Abonnements : ' + eur(totM) + ' par mois</span></div><div class="table-wrap"><table class="table table-stack"><caption>Calendrier des échéances fictives</caption><thead><tr><th scope="col">Échéance</th><th scope="col">Intitulé</th><th scope="col">Type</th><th scope="col" class="n">Montant</th><th scope="col">État</th><th scope="col">Actions</th></tr></thead><tbody>' +
      list.map(function (b) { return '<tr><td data-label="Échéance">' + fdate(b.due) + '</td><td data-label="Intitulé">' + esc(b.name) + '</td><td data-label="Type">' + esc(b.kind) + '</td><td class="n" data-label="Montant">' + eur(b.amt) + '</td><td data-label="État">' + (b.paid ? '<span class="badge badge-ok">Payée</span>' : '<span class="badge badge-dev">À venir</span>') + '</td><td data-label="Actions"><button type="button" class="btn btn-sm btn-ghost" data-toggle-bill="' + b.id + '">' + (b.paid ? 'Marquer à venir' : 'Marquer payée') + '</button><button type="button" class="btn btn-sm btn-ghost" data-edit-bill="' + b.id + '">Modifier</button><button type="button" class="btn btn-sm btn-ghost btn-danger" data-del-bill="' + b.id + '">Supprimer</button></td></tr>'; }).join('') + '</tbody></table></div>';
  }

  function rStats() {
    var ml = monthsList().slice(0, 6).reverse(), inc = [], out = [];
    ml.forEach(function (m) { var mt = monthTx(m).filter(function (t) { return !isTransfer(t); }); inc.push(mt.filter(function (t) { return t.amt > 0; }).reduce(function (s, t) { return s + t.amt; }, 0)); out.push(-mt.filter(function (t) { return t.amt < 0; }).reduce(function (s, t) { return s + t.amt; }, 0)); });
    V.innerHTML = '<div class="chart-grid"><div class="card card-flat chart-card" id="st-1"></div><div class="card card-flat chart-card" id="st-2"></div></div>';
    var short = ml.map(function (m) { return mlabel(m).replace(/^(\S{3,4})\S*/, '$1.'); });
    CH.render(d.getElementById('st-1'), { type: 'bar', title: 'Revenus et dépenses par mois', labels: short, series: [{ name: 'Revenus', data: inc }, { name: 'Dépenses', data: out }], unit: 'money' });
    var cats = {}; S.tx.filter(function (t) { return t.amt < 0 && !isTransfer(t) && ml.indexOf(ym(t.date)) >= 0; }).forEach(function (t) { cats[t.cat] = (cats[t.cat] || 0) - t.amt; });
    var ck = Object.keys(cats).sort(function (a, b) { return cats[b] - cats[a]; });
    CH.render(d.getElementById('st-2'), { type: 'donut', title: 'Dépenses cumulées sur ' + ml.length + ' mois', labels: ck, series: [{ name: 'Dépenses', data: ck.map(function (k) { return cats[k]; }) }], unit: 'money' });
  }

  function rDocs() {
    V.innerHTML = '<div class="callout callout-info" style="margin-bottom:14px"><p>Liste fictive : aucun fichier n’est réellement stocké ni envoyé. Ajouter un « document » crée seulement une ligne d’exemple.</p></div><p><button type="button" class="btn btn-primary btn-sm" data-new-doc>+ Ajouter un document fictif</button></p><div class="demo-list">' + S.docs.map(function (x) { return '<div class="demo-item"><span class="dot c-slate" aria-hidden="true">PDF</span><div><div style="font-weight:650;overflow-wrap:anywhere">' + esc(x.name) + '</div><div class="meta">' + esc(x.size) + ' · ajouté le ' + fdate(x.date) + '</div></div><span></span><span class="acts"><button type="button" class="btn btn-sm btn-ghost btn-danger" data-del-doc="' + x.id + '" aria-label="Supprimer ' + esc(x.name) + '">Supprimer</button></span></div>'; }).join('') + '</div>' + (S.docs.length ? '' : '<div class="empty">Aucun document fictif.</div>');
  }

  function rSearch() {
    var qq = norm(q.value.trim()), hit = function (s) { return norm(s).indexOf(qq) >= 0; };
    var tx = S.tx.filter(function (t) { return hit(t.label + ' ' + t.cat); }).slice(0, 30), ac = S.accounts.filter(function (a) { return hit(a.name); }), go = S.goals.filter(function (g) { return hit(g.name); }), bi = S.bills.filter(function (b) { return hit(b.name + ' ' + b.kind); }), dc = S.docs.filter(function (x) { return hit(x.name); });
    var n = tx.length + ac.length + go.length + bi.length + dc.length;
    V.innerHTML = '<p aria-live="polite"><strong>' + n + '</strong> résultat(s) pour « ' + esc(q.value.trim()) + ' ».</p>' +
      (ac.length ? '<h3 style="font-size:1rem">Comptes</h3><ul>' + ac.map(function (a) { return '<li>' + esc(a.name) + ' — ' + eur(balance(a.id)) + '</li>'; }).join('') + '</ul>' : '') +
      (go.length ? '<h3 style="font-size:1rem">Objectifs</h3><ul>' + go.map(function (g) { return '<li>' + esc(g.name) + ' — ' + eur(g.current) + ' / ' + eur(g.target) + '</li>'; }).join('') + '</ul>' : '') +
      (bi.length ? '<h3 style="font-size:1rem">Échéances</h3><ul>' + bi.map(function (b) { return '<li>' + esc(b.name) + ' — ' + eur(b.amt) + ' le ' + fdate(b.due) + '</li>'; }).join('') + '</ul>' : '') +
      (dc.length ? '<h3 style="font-size:1rem">Documents</h3><ul>' + dc.map(function (x) { return '<li>' + esc(x.name) + '</li>'; }).join('') + '</ul>' : '') +
      (tx.length ? '<h3 style="font-size:1rem">Opérations</h3><div class="demo-list">' + tx.map(txRow).join('') + '</div>' : '') + (n ? '' : '<div class="empty">Aucun résultat.</div>');
  }

  /* ---------------------------------------------- Formulaires (dialog) */
  function form(titleTxt, fields, onOk, okLabel) {
    var dlg = d.createElement('dialog'); dlg.className = 'modal';
    dlg.innerHTML = '<form method="dialog" novalidate><div class="modal-head"><h2>' + esc(titleTxt) + '</h2><button class="btn btn-icon btn-ghost" value="cancel" aria-label="Fermer">✕</button></div><div class="modal-body">' + fields.map(function (f) {
      var id = 'dlg-' + f.k, help = f.help ? '<p class="help">' + esc(f.help) + '</p>' : '';
      if (f.type === 'select') return '<div class="field"><label for="' + id + '">' + esc(f.label) + '</label><select class="input" id="' + id + '" name="' + f.k + '">' + f.options.map(function (o) { return '<option value="' + esc(o[0]) + '"' + (String(o[0]) === String(f.v) ? ' selected' : '') + '>' + esc(o[1]) + '</option>'; }).join('') + '</select>' + help + '</div>';
      return '<div class="field"><label for="' + id + '">' + esc(f.label) + '</label><input class="input" id="' + id + '" name="' + f.k + '" type="' + (f.type === 'number' ? 'text' : (f.type || 'text')) + '"' + (f.type === 'number' ? ' inputmode="decimal" autocomplete="off"' : '') + ' value="' + esc(f.v == null ? '' : f.v) + '"' + (f.max ? ' maxlength="' + f.max + '"' : '') + ' aria-describedby="' + id + '-err">' + help + '<p class="error" id="' + id + '-err" hidden></p></div>';
    }).join('') + '</div><div class="modal-foot"><button class="btn" value="cancel">Annuler</button><button class="btn btn-primary" value="ok" id="dlg-ok">' + esc(okLabel || 'Enregistrer') + '</button></div></form>';
    d.body.appendChild(dlg); dlg.showModal();
    var first = dlg.querySelector('.modal-body input, .modal-body select'); if (first) first.focus();
    var opener = d.activeElement;
    dlg.querySelector('#dlg-ok').addEventListener('click', function (e) {
      e.preventDefault(); var vals = {}, errs = {};
      fields.forEach(function (f) { var el = dlg.querySelector('[name="' + f.k + '"]'); vals[f.k] = el.value; if (f.validate) { var m = f.validate(el.value); if (m) errs[f.k] = m; } });
      dlg.querySelectorAll('.error').forEach(function (x) { x.hidden = true; }); dlg.querySelectorAll('[aria-invalid]').forEach(function (x) { x.removeAttribute('aria-invalid'); });
      var ks = Object.keys(errs); if (ks.length) { ks.forEach(function (k) { var er = dlg.querySelector('#dlg-' + k + '-err'), inp = dlg.querySelector('#dlg-' + k); er.textContent = errs[k]; er.hidden = false; inp.setAttribute('aria-invalid', 'true'); }); dlg.querySelector('#dlg-' + ks[0]).focus(); return; }
      this.disabled = true; onOk(vals); dlg.close('ok');
    });
    dlg.addEventListener('close', function () { dlg.remove(); if (opener && opener.focus && d.body.contains(opener)) opener.focus(); });
  }
  function confirmDlg(msg, onYes) { form('Confirmer', [], onYes, 'Supprimer'); var b = d.querySelector('dialog.modal .modal-body'); b.innerHTML = '<p>' + esc(msg) + '</p>'; }
  var reqTxt = function (v) { return v.trim() ? '' : 'Ce champ est obligatoire.'; };
  var reqAmt = function (v) { var c = toC(v); return !isFinite(c) ? 'Saisissez un montant (ex. 12,50).' : c <= 0 ? 'Le montant doit être positif.' : c > 1e11 ? 'Montant trop élevé pour la démonstration.' : ''; };
  var reqAmt0 = function (v) { var c = toC(v); return !isFinite(c) ? 'Saisissez un montant.' : c < 0 ? 'Le montant ne peut pas être négatif.' : c > 1e11 ? 'Montant trop élevé.' : ''; };
  var reqDate = function (v) { return /^\d{4}-\d{2}-\d{2}$/.test(v) && !isNaN(parse(v)) ? '' : 'Date invalide.'; };

  function txForm(t) {
    if (!S.accounts.length) { toast('Créez d’abord un compte fictif.', 'err'); setView('accounts'); return; }
    var e = t || { label: '', amt: 0, cat: 'Alimentation', acc: S.accounts[0].id, date: iso(new Date()) };
    form(t ? 'Modifier l’opération' : 'Nouvelle opération (fictive)', [
      { k: 'label', label: 'Libellé', v: e.label, max: 60, validate: reqTxt },
      { k: 'type', label: 'Type', type: 'select', v: e.amt > 0 ? 'in' : 'out', options: [['out', 'Sortie (dépense)'], ['in', 'Entrée (revenu)']] },
      { k: 'amt', label: 'Montant (€)', type: 'number', v: e.amt ? (Math.abs(e.amt) / 100).toFixed(2) : '', validate: reqAmt },
      { k: 'cat', label: 'Catégorie', type: 'select', v: e.cat, options: CATS.map(function (c) { return [c, c]; }) },
      { k: 'acc', label: 'Compte', type: 'select', v: e.acc, options: S.accounts.map(function (a) { return [a.id, a.name]; }) },
      { k: 'date', label: 'Date', type: 'date', v: e.date, validate: reqDate }
    ], function (v) { var c = toC(v.amt) * (v.type === 'in' ? 1 : -1); if (t) { t.label = v.label.trim(); t.amt = c; t.cat = v.cat; t.acc = v.acc; t.date = v.date; } else S.tx.push({ id: uid(), label: v.label.trim(), amt: c, cat: v.cat, acc: v.acc, date: v.date }); save(); render(); toast(t ? 'Opération modifiée.' : 'Opération ajoutée.', 'ok'); });
  }
  function accForm(a) {
    var e = a || { name: '', color: 'blue', init: 0 };
    form(a ? 'Modifier le compte' : 'Nouveau compte (fictif)', [{ k: 'name', label: 'Nom du compte', v: e.name, max: 50, validate: reqTxt }, { k: 'color', label: 'Couleur', type: 'select', v: e.color, options: COLORS }, { k: 'init', label: 'Solde initial (€)', type: 'number', v: (e.init / 100).toFixed(2), validate: function (v) { return isFinite(toC(v)) ? '' : 'Saisissez un montant.'; } }],
      function (v) { if (a) { a.name = v.name.trim(); a.color = v.color; a.init = toC(v.init); } else S.accounts.push({ id: uid(), name: v.name.trim(), color: v.color, init: toC(v.init) }); save(); render(); toast(a ? 'Compte modifié.' : 'Compte créé.', 'ok'); });
  }
  function budForm(b) {
    var e = b || { cat: 'Alimentation', limit: 30000 };
    form(b ? 'Modifier l’enveloppe' : 'Nouvelle enveloppe', [{ k: 'cat', label: 'Catégorie', type: 'select', v: e.cat, options: CATS.filter(function (c) { return c !== 'Revenus'; }).map(function (c) { return [c, c]; }) }, { k: 'limit', label: 'Plafond mensuel (€)', type: 'number', v: (e.limit / 100).toFixed(2), validate: reqAmt }],
      function (v) { var dup = S.budgets.filter(function (x) { return x.cat === v.cat && x !== b; })[0]; if (dup) { toast('Une enveloppe « ' + v.cat + ' » existe déjà : elle a été mise à jour.'); dup.limit = toC(v.limit); } else if (b) { b.cat = v.cat; b.limit = toC(v.limit); } else S.budgets.push({ id: uid(), cat: v.cat, limit: toC(v.limit) }); save(); render(); });
  }
  function goalForm(g) {
    var e = g || { name: '', target: 100000, current: 0 };
    form(g ? 'Modifier l’objectif' : 'Nouvel objectif', [{ k: 'name', label: 'Nom', v: e.name, max: 50, validate: reqTxt }, { k: 'target', label: 'Montant visé (€)', type: 'number', v: (e.target / 100).toFixed(2), validate: reqAmt }, { k: 'current', label: 'Déjà épargné (€)', type: 'number', v: (e.current / 100).toFixed(2), validate: reqAmt0 }],
      function (v) { if (g) { g.name = v.name.trim(); g.target = toC(v.target); g.current = toC(v.current); } else S.goals.push({ id: uid(), name: v.name.trim(), target: toC(v.target), current: toC(v.current) }); save(); render(); });
  }
  function billForm(b) {
    var e = b || { name: '', amt: 0, due: iso(new Date()), kind: 'Facture', paid: false };
    form(b ? 'Modifier l’échéance' : 'Nouvelle échéance', [{ k: 'name', label: 'Intitulé', v: e.name, max: 50, validate: reqTxt }, { k: 'kind', label: 'Type', type: 'select', v: e.kind, options: [['Facture', 'Facture'], ['Abonnement', 'Abonnement']] }, { k: 'amt', label: 'Montant (€)', type: 'number', v: e.amt ? (e.amt / 100).toFixed(2) : '', validate: reqAmt }, { k: 'due', label: 'Échéance', type: 'date', v: e.due, validate: reqDate }],
      function (v) { if (b) { b.name = v.name.trim(); b.kind = v.kind; b.amt = toC(v.amt); b.due = v.due; } else S.bills.push({ id: uid(), name: v.name.trim(), kind: v.kind, amt: toC(v.amt), due: v.due, paid: false }); save(); render(); });
  }
  function find(arr, id) { return arr.filter(function (x) { return x.id === id; })[0]; }
  function remove(arr, id) { var i = arr.findIndex(function (x) { return x.id === id; }); if (i >= 0) arr.splice(i, 1); }

  V.addEventListener('click', function (e) {
    var b = e.target.closest('button'); if (!b) return;
    var a = function (n) { return b.getAttribute(n); };
    if (b.hasAttribute('data-new-tx')) txForm();
    else if (a('data-edit-tx')) txForm(find(S.tx, a('data-edit-tx')));
    else if (a('data-del-tx')) { var t = find(S.tx, a('data-del-tx')); confirmDlg('Supprimer l’opération « ' + t.label + ' » ?', function () { remove(S.tx, t.id); save(); render(); toast('Opération supprimée.'); }); }
    else if (b.hasAttribute('data-new-acc')) accForm();
    else if (a('data-edit-acc')) accForm(find(S.accounts, a('data-edit-acc')));
    else if (a('data-filter-acc')) { txFilter = { q: '', cat: 'all', acc: a('data-filter-acc'), type: 'all', sort: 'date-desc' }; setView('tx', true); }
    else if (a('data-del-acc')) { var ac = find(S.accounts, a('data-del-acc')), n = S.tx.filter(function (x) { return x.acc === ac.id; }).length; confirmDlg('Supprimer le compte « ' + ac.name + ' » et ses ' + n + ' opération(s) fictive(s) ?', function () { S.tx = S.tx.filter(function (x) { return x.acc !== ac.id; }); remove(S.accounts, ac.id); save(); render(); toast('Compte supprimé.'); }); }
    else if (b.hasAttribute('data-new-bud')) budForm();
    else if (a('data-edit-bud')) budForm(find(S.budgets, a('data-edit-bud')));
    else if (a('data-del-bud')) { var bu = find(S.budgets, a('data-del-bud')); confirmDlg('Supprimer l’enveloppe « ' + bu.cat + ' » ?', function () { remove(S.budgets, bu.id); save(); render(); }); }
    else if (b.hasAttribute('data-new-goal')) goalForm();
    else if (a('data-edit-goal')) goalForm(find(S.goals, a('data-edit-goal')));
    else if (a('data-contrib')) { var g = find(S.goals, a('data-contrib')); form('Versement simulé — ' + g.name, [{ k: 'amt', label: 'Montant du versement (€)', type: 'number', v: '50.00', validate: reqAmt }], function (v) { g.current += toC(v.amt); save(); render(); toast('Versement simulé de ' + eur(toC(v.amt)) + '.', 'ok'); }, 'Verser'); }
    else if (a('data-del-goal')) { var go = find(S.goals, a('data-del-goal')); confirmDlg('Supprimer l’objectif « ' + go.name + ' » ?', function () { remove(S.goals, go.id); save(); render(); }); }
    else if (b.hasAttribute('data-new-bill')) billForm();
    else if (a('data-edit-bill')) billForm(find(S.bills, a('data-edit-bill')));
    else if (a('data-toggle-bill')) { var bl = find(S.bills, a('data-toggle-bill')); bl.paid = !bl.paid; save(); render(); }
    else if (a('data-del-bill')) { var bi = find(S.bills, a('data-del-bill')); confirmDlg('Supprimer l’échéance « ' + bi.name + ' » ?', function () { remove(S.bills, bi.id); save(); render(); }); }
    else if (b.hasAttribute('data-new-doc')) form('Document fictif', [{ k: 'name', label: 'Nom du document', v: 'Document_exemple.pdf', max: 60, validate: reqTxt }], function (v) { S.docs.unshift({ id: uid(), name: v.name.trim(), size: '—', date: iso(new Date()) }); save(); render(); });
    else if (a('data-del-doc')) { var dc = find(S.docs, a('data-del-doc')); confirmDlg('Retirer « ' + dc.name + ' » de la liste ?', function () { remove(S.docs, dc.id); save(); render(); }); }
    else if (a('data-goto')) setView(a('data-goto'), true);
  });

  d.getElementById('demo-reset').addEventListener('click', function () { confirmDlg('Réinitialiser la démonstration ? Toutes vos modifications fictives seront effacées.', function () { store.del(KEY); S = seed(); txFilter = { q: '', cat: 'all', acc: 'all', type: 'all', sort: 'date-desc' }; month = ym(iso(new Date())); setView('dashboard'); toast('Démonstration réinitialisée.', 'ok'); }); });

  /* ---------------------------------------------- Visite guidée (facultative) */
  var tour = [
    { sel: '.demo-banner', t: 'Une démonstration, pas l’application', p: 'Tout ce que vous voyez est fictif. Rien n’est relié à une banque.' },
    { sel: '#demo-nav', t: 'Navigation', p: 'Passez d’un module à l’autre : comptes, opérations, enveloppes, objectifs, échéances…', view: 'dashboard' },
    { sel: '#tour-kpis', t: 'Indicateurs du mois', p: 'Solde total, revenus, dépenses et capacité d’épargne, hors virements internes.', view: 'dashboard' },
    { sel: '#demo-q', t: 'Recherche', p: 'Cherchez dans toutes les données fictives : opérations, comptes, objectifs, échéances, documents.' },
    { sel: '[data-new-tx]', t: 'Ajouter une opération', p: 'Essayez : la saisie est contrôlée et le tableau de bord se met à jour.', view: 'dashboard' },
    { sel: '#demo-reset', t: 'Recommencer', p: 'Vous pouvez tout réinitialiser à tout moment.' }
  ], ti = -1, pop = null;
  function endTour() { d.querySelectorAll('.tour-hl').forEach(function (x) { x.classList.remove('tour-hl'); }); if (pop) pop.remove(); pop = null; ti = -1; d.removeEventListener('keydown', tourKey); d.getElementById('demo-tour').focus(); }
  function tourKey(e) { if (e.key === 'Escape') endTour(); }
  function step(i) {
    d.querySelectorAll('.tour-hl').forEach(function (x) { x.classList.remove('tour-hl'); });
    if (i < 0 || i >= tour.length) { endTour(); return; }
    ti = i; var s = tour[i]; if (s.view && view !== s.view) setView(s.view);
    var el = d.querySelector(s.sel); if (!el) { step(i + 1); return; }
    el.classList.add('tour-hl'); el.scrollIntoView({ block: 'center', behavior: SITE.reduceMotion() ? 'auto' : 'smooth' });
    if (!pop) { pop = d.createElement('div'); pop.className = 'tour-pop'; pop.setAttribute('role', 'dialog'); pop.setAttribute('aria-modal', 'false'); pop.setAttribute('aria-labelledby', 'tour-t'); d.body.appendChild(pop); d.addEventListener('keydown', tourKey); }
    pop.innerHTML = '<p class="small" style="color:#F2B544;margin:0 0 4px">Étape ' + (i + 1) + ' sur ' + tour.length + '</p><h3 id="tour-t">' + esc(s.t) + '</h3><p>' + esc(s.p) + '</p><div class="row"><button type="button" class="btn btn-sm" id="tour-prev"' + (i === 0 ? ' disabled' : '') + '>Précédent</button><button type="button" class="btn btn-sm btn-primary" id="tour-next">' + (i === tour.length - 1 ? 'Terminer' : 'Suivant') + '</button><button type="button" class="btn btn-sm btn-ghost" id="tour-end" style="color:#fff">Quitter</button></div>';
    setTimeout(function () { var r = el.getBoundingClientRect(), top = r.bottom + 12; if (top + 200 > innerHeight) top = Math.max(12, r.top - 210); pop.style.top = top + 'px'; pop.style.left = Math.max(12, Math.min(r.left, innerWidth - pop.offsetWidth - 12)) + 'px'; pop.querySelector('#tour-next').focus(); }, SITE.reduceMotion() ? 0 : 320);
    pop.querySelector('#tour-prev').onclick = function () { step(ti - 1); }; pop.querySelector('#tour-next').onclick = function () { step(ti + 1); }; pop.querySelector('#tour-end').onclick = endTour;
  }
  d.getElementById('demo-tour').addEventListener('click', function () { step(0); });

  setView('dashboard');
  window.KALIX_DEMO = { state: function () { return S; }, reset: function () { store.del(KEY); S = seed(); setView('dashboard'); } };
})();

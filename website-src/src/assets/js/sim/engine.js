/* KALIX — Moteur de calcul du laboratoire de simulations.
   Règles :
   - Tous les montants sont manipulés en CENTIMES ENTIERS.
   - Arrondi « au plus proche, demi s'éloignant de zéro » (roundHalfAway) à chaque
     période de calcul (intérêt mensuel, part de cotisation…), comme sur un relevé.
   - Les taux sont saisis en pourcentage annuel et convertis explicitement.
   - Aucune donnée n'est envoyée sur le réseau : tout est calculé dans le navigateur.
   Fichier utilisable dans le navigateur (window.KALIX) et sous Node (module.exports). */
(function (root) {
  'use strict';

  /* ------------------------------------------------------------ Monnaie */
  function roundHalfAway(x) { if (!isFinite(x)) return x; var s = x < 0 ? -1 : 1; return s * Math.round(Math.abs(x) + 1e-9); }
  /** Convertit des euros (nombre ou texte « 1 234,56 ») en centimes entiers. */
  function C(euros) {
    if (typeof euros === 'string') euros = parseFloat(euros.replace(/\s/g, '').replace(',', '.'));
    if (euros == null || !isFinite(euros)) return 0;
    return roundHalfAway(euros * 100);
  }
  function sp(s) { return String(s).replace(/[\u202f\u00a0]/g, '\u00a0'); } /* espace insécable « classique » : la fine insécable U+202F manque à certaines polices */
  var nfEUR = new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR' });
  var nfEUR0 = new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR', maximumFractionDigits: 0 });
  var nfNum = new Intl.NumberFormat('fr-FR', { maximumFractionDigits: 2 });
  function fmt(cents) { if (!isFinite(cents)) return '—'; return sp(nfEUR.format(cents / 100)); }
  function fmt0(cents) { if (!isFinite(cents)) return '—'; return sp(nfEUR0.format(Math.round(cents / 100))); }
  function fmtPct(x, digits) { if (!isFinite(x)) return '—'; return sp(new Intl.NumberFormat('fr-FR', { maximumFractionDigits: digits == null ? 1 : digits }).format(x)) + '\u00a0%'; }
  function fmtNum(x) { return isFinite(x) ? nfNum.format(x) : '—'; }
  function fmtMonths(m) {
    if (m == null || !isFinite(m)) return 'Non atteint';
    m = Math.round(m); var y = Math.floor(m / 12), r = m % 12;
    if (y === 0) return m + ' mois';
    return y + (y > 1 ? ' ans' : ' an') + (r ? ' et ' + r + ' mois' : '');
  }
  /** Répartit un total en centimes selon des poids, sans perte d'un centime (méthode du plus fort reste). */
  function allocate(totalC, weights) {
    var sum = weights.reduce(function (a, b) { return a + Math.max(0, b); }, 0);
    if (sum <= 0) return weights.map(function () { return 0; });
    var raw = weights.map(function (w) { return totalC * Math.max(0, w) / sum; });
    var base = raw.map(function (x) { return Math.floor(x); });
    var rest = totalC - base.reduce(function (a, b) { return a + b; }, 0);
    var order = raw.map(function (x, i) { return [x - Math.floor(x), i]; }).sort(function (a, b) { return b[0] - a[0]; });
    for (var k = 0; k < rest && k < order.length; k++) base[order[k][1]]++;
    return base;
  }
  function sum(arr, f) { return arr.reduce(function (a, x) { return a + (f ? f(x) : x); }, 0); }

  /* ------------------------------------------------------------ Dates */
  function isLeap(y) { return (y % 4 === 0 && y % 100 !== 0) || y % 400 === 0; }
  function daysInMonth(y, m0) { return [31, isLeap(y) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m0]; }
  function parseISO(s) { if (!s || !/^\d{4}-\d{2}-\d{2}$/.test(s)) return null; var p = s.split('-').map(Number); var d = new Date(Date.UTC(p[0], p[1] - 1, p[2])); return d.getUTCMonth() === p[1] - 1 ? d : null; }
  function toISO(d) { return d.toISOString().slice(0, 10); }
  /** Ajoute n mois en gardant le jour, borné à la fin du mois (31 janv. + 1 mois = 28/29 févr.). */
  function addMonths(d, n) { var y = d.getUTCFullYear(), m = d.getUTCMonth() + n, day = d.getUTCDate(); var ny = y + Math.floor(m / 12), nm = ((m % 12) + 12) % 12; return new Date(Date.UTC(ny, nm, Math.min(day, daysInMonth(ny, nm)))); }
  function addDays(d, n) { return new Date(d.getTime() + n * 86400000); }
  function daysBetween(a, b) { return Math.round((b.getTime() - a.getTime()) / 86400000); }
  var MOIS = ['janv.', 'févr.', 'mars', 'avr.', 'mai', 'juin', 'juil.', 'août', 'sept.', 'oct.', 'nov.', 'déc.'];
  var MOIS_LONG = ['janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août', 'septembre', 'octobre', 'novembre', 'décembre'];
  function fmtDate(d) { return d ? d.getUTCDate() + ' ' + MOIS_LONG[d.getUTCMonth()] + ' ' + d.getUTCFullYear() : '—'; }
  function monthLabel(d) { return MOIS[d.getUTCMonth()] + ' ' + String(d.getUTCFullYear()).slice(2); }
  function todayISO() { var n = new Date(); return toISO(new Date(Date.UTC(n.getFullYear(), n.getMonth(), n.getDate()))); }
  /** Libellés « M1…Mn » ou mois calendaires à partir d'une date de départ. */
  function monthLabels(n, startISO) { var out = [], s = parseISO(startISO); for (var i = 0; i < n; i++) out.push(s ? monthLabel(addMonths(s, i)) : 'M' + (i + 1)); return out; }

  /* Fréquences → nombre d'occurrences par an */
  var FREQ = { hebdo: 52, mensuel: 12, bimestriel: 6, trimestriel: 4, semestriel: 2, annuel: 1, ponctuel: 0, quotidien: 365 };
  var FREQ_OPTIONS = [['mensuel', 'Mensuel'], ['hebdo', 'Hebdomadaire'], ['trimestriel', 'Trimestriel'], ['semestriel', 'Semestriel'], ['annuel', 'Annuel']];
  /** Équivalent mensuel exact (en centimes, arrondi) d'un montant récurrent. */
  function perMonth(c, freq) { var f = FREQ[freq]; if (f == null) f = 12; return roundHalfAway(c * f / 12); }
  function perYear(c, freq) { var f = FREQ[freq]; if (f == null) f = 12; return c * f; }

  /* ------------------------------------------------------------ Finance */
  /** Taux périodique à partir d'un taux annuel nominal en % (convention bancaire française : taux proportionnel). */
  function ratePeriod(annualPct, perYearN) { return (annualPct || 0) / 100 / (perYearN || 12); }
  /** Taux mensuel équivalent (actuariel) d'un taux annuel en % — utilisé pour les placements. */
  function rateEquivMonthly(annualPct) { return Math.pow(1 + (annualPct || 0) / 100, 1 / 12) - 1; }

  /** Échéance constante d'un prêt : P·r / (1 − (1+r)^−n). Taux nul : P / n. Renvoie des centimes arrondis. */
  function payment(principalC, r, n) {
    if (n <= 0) return NaN;
    if (Math.abs(r) < 1e-12) return roundHalfAway(principalC / n);
    return roundHalfAway(principalC * r / (1 - Math.pow(1 + r, -n)));
  }

  /** Tableau d'amortissement à échéances constantes.
   *  o = { principalC, annualPct, n (nombre d'échéances), perYear (12 par défaut), insuranceC (par échéance), feesC,
   *        extra: [{ k (n° d'échéance après laquelle on rembourse), amountC, penaltyPct }], keep: 'duree' | 'echeance' } */
  function amortize(o) {
    var per = o.perYear || 12, r = ratePeriod(o.annualPct, per), n = Math.max(0, Math.floor(o.n));
    var bal = o.principalC, pay = payment(bal, r, n), rows = [], totI = 0, totIns = 0, totPen = 0, k = 0;
    var extras = (o.extra || []).filter(function (e) { return e.amountC > 0; });
    var remaining = n;
    while (bal > 0 && k < 1200) {
      k++; remaining--;
      var interest = roundHalfAway(bal * r);
      var princ = pay - interest;
      if (princ <= 0 && r > 0) { return { error: 'L’échéance ne couvre pas les intérêts : le prêt ne peut pas être remboursé avec ces paramètres.', rows: rows }; }
      if (princ > bal || remaining <= 0) princ = bal;
      var ins = o.insuranceC || 0;
      bal -= princ; totI += interest; totIns += ins;
      var row = { k: k, payment: princ + interest, interest: interest, principal: princ, insurance: ins, extra: 0, penalty: 0, balance: bal };
      extras.forEach(function (e) {
        if (e.k === k && bal > 0) { var a = Math.min(e.amountC, bal); var pen = roundHalfAway(a * (e.penaltyPct || 0) / 100); bal -= a; row.extra += a; row.penalty += pen; totPen += pen; row.balance = bal;
          if (o.keep === 'echeance' && bal > 0) pay = payment(bal, r, remaining); }
      });
      rows.push(row);
    }
    var totalPaid = sum(rows, function (x) { return x.payment + x.extra + x.insurance + x.penalty; }) + (o.feesC || 0);
    return { rows: rows, firstPayment: rows.length ? rows[0].payment : 0, totalInterest: totI, totalInsurance: totIns, totalPenalty: totPen, fees: o.feesC || 0,
      totalCost: totI + totIns + totPen + (o.feesC || 0), totalPaid: totalPaid, periods: rows.length };
  }

  /** Taux annuel effectif (actuariel) d'un flux de prêt : capital net reçu à t0 puis versements mensuels. Bissection. */
  function effectiveAnnualRate(netReceivedC, flowsC) {
    if (netReceivedC <= 0 || !flowsC.length) return NaN;
    var f = function (i) { var v = 0; for (var t = 0; t < flowsC.length; t++) v += flowsC[t] / Math.pow(1 + i, t + 1); return v - netReceivedC; };
    var lo = 0, hi = 1;
    if (f(lo) < 0) return 0;
    for (var it = 0; it < 200; it++) { var mid = (lo + hi) / 2; if (f(mid) > 0) lo = mid; else hi = mid; }
    return (Math.pow(1 + (lo + hi) / 2, 12) - 1) * 100;
  }

  /** Projection d'épargne mois par mois. o = { startC, monthlyC (ou fonction(m)→c), annualPct, months, inflationPct } */
  function grow(o) {
    var r = rateEquivMonthly(o.annualPct), bal = o.startC || 0, contrib = o.startC || 0, interest = 0, rows = [];
    for (var m = 1; m <= o.months; m++) {
      var add = typeof o.monthlyC === 'function' ? o.monthlyC(m) : (o.monthlyC || 0);
      var i = roundHalfAway(bal * r); interest += i; bal += i + add; contrib += add;
      var real = o.inflationPct ? roundHalfAway(bal / Math.pow(1 + o.inflationPct / 100, m / 12)) : bal;
      rows.push({ m: m, balance: bal, contributions: contrib, interest: interest, real: real, add: add, monthInterest: i });
    }
    return { rows: rows, final: bal, contributions: contrib, interest: interest };
  }
  /** Nombre de mois pour atteindre une cible (null si > maxMonths). */
  function monthsToTarget(startC, monthlyC, annualPct, targetC, maxMonths) {
    maxMonths = maxMonths || 1200; if (startC >= targetC) return 0;
    var r = rateEquivMonthly(annualPct), bal = startC;
    for (var m = 1; m <= maxMonths; m++) { bal += roundHalfAway(bal * r) + monthlyC; if (bal >= targetC) return m; }
    return null;
  }
  /** Versement mensuel nécessaire pour atteindre une cible en n mois (valeur future d'une annuité). */
  function monthlyNeeded(startC, targetC, annualPct, n) {
    if (n <= 0) return NaN; var r = rateEquivMonthly(annualPct);
    var fvStart = startC * Math.pow(1 + r, n), gap = targetC - fvStart; if (gap <= 0) return 0;
    if (Math.abs(r) < 1e-12) return Math.ceil(gap / n);
    return Math.ceil(gap * r / (Math.pow(1 + r, n) - 1));
  }
  function inflate(c, pct, years) { return roundHalfAway(c * Math.pow(1 + pct / 100, years)); }
  function deflate(c, pct, years) { return roundHalfAway(c / Math.pow(1 + pct / 100, years)); }

  /** Plan de remboursement de plusieurs dettes.
   *  debts : [{ name, balanceC, annualPct, minC }] ; budgetC : total mensuel consacré ; strategy : minimums | avalanche | snowball | proportionnel | prioritaire ; priorityName */
  function debtPlan(debts, budgetC, strategy, priorityName) {
    var ds = debts.map(function (d, i) { return { i: i, name: d.name || ('Dette ' + (i + 1)), bal: d.balanceC, r: ratePeriod(d.annualPct, 12), rate: d.annualPct, min: d.minC, interest: 0, paidOff: null }; });
    var months = [], totI = 0, m = 0, warn = null;
    var minSum = sum(ds, function (d) { return d.min; });
    if (strategy !== 'minimums' && budgetC < minSum) warn = 'Le budget mensuel est inférieur à la somme des mensualités minimales : seules les mensualités minimales sont simulées.';
    while (ds.some(function (d) { return d.bal > 0; }) && m < 600) {
      m++;
      ds.forEach(function (d) { if (d.bal > 0) { var i = roundHalfAway(d.bal * d.r); d.bal += i; d.interest += i; totI += i; } });
      var avail = strategy === 'minimums' ? Infinity : Math.max(budgetC, minSum), spent = 0;
      ds.forEach(function (d) { if (d.bal > 0) { var p = Math.min(d.min, d.bal); d.bal -= p; spent += p; } });
      if (strategy !== 'minimums') {
        var extra = avail - spent, open = ds.filter(function (d) { return d.bal > 0; });
        if (extra > 0 && open.length) {
          if (strategy === 'proportionnel') {
            var parts = allocate(extra, open.map(function (d) { return d.bal; }));
            open.forEach(function (d, j) { var p = Math.min(parts[j], d.bal); d.bal -= p; spent += p; });
          } else {
            var order = open.slice().sort(function (a, b) {
              if (strategy === 'prioritaire') { var pa = a.name === priorityName ? 0 : 1, pb = b.name === priorityName ? 0 : 1; if (pa !== pb) return pa - pb; return b.rate - a.rate; }
              if (strategy === 'snowball') return a.bal - b.bal || b.rate - a.rate;
              return b.rate - a.rate || a.bal - b.bal; // avalanche
            });
            for (var j = 0; j < order.length && extra > 0; j++) { var p = Math.min(extra, order[j].bal); order[j].bal -= p; extra -= p; spent += p; }
          }
        }
      }
      ds.forEach(function (d) { if (d.bal <= 0 && d.paidOff === null) d.paidOff = m; });
      months.push({ m: m, total: sum(ds, function (d) { return Math.max(0, d.bal); }), paid: spent, balances: ds.map(function (d) { return Math.max(0, d.bal); }) });
      if (m > 1 && months[m - 1].total >= months[m - 2].total && months[m - 1].total > 0) { warn = 'Avec ces paramètres, les dettes ne diminuent plus (les intérêts dépassent les remboursements).'; break; }
    }
    var done = ds.every(function (d) { return d.bal <= 0; });
    return { months: months, duration: done ? m : null, totalInterest: totI, debts: ds, warning: warn, totalPaid: sum(months, function (x) { return x.paid; }) };
  }

  /** Impôt progressif par tranches (barème saisi par l'utilisateur). brackets : [{ fromC, pct }] triées. */
  function progressiveTax(incomeC, brackets) {
    var bs = brackets.slice().sort(function (a, b) { return a.fromC - b.fromC; }), tax = 0, detail = [], marginal = 0;
    for (var i = 0; i < bs.length; i++) {
      var lo = bs[i].fromC, hi = i + 1 < bs.length ? bs[i + 1].fromC : Infinity;
      if (incomeC <= lo) break;
      var base = Math.min(incomeC, hi) - lo, t = roundHalfAway(base * bs[i].pct / 100);
      tax += t; marginal = bs[i].pct; detail.push({ from: lo, to: hi, pct: bs[i].pct, base: base, tax: t });
    }
    return { tax: tax, detail: detail, marginal: marginal, average: incomeC > 0 ? tax / incomeC * 100 : 0 };
  }

  /** Générateur pseudo-aléatoire reproductible (mulberry32) + loi normale (Box-Muller). */
  function rng(seed) { var a = seed >>> 0; return function () { a = (a + 0x6D2B79F5) >>> 0; var t = a; t = Math.imul(t ^ (t >>> 15), t | 1); t ^= t + Math.imul(t ^ (t >>> 7), t | 61); return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
  function normal(rand) { var u = 0, v = 0; while (u === 0) u = rand(); while (v === 0) v = rand(); return Math.sqrt(-2 * Math.log(u)) * Math.cos(2 * Math.PI * v); }
  function percentile(sorted, p) { if (!sorted.length) return NaN; var idx = (sorted.length - 1) * p, lo = Math.floor(idx), hi = Math.ceil(idx); return roundHalfAway(sorted[lo] + (sorted[hi] - sorted[lo]) * (idx - lo)); }

  /* ------------------------------------------------------------ Validation */
  /** Contrôle des paramètres d'après la définition des champs. Renvoie { params, errors, warnings }. */
  function validate(def, raw) {
    var params = {}, errors = {}, warnings = [];
    (def.inputs || []).forEach(function (f) {
      var v = raw[f.key];
      if (v === undefined || v === null || v === '') v = f.default;
      if (f.type === 'rows') {
        var rows = Array.isArray(v) ? v : [];
        params[f.key] = rows.map(function (r) { var o = {}; f.columns.forEach(function (c) { var x = r[c.key]; if (c.type === 'text' || c.type === 'select') o[c.key] = x == null ? (c.default || '') : String(x).slice(0, 80); else if (c.type === 'bool') o[c.key] = !!x; else { var n = typeof x === 'string' ? parseFloat(x.replace(',', '.')) : x; if (n == null || !isFinite(n)) n = c.default || 0; if (c.min != null && n < c.min) { errors[f.key] = '« ' + c.label + ' » doit être ≥ ' + c.min + '.'; n = c.min; } if (c.max != null && n > c.max) { errors[f.key] = '« ' + c.label + ' » doit être ≤ ' + c.max + '.'; n = c.max; } o[c.key] = n; } }); return o; });
        if (f.minRows && params[f.key].length < f.minRows) errors[f.key] = 'Ajoutez au moins ' + f.minRows + ' ligne(s).';
        if (params[f.key].length > (f.maxRows || 40)) { params[f.key] = params[f.key].slice(0, f.maxRows || 40); warnings.push('Nombre de lignes limité à ' + (f.maxRows || 40) + '.'); }
        return;
      }
      if (f.type === 'select') { var ok = (f.options || []).some(function (o) { return String(o[0]) === String(v); }); params[f.key] = ok ? v : f.default; return; }
      if (f.type === 'bool') { params[f.key] = v === true || v === 'true' || v === 1; return; }
      if (f.type === 'text') { params[f.key] = String(v).slice(0, 80); return; }
      if (f.type === 'date') { if (!parseISO(String(v))) { errors[f.key] = 'Date invalide (format AAAA-MM-JJ).'; params[f.key] = f.default === 'today' ? todayISO() : (parseISO(f.default) ? f.default : todayISO()); } else params[f.key] = String(v); return; }
      var n = typeof v === 'string' ? parseFloat(v.replace(/\s/g, '').replace(',', '.')) : Number(v);
      if (!isFinite(n)) { errors[f.key] = 'Valeur manquante ou non numérique.'; n = Number(f.default) || 0; }
      if (f.type === 'int') n = Math.round(n);
      if (f.min != null && n < f.min) { errors[f.key] = 'La valeur minimale est ' + fmtNum(f.min) + (f.unit ? ' ' + f.unit : '') + '.'; n = f.min; }
      if (f.max != null && n > f.max) { errors[f.key] = 'La valeur maximale est ' + fmtNum(f.max) + (f.unit ? ' ' + f.unit : '') + '.'; n = f.max; }
      params[f.key] = n;
    });
    return { params: params, errors: errors, warnings: warnings };
  }
  function defaults(def) { var p = {}; (def.inputs || []).forEach(function (f) { p[f.key] = f.type === 'rows' ? JSON.parse(JSON.stringify(f.default || [])) : (f.type === 'date' && f.default === 'today' ? todayISO() : f.default); }); return p; }

  /** Vérifie qu'un résultat ne contient ni NaN ni infini dans ses indicateurs et graphiques. */
  function checkFinite(res) {
    var bad = [];
    (res.kpis || []).forEach(function (k) { if (typeof k.value === 'number' && !isFinite(k.value) && k.allowInfinite !== true) bad.push(k.label); });
    (res.charts || []).forEach(function (ch) { (ch.series || []).forEach(function (s) { (s.data || []).forEach(function (v) { if (v != null && typeof v === 'number' && !isFinite(v)) bad.push(ch.title); }); }); });
    return bad.filter(function (x, i) { return bad.indexOf(x) === i; });
  }

  /* ------------------------------------------------------------ Registre */
  var registry = [], byId = {};
  function register(def) { if (byId[def.id]) throw new Error('Simulateur en double : ' + def.id); registry.push(def); byId[def.id] = def; }
  /** Exécute un simulateur : validation → calcul → contrôle de finitude. Ne lève jamais d'exception vers l'interface. */
  function run(id, raw) {
    var def = byId[id]; if (!def) return { error: 'Simulateur inconnu : ' + id };
    var v = validate(def, raw || {});
    var res;
    try { res = def.compute(v.params, api) || {}; } catch (e) { return { error: 'Erreur de calcul : ' + e.message, errors: v.errors, params: v.params }; }
    res.errors = v.errors; res.params = v.params; res.warnings = (res.warnings || []).concat(v.warnings);
    var bad = checkFinite(res); if (bad.length) res.warnings.push('Certaines valeurs ne sont pas calculables avec ces paramètres (' + bad.join(', ') + ').');
    return res;
  }

  var CATEGORIES = [
    ['budget', 'Budget personnel'], ['revenus', 'Revenus'], ['depenses', 'Dépenses'], ['epargne', 'Épargne'], ['objectifs', 'Objectifs'],
    ['achats', 'Achats'], ['logement', 'Logement'], ['transport', 'Transport'], ['etudes', 'Études'], ['famille', 'Famille'],
    ['voyages', 'Voyages'], ['abonnements', 'Abonnements'], ['dettes', 'Dettes'], ['credit', 'Crédit'], ['inflation', 'Inflation'],
    ['pouvoir-achat', 'Pouvoir d’achat'], ['patrimoine', 'Patrimoine'], ['energie', 'Énergie'], ['impots', 'Impôts (pédagogique)'],
    ['independant', 'Activité indépendante'], ['projets', 'Projets'], ['imprevus', 'Événements imprévus'], ['resilience', 'Résilience financière'],
    ['scenarios', 'Comparaison de scénarios'], ['avance', 'Simulations avancées']
  ];

  var api = {
    version: '1.0.0',
    C: C, roundHalfAway: roundHalfAway, fmt: fmt, fmt0: fmt0, fmtPct: fmtPct, fmtNum: fmtNum, fmtMonths: fmtMonths, allocate: allocate, sum: sum,
    isLeap: isLeap, daysInMonth: daysInMonth, parseISO: parseISO, toISO: toISO, addMonths: addMonths, addDays: addDays, daysBetween: daysBetween, fmtDate: fmtDate, monthLabel: monthLabel, monthLabels: monthLabels, todayISO: todayISO, MOIS: MOIS, MOIS_LONG: MOIS_LONG,
    FREQ: FREQ, FREQ_OPTIONS: FREQ_OPTIONS, perMonth: perMonth, perYear: perYear,
    ratePeriod: ratePeriod, rateEquivMonthly: rateEquivMonthly, payment: payment, amortize: amortize, effectiveAnnualRate: effectiveAnnualRate,
    grow: grow, monthsToTarget: monthsToTarget, monthlyNeeded: monthlyNeeded, inflate: inflate, deflate: deflate, debtPlan: debtPlan, progressiveTax: progressiveTax,
    rng: rng, normal: normal, percentile: percentile,
    validate: validate, defaults: defaults, checkFinite: checkFinite,
    register: register, run: run, list: registry, get: function (id) { return byId[id]; }, CATEGORIES: CATEGORIES
  };
  if (typeof module !== 'undefined' && module.exports) module.exports = api;
  root.KALIX = api;
})(typeof window !== 'undefined' ? window : globalThis);

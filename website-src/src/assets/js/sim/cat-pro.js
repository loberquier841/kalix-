/* Catalogue 5 — Simulateurs avancés : crédit immobilier complet et probabilité d'atteindre un objectif (Monte-Carlo). */
(function (G) {
  'use strict';
  var T = G.KALIX, h = T.h, C = T.C, R = T.roundHalfAway;
  var M = h.M, P = h.P, PS = h.PS, I = h.I, S = h.S, km = h.km, kp = h.kp, kmo = h.kmo, kt = h.kt, col = h.col;
  var LOAN_NOTE = 'Résultat pédagogique : il ne remplace pas une offre de prêt, qui comporte ses propres conditions, frais et garanties.';

  /* ------------------------------------------------------------ Crédit immobilier complet */
  T.register({
    id: 'credit-immo-complet', cat: ['logement', 'credit', 'avance'], popular: true, name: 'Crédit immobilier complet',
    short: 'Apport, frais, assurance, taux d’endettement, durée alternative et remboursement anticipé comparés côte à côte.',
    goal: 'Voir le coût réel d’un prêt immobilier et l’effet d’une durée différente ou d’un remboursement anticipé.',
    inputs: [M('prix', 'Prix du bien', 250000), M('apport', 'Apport personnel', 40000), P('frais', 'Frais d’acquisition (% du prix, hypothèse)', 7.5, { max: 15 }),
      P('taux', 'Taux nominal (hypothèse)', 3.6, { max: 15 }), I('duree', 'Durée', 240, 'mois', 12, 420), P('assurance', 'Assurance (% du capital emprunté / an)', 0.3, { max: 3 }), M('dossier', 'Frais de dossier et garantie', 1500),
      M('revenus', 'Revenus nets mensuels du foyer', 4200), M('autres', 'Autres remboursements mensuels', 0), M('charges', 'Charges et taxes annuelles du propriétaire', 2400), M('entretien', 'Entretien annuel provisionné', 1000),
      I('dureeAlt', 'Durée alternative à comparer', 180, 'mois', 12, 420),
      I('anAnticipe', 'Remboursement anticipé : après l’année n° (0 = aucun)', 8, 'an', 0, 35), M('montantAnticipe', 'Montant remboursé par anticipation', 20000), P('penalite', 'Indemnité sur le montant anticipé (%, selon contrat)', 3, { max: 10 }),
      S('mode', 'Après le remboursement anticipé', [['duree', 'Je garde la mensualité (durée raccourcie)'], ['echeance', 'Je garde la durée (mensualité réduite)']], 'duree')],
    hypotheses: ['Taux périodique = taux nominal ÷ 12 (taux proportionnel), échéances constantes.', 'Assurance calculée sur le capital emprunté initial, constante.', 'Emprunt = prix + frais d’acquisition − apport ; les frais de dossier s’ajoutent au coût.', 'Le remboursement anticipé intervient après la 12ᵉ mensualité de l’année choisie.', LOAN_NOTE],
    formulas: ['Échéance = C × r ÷ (1 − (1 + r)^−n) ; Intérêt k = capital restant × r', 'Taux d’endettement = (mensualité avec assurance + autres remboursements) ÷ revenus', 'Coût total = intérêts + assurance + frais de dossier + indemnités'],
    limits: [LOAN_NOTE, 'Le taux d’endettement est un repère de lecture : les critères réels sont ceux du prêteur. Aucune aide, prêt réglementé ni fiscalité n’est modélisé.'],
    example: '250 000 € avec 40 000 € d’apport, 3,6 % sur 20 ans : mensualité d’environ 1 300 € hors assurance.',
    compute: function (p) {
      var fr = R(C(p.prix) * p.frais / 100), emp = Math.max(0, C(p.prix) + fr - C(p.apport)), ins = R(emp * p.assurance / 100 / 12), dos = C(p.dossier);
      var base = { principalC: emp, annualPct: p.taux, n: p.duree, insuranceC: ins, feesC: dos };
      var a0 = T.amortize(base); if (a0.error) return { error: a0.error };
      var alt = T.amortize(Object.assign({}, base, { n: p.dureeAlt })), hasEx = p.anAnticipe > 0 && C(p.montantAnticipe) > 0;
      var a1 = hasEx ? T.amortize(Object.assign({}, base, { extra: [{ k: p.anAnticipe * 12, amountC: C(p.montantAnticipe), penaltyPct: p.penalite }], keep: p.mode })) : null;
      var mens = (a0.firstPayment || 0) + ins, charges = R((C(p.charges) + C(p.entretien)) / 12), rev = C(p.revenus);
      var endet = rev > 0 ? (mens + C(p.autres)) / rev * 100 : NaN, w = [];
      if (rev > 0 && endet > 35) w.push('Le taux d’endettement dépasse 35 %, repère souvent cité ; l’appréciation réelle revient au prêteur.');
      if (C(p.apport) < fr) w.push('L’apport ne couvre pas les frais d’acquisition : ils sont ajoutés à la somme empruntée.');
      var rows = [['Référence (' + p.duree + ' mois)', a0], ['Durée alternative (' + p.dureeAlt + ' mois)', alt]]; if (a1) rows.push(['Avec remboursement anticipé', a1]);
      var yr = function (a) { return a.rows.filter(function (r) { return r.k % 12 === 0; }); };
      var maxY = Math.ceil(a0.rows.length / 12), labels = []; for (var y = 0; y <= maxY; y++) labels.push('An ' + y);
      var bal = function (a) { var out = [emp]; for (var y2 = 1; y2 <= maxY; y2++) { var r = a.rows[y2 * 12 - 1]; out.push(r ? r.balance : 0); } return out; };
      var kp1 = [km('Mensualité avec assurance', mens, { tone: 'main' }), km('Montant emprunté', emp), km('Coût total du crédit', a0.totalCost), km('Intérêts totaux', a0.totalInterest), km('Coût mensuel propriétaire', mens + charges)];
      if (isFinite(endet)) kp1.push(kp('Taux d’endettement', endet, { tone: endet > 35 ? 'neg' : '' }));
      if (a1) { kp1.push(km('Économie totale avec l’anticipé', a0.totalCost - a1.totalCost, { tone: a0.totalCost - a1.totalCost > 0 ? 'pos' : 'neg' })); kp1.push(kmo('Durée avec l’anticipé', a1.periods)); }
      var ann = []; for (var y3 = 0; y3 * 12 < a0.rows.length; y3++) { var sl = a0.rows.slice(y3 * 12, y3 * 12 + 12); ann.push({ an: 'Année ' + (y3 + 1), interets: T.sum(sl, function (r) { return r.interest; }), capital: T.sum(sl, function (r) { return r.principal; }), assurance: T.sum(sl, function (r) { return r.insurance; }), restant: sl[sl.length - 1].balance }); }
      return { summary: 'Emprunt de ' + T.fmt0(emp) + ' : mensualité ' + T.fmt(mens) + ' assurance incluse, coût total du crédit ' + T.fmt0(a0.totalCost) + (a1 ? ' ; avec le remboursement anticipé, ' + T.fmt0(a1.totalCost) + '.' : '.'),
        kpis: kp1,
        charts: [{ type: 'line', title: 'Capital restant dû', labels: labels, series: [{ name: 'Référence', data: bal(a0) }, { name: 'Durée alternative', data: bal(alt), dashed: true }].concat(a1 ? [{ name: 'Avec anticipé', data: bal(a1), dashed: true }] : []), unit: 'money' },
          { type: 'bar', title: 'Composition du coût total', labels: rows.map(function (r) { return r[0]; }), stacked: true, unit: 'money', series: [{ name: 'Intérêts', data: rows.map(function (r) { return r[1].totalInterest; }) }, { name: 'Assurance', data: rows.map(function (r) { return r[1].totalInsurance; }) }, { name: 'Frais et indemnités', data: rows.map(function (r) { return r[1].fees + r[1].totalPenalty; }) }] }],
        table: { title: 'Amortissement par année (référence)', columns: [col('an', 'Année'), col('interets', 'Intérêts', 'money'), col('capital', 'Capital remboursé', 'money'), col('assurance', 'Assurance', 'money'), col('restant', 'Restant dû', 'money')], rows: ann },
        warnings: w };
    }
  });

  /* ------------------------------------------------------------ Probabilité d'atteindre un objectif (Monte-Carlo) */
  T.register({
    id: 'monte-carlo-objectif', cat: ['avance', 'epargne', 'objectifs'], popular: true, name: 'Probabilité d’atteindre un objectif (Monte-Carlo)',
    short: 'Des milliers de trajectoires aléatoires : chances d’atteindre votre objectif, fourchette de résultats, choc optionnel.',
    goal: 'Comprendre qu’un objectif n’est pas atteint « ou non » : il y a une probabilité, selon les hypothèses.',
    inputs: [M('depart', 'Capital de départ', 5000), M('mensuel', 'Versement mensuel', 300), M('objectif', 'Objectif à atteindre', 60000), I('annees', 'Horizon', 15, 'ans', 1, 40),
      PS('moyenne', 'Rendement annuel moyen supposé', 5, { min: -20, max: 25 }), P('volatilite', 'Volatilité annuelle supposée', 12, { max: 60 }), P('inflation', 'Inflation annuelle supposée', 2, { max: 20 }),
      S('base', 'L’objectif est exprimé en', [['reel', 'Euros d’aujourd’hui (corrigés de l’inflation)'], ['nominal', 'Euros de la date finale']], 'reel'),
      I('anChoc', 'Choc de marché l’année n° (0 = aucun)', 0, 'an', 0, 40), P('baisse', 'Baisse l’année du choc (%)', 30, { max: 90 }),
      I('tirages', 'Nombre de trajectoires', 2000, '', 200, 5000, { step: 100 }), I('graine', 'Graine aléatoire (même graine = mêmes résultats)', 42, '', 1, 999999)],
    hypotheses: ['Chaque année, un rendement est tiré dans une loi normale (moyenne et volatilité saisies), plancher à −95 %.', 'Les versements sont mensuels ; le rendement annuel tiré est appliqué mois par mois.', 'Les rendements des années sont indépendants : c’est un modèle volontairement simple.', 'La même graine redonne exactement les mêmes résultats.'],
    formulas: ['Rendement annuel tiré r ~ N(moyenne, volatilité) ; rendement mensuel = (1 + r)^(1/12) − 1', 'Solde(m) = solde(m−1) × (1 + rendement mensuel) + versement', 'Probabilité = trajectoires dont la valeur finale ≥ objectif ÷ nombre de trajectoires', 'Marge d’échantillonnage ≈ 1,96 × √(p(1−p) ÷ n)'],
    limits: ['Un modèle statistique n’est pas une prédiction : les marchés réels ont des queues de distribution plus épaisses et des périodes corrélées.', 'Ni frais ni fiscalité. Ce résultat n’est pas un conseil.'],
    example: '300 € par mois pendant 15 ans à 5 % moyen avec 12 % de volatilité : la fourchette est large, le résultat moyen ne dit pas tout.',
    compute: function (p) {
      var n = p.tirages, Y = p.annees, rand = T.rng(p.graine), start = C(p.depart), pay = C(p.mensuel), goal = C(p.objectif);
      var perYear = []; for (var y = 0; y <= Y; y++) perYear.push(new Array(n));
      var fin = new Array(n), defl = Math.pow(1 + p.inflation / 100, Y), target = p.base === 'reel' ? goal * defl : goal, ok = 0;
      for (var i = 0; i < n; i++) {
        var bal = start; perYear[0][i] = bal;
        for (var yy = 1; yy <= Y; yy++) {
          var r = (p.anChoc === yy) ? -p.baisse / 100 : p.moyenne / 100 + p.volatilite / 100 * T.normal(rand); if (r < -0.95) r = -0.95;
          var rm = Math.pow(1 + r, 1 / 12) - 1; for (var m = 0; m < 12; m++) bal = bal * (1 + rm) + pay;
          perYear[yy][i] = bal;
        }
        fin[i] = bal; if (bal >= target) ok++;
      }
      var sorted = perYear.map(function (a) { return a.slice().sort(function (a1, b1) { return a1 - b1; }).map(Math.round); });
      var pc = function (q) { return sorted.map(function (a) { return T.percentile(a, q); }); };
      var f = sorted[Y], prob = ok / n * 100, pr = ok / n, margin = 1.96 * Math.sqrt(pr * (1 - pr) / n) * 100, verse = start + pay * 12 * Y;
      var lo = f[0], hi = f[f.length - 1], bins = 16, step = Math.max(1, (T.percentile(f, 0.98) - lo) / bins), counts = [], labs = [];
      for (var b = 0; b < bins; b++) { counts.push(0); labs.push(T.fmt0(lo + step * b)); }
      f.forEach(function (v) { var k = Math.min(bins - 1, Math.floor((v - lo) / step)); counts[k]++; });
      var yl = []; for (var y2 = 0; y2 <= Y; y2++) yl.push('An ' + y2);
      var goalLine = yl.map(function (_, k) { return p.base === 'reel' ? Math.round(goal * Math.pow(1 + p.inflation / 100, k)) : goal; });
      var w = ['Simulation statistique : ce n’est pas une prédiction.'];
      if (p.anChoc > Y) w.push('L’année du choc dépasse l’horizon : aucun choc appliqué.');
      return { summary: 'Avec ces hypothèses, environ ' + T.fmtPct(prob, 0) + ' des trajectoires atteignent l’objectif (± ' + T.fmtPct(margin, 1) + ' d’échantillonnage). Fourchette finale : ' + T.fmt0(T.percentile(f, 0.1)) + ' à ' + T.fmt0(T.percentile(f, 0.9)) + '.',
        kpis: [kp('Probabilité d’atteindre l’objectif', prob, { tone: 'main' }), km('Médiane finale (P50)', T.percentile(f, 0.5)), km('Scénario bas (P10)', T.percentile(f, 0.1)), km('Scénario haut (P90)', T.percentile(f, 0.9)), km('Total versé', verse), kp('Trajectoires sous le total versé', f.filter(function (v) { return v < verse; }).length / n * 100)],
        charts: [{ type: 'line', title: 'Fourchette des trajectoires (euros de la date)', labels: yl, series: [{ name: 'P10', data: pc(0.1), dashed: true }, { name: 'Médiane', data: pc(0.5) }, { name: 'P90', data: pc(0.9), dashed: true }, { name: 'Objectif', data: goalLine, dashed: true }], unit: 'money' },
          { type: 'bar', title: 'Répartition des valeurs finales (nombre de trajectoires)', labels: labs, series: [{ name: 'Trajectoires', data: counts }], unit: 'num' }],
        table: { title: 'Centiles par année', columns: [col('an', 'Année'), col('p10', 'P10', 'money'), col('p50', 'P50', 'money'), col('p90', 'P90', 'money')], rows: yl.map(function (l, k) { return { an: l, p10: T.percentile(sorted[k], 0.1), p50: T.percentile(sorted[k], 0.5), p90: T.percentile(sorted[k], 0.9) }; }) },
        warnings: w };
    }
  });

  /* ------------------------------------------------------------ Retraite : capital nécessaire (euros d'aujourd'hui) */
  T.register({
    id: 'retraite-capital', cat: ['avance', 'epargne', 'objectifs', 'patrimoine'], popular: true, name: 'Retraite : capital nécessaire',
    short: 'Revenu souhaité, pension estimée, épargne et versements : capital visé, capital projeté et effort supplémentaire.',
    goal: 'Estimer l’écart entre le capital que vous auriez et celui qu’il faudrait pour financer le revenu voulu.',
    inputs: [I('age', 'Âge actuel', 35, 'ans', 18, 70), I('ageRetraite', 'Âge de départ à la retraite', 64, 'ans', 40, 75), I('ageFin', 'Âge jusqu’auquel financer', 90, 'ans', 60, 110),
      M('revenuCible', 'Revenu mensuel souhaité (euros d’aujourd’hui)', 2500), M('pension', 'Pension mensuelle estimée (euros d’aujourd’hui)', 1500), M('epargne', 'Épargne actuelle', 20000), M('versement', 'Versement mensuel actuel', 300),
      PS('rendement', 'Rendement annuel supposé avant la retraite', 4, { min: -10, max: 20 }), PS('rendementRetraite', 'Rendement annuel supposé pendant la retraite', 2.5, { min: -10, max: 20 }), P('inflation', 'Inflation annuelle supposée', 2, { max: 20 })],
    hypotheses: ['Tous les montants sont en euros d’aujourd’hui : les rendements sont convertis en rendements réels ((1 + rendement) ÷ (1 + inflation) − 1).', 'Les versements et retraits sont mensuels, à rendement constant ; aucune fiscalité ni frais.', 'La pension estimée est une donnée que vous saisissez ; le simulateur ne la calcule pas.', 'Le capital est supposé épuisé à l’âge choisi.'],
    formulas: ['Capital visé = besoin mensuel × (1 − (1 + r)^−m) ÷ r, avec besoin = revenu souhaité − pension', 'Capital projeté = épargne × (1 + r)^n + versement × ((1 + r)^n − 1) ÷ r', 'Versement nécessaire = (capital visé − épargne capitalisée) × r ÷ ((1 + r)^n − 1)'],
    limits: ['Résultat pédagogique : il ne remplace ni un relevé de carrière, ni un conseil de retraite personnalisé.', 'Les rendements futurs ne sont pas garantis ; les régimes de retraite évoluent.'],
    example: '35 ans, départ à 64 ans, 2 500 € souhaités dont 1 500 € de pension, 20 000 € d’épargne et 300 € par mois.',
    compute: function (p) {
      if (p.ageRetraite <= p.age) return { error: 'L’âge de départ doit être supérieur à l’âge actuel.' };
      if (p.ageFin <= p.ageRetraite) return { error: 'L’âge jusqu’auquel financer doit être supérieur à l’âge de départ.' };
      var real = function (r) { return (1 + r / 100) / (1 + p.inflation / 100) - 1; }, mo = function (a) { return Math.pow(1 + a, 1 / 12) - 1; };
      var r1 = mo(real(p.rendement)), r2 = mo(real(p.rendementRetraite)), n = (p.ageRetraite - p.age) * 12, m = (p.ageFin - p.ageRetraite) * 12;
      var besoin = Math.max(0, C(p.revenuCible) - C(p.pension)), ep = C(p.epargne), ver = C(p.versement);
      var af = function (r, k) { return Math.abs(r) < 1e-12 ? k : (1 - Math.pow(1 + r, -k)) / r; }, fv = function (r, k) { return Math.abs(r) < 1e-12 ? k : (Math.pow(1 + r, k) - 1) / r; };
      var visé = R(besoin * af(r2, m)), proj = R(ep * Math.pow(1 + r1, n) + ver * fv(r1, n)), ecart = proj - visé;
      var verNec = visé > ep * Math.pow(1 + r1, n) ? R((visé - ep * Math.pow(1 + r1, n)) / fv(r1, n)) : 0;
      var soutenable = R(proj / af(r2, m)) + C(p.pension), cover = visé > 0 ? Math.min(100, proj / visé * 100) : 100;
      var labels = [], data = [], bal = ep, a, mm;
      for (a = p.age; a <= p.ageFin; a++) { labels.push(a + ' ans'); data.push(R(bal)); for (mm = 0; mm < 12; mm++) { if (a < p.ageRetraite) bal = bal * (1 + r1) + ver; else bal = Math.max(0, bal * (1 + r2) - besoin); } }
      var w = []; if (besoin === 0) w.push('La pension estimée couvre déjà le revenu souhaité : aucun capital n’est nécessaire dans ce scénario.');
      if (ecart < 0) w.push('Avec ces hypothèses, le capital projeté est inférieur au capital visé : l’écart se comble en épargnant davantage, en partant plus tard, ou en visant un revenu plus bas.');
      return { summary: 'Capital visé à ' + p.ageRetraite + ' ans : ' + T.fmt0(visé) + ' ; capital projeté : ' + T.fmt0(proj) + (ecart >= 0 ? ' (excédent ' + T.fmt0(ecart) + ').' : ' (manque ' + T.fmt0(-ecart) + ').'),
        kpis: [km('Capital visé', visé, { tone: 'main' }), km('Capital projeté', proj), km(ecart >= 0 ? 'Excédent' : 'Manque', Math.abs(ecart), { tone: ecart >= 0 ? 'pos' : 'neg' }), km('Versement mensuel nécessaire', verNec), km('Revenu mensuel soutenable', soutenable), kp('Part du capital visé couverte', cover)],
        charts: [{ type: 'line', title: 'Capital par âge (euros d’aujourd’hui)', labels: labels, series: [{ name: 'Capital projeté', data: data }], unit: 'money' }],
        table: { title: 'Capital par âge', columns: [col('age', 'Âge'), col('capital', 'Capital', 'money')], rows: labels.map(function (l, k) { return { age: l, capital: data[k] }; }) }, warnings: w };
    }
  });

  /* ------------------------------------------------------------ Indépendance financière (règle des 4 %) */
  T.register({
    id: 'independance-financiere', cat: ['avance', 'epargne', 'objectifs', 'patrimoine'], name: 'Indépendance financière (règle des 4 %)',
    short: 'Capital nécessaire pour vivre de son patrimoine, avancement et nombre d’années pour y arriver.',
    goal: 'Voir quel capital couvrirait vos dépenses avec un taux de retrait choisi, et dans combien de temps vous pourriez l’atteindre.',
    inputs: [M('depenses', 'Dépenses mensuelles à couvrir', 2000), M('passifs', 'Revenus mensuels déjà garantis (hors épargne)', 0), P('retrait', 'Taux de retrait annuel supposé', 4, { min: 1, max: 10 }),
      M('epargne', 'Épargne actuelle', 30000), M('versement', 'Versement mensuel', 800), PS('rendement', 'Rendement annuel supposé', 5, { min: -10, max: 20 }), P('inflation', 'Inflation annuelle supposée', 2, { max: 20 })],
    hypotheses: ['Capital visé = dépenses annuelles à couvrir ÷ taux de retrait ; 4 % est un repère discuté, pas une règle garantie.', 'Calcul en euros d’aujourd’hui : rendement réel = (1 + rendement) ÷ (1 + inflation) − 1.', 'Aucune fiscalité ni frais ; versements mensuels constants en euros d’aujourd’hui.'],
    formulas: ['Capital visé = (dépenses − revenus garantis) × 12 ÷ taux de retrait', 'Solde(m) = solde(m−1) × (1 + r) + versement, r = rendement réel mensuel'],
    limits: ['Le taux de retrait « sûr » dépend de la durée, des marchés et de la fiscalité : ce simulateur illustre un ordre de grandeur, pas un plan.'],
    example: '2 000 € de dépenses, 4 % de retrait : capital visé de 600 000 €.',
    compute: function (p) {
      var need = Math.max(0, C(p.depenses) - C(p.passifs)) * 12, cible = R(need / (p.retrait / 100));
      var real = (1 + p.rendement / 100) / (1 + p.inflation / 100) - 1, ann = real * 100, ep = C(p.epargne), ver = C(p.versement);
      var n = T.monthsToTarget(ep, ver, ann, cible, 1200), prog = cible > 0 ? Math.min(100, ep / cible * 100) : 100, g = T.grow({ startC: ep, monthlyC: ver, annualPct: ann, months: Math.min(600, n == null ? 600 : Math.max(n, 12)) });
      var labels = [], s1 = [], s2 = [], rows = g.rows; for (var y = 0; y * 12 < rows.length; y++) { var r = rows[Math.min(rows.length - 1, y * 12 + 11)]; labels.push('An ' + (y + 1)); s1.push(r.balance); s2.push(cible); }
      var w = []; if (cible === 0) w.push('Les revenus garantis couvrent déjà les dépenses : aucun capital n’est nécessaire.'); if (n == null && cible > 0) w.push('Avec ces versements, le capital visé n’est pas atteint en 100 ans.');
      return { summary: 'Capital visé : ' + T.fmt0(cible) + (n == null ? ' (non atteint en 100 ans).' : ' ; atteint dans environ ' + Math.floor(n / 12) + ' an(s) et ' + (n % 12) + ' mois, en euros d’aujourd’hui.'),
        kpis: [km('Capital visé', cible, { tone: 'main' }), kp('Avancement actuel', prog), n == null ? kt('Délai pour y arriver', 'Non atteint') : kmo('Délai pour y arriver', n), km('Dépenses annuelles à couvrir', need)],
        charts: [{ type: 'line', title: 'Capital projeté et capital visé', labels: labels, series: [{ name: 'Capital projeté', data: s1 }, { name: 'Capital visé', data: s2, dashed: true }], unit: 'money' }], warnings: w };
    }
  });
})(typeof window !== 'undefined' ? window : globalThis);

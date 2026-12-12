/* Catalogue 4/4 — Patrimoine, projets, indépendant, impôts pédagogiques, imprévus, résilience, scénarios, avancé. */
(function (G) {
  'use strict';
  var T = G.KALIX, h = T.h, C = T.C, R = T.roundHalfAway;
  var M = h.M, MS = h.MS, P = h.P, PS = h.PS, I = h.I, N = h.N, S = h.S, B = h.B, Rw = h.R, km = h.km, kp = h.kp, kt = h.kt, kmo = h.kmo, kn = h.kn, col = h.col;

  /* 19.1 / 19.2 Patrimoine */
  T.register({
    id: 'patrimoine', cat: ['patrimoine'], popular: true, name: 'Projection d’un patrimoine fictif',
    short: 'Épargne, biens et dettes avec leur propre hypothèse d’évolution, en trois scénarios.',
    goal: 'Visualiser l’évolution d’un patrimoine net selon des hypothèses explicites.',
    inputs: [I('annees', 'Horizon', 10, 'ans', 1, 40), M('versement', 'Épargne ajoutée chaque année', 3000), PS('ecart', 'Écart des scénarios (± points)', 1.5, { min: 0, max: 10 }),
      Rw('elements', 'Éléments', [h.ct('nom', 'Élément'), h.cs('type', 'Type', [['actif', 'Actif'], ['dette', 'Dette']], 'actif'), h.cm('valeur', 'Valeur actuelle'), h.cp('taux', 'Évolution / an %'), h.cm('remb', 'Remboursement / an (dette)')],
        [{ nom: 'Épargne disponible', type: 'actif', valeur: 8000, taux: 2, remb: 0 }, { nom: 'Logement', type: 'actif', valeur: 210000, taux: 1, remb: 0 }, { nom: 'Véhicule', type: 'actif', valeur: 9000, taux: -12, remb: 0 }, { nom: 'Prêt immobilier', type: 'dette', valeur: 150000, taux: 0, remb: 8400 }])],
    hypotheses: ['L’épargne ajoutée est versée sur le premier actif de la liste.', 'Une dette diminue du remboursement annuel net de ses intérêts éventuels (taux de la ligne).', 'Scénario prudent = taux des actifs − écart ; ambitieux = + écart.', 'Projection non garantie.'],
    formulas: ['Actif(k) = actif(k−1) × (1 + taux)', 'Dette(k) = max(0, dette(k−1) × (1 + taux) − remboursement)', 'Patrimoine net = Σ actifs − Σ dettes'], limits: ['Ce n’est pas une prévision : changez les hypothèses pour voir leur poids.'],
    example: 'Un véhicule perd de la valeur chaque année, un prêt diminue avec ses remboursements.',
    compute: function (p) {
      function proj(shift) { var vals = p.elements.map(function (e) { return C(e.valeur); }), out = []; for (var y = 1; y <= p.annees; y++) { p.elements.forEach(function (e, i) { if (e.type === 'dette') vals[i] = Math.max(0, R(vals[i] * (1 + e.taux / 100)) - C(e.remb)); else vals[i] = R(vals[i] * (1 + (e.taux + shift) / 100)); }); var fa = p.elements.findIndex(function (e) { return e.type === 'actif'; }); if (fa >= 0) vals[fa] += C(p.versement); out.push({ vals: vals.slice(), net: p.elements.reduce(function (a, e, i) { return a + (e.type === 'dette' ? -vals[i] : vals[i]); }, 0) }); } return out; }
      var base = proj(0), lo = proj(-p.ecart), hi = proj(p.ecart), lab = base.map(function (x, i) { return 'An ' + (i + 1); });
      var net0 = T.sum(p.elements, function (e) { return e.type === 'dette' ? -C(e.valeur) : C(e.valeur); });
      return { summary: 'Patrimoine net estimé dans ' + p.annees + ' ans : entre ' + T.fmt0(lo[lo.length - 1].net) + ' et ' + T.fmt0(hi[hi.length - 1].net) + '.',
        kpis: [km('Patrimoine net actuel', net0), km('Intermédiaire', base[base.length - 1].net, { tone: 'main' }), km('Prudent', lo[lo.length - 1].net), km('Ambitieux', hi[hi.length - 1].net)],
        charts: [{ type: 'line', title: 'Patrimoine net selon les hypothèses', labels: lab, series: [{ name: 'Prudent', data: lo.map(function (x) { return x.net; }), dashed: true }, { name: 'Intermédiaire', data: base.map(function (x) { return x.net; }) }, { name: 'Ambitieux', data: hi.map(function (x) { return x.net; }), dashed: true }], unit: 'money' }],
        table: { title: 'Éléments en fin d’horizon (intermédiaire)', columns: [col('nom', 'Élément'), col('type', 'Type'), col('debut', 'Aujourd’hui', 'money'), col('fin', 'Fin', 'money')], rows: p.elements.map(function (e, i) { return { nom: e.nom, type: e.type === 'dette' ? 'Dette' : 'Actif', debut: C(e.valeur), fin: base[base.length - 1].vals[i] }; }) },
        warnings: ['Projection non garantie, établie uniquement à partir de vos hypothèses.'] };
    }
  });

  /* 19.3 Projet personnel */
  T.register({
    id: 'projet-personnel', cat: ['projets', 'objectifs'], name: 'Projet personnel',
    short: 'Coût, échéance, versements et marge pour imprévus : êtes-vous dans les temps ?',
    goal: 'Suivre la faisabilité d’un projet à date fixe.',
    inputs: [M('cout', 'Coût estimé du projet', 8000), P('imprevus', 'Marge pour imprévus', 10, { max: 100 }), I('echeance', 'Échéance', 18, 'mois', 1, 240), M('deja', 'Déjà réuni', 1500), M('versement', 'Versement mensuel prévu', 350)],
    hypotheses: ['Sans rendement.'], formulas: ['Besoin = coût × (1 + marge)', 'Projection à l’échéance = déjà + versement × mois', 'Versement nécessaire = (besoin − déjà) ÷ mois'], limits: [],
    example: '8 000 € + 10 % = 8 800 € à réunir en 18 mois.',
    compute: function (p) {
      var need = R(C(p.cout) * (1 + p.imprevus / 100)), proj = C(p.deja) + C(p.versement) * p.echeance, req = Math.max(0, Math.ceil((need - C(p.deja)) / p.echeance)), lab = [], s = [];
      for (var m = 0; m <= p.echeance; m++) { lab.push('M' + m); s.push(C(p.deja) + C(p.versement) * m); }
      return { summary: proj >= need ? 'Projet financé à l’échéance avec ' + T.fmt(proj - need) + ' d’avance.' : 'Il manquerait ' + T.fmt(need - proj) + ' à l’échéance.',
        kpis: [km('Besoin total', need), km('Projection à l’échéance', proj, { tone: proj >= need ? 'pos' : 'neg' }), km('Versement nécessaire', req, { tone: 'main' }), kp('Progression actuelle', need ? C(p.deja) / need * 100 : 0)],
        charts: [{ type: 'line', title: 'Progression', labels: lab, series: [{ name: 'Réuni', data: s }, { name: 'Besoin', data: lab.map(function () { return need; }), dashed: true }], unit: 'money' }] };
    }
  });

  /* 19.8 Comparaison de projets */
  T.register({
    id: 'comparaison-projets', cat: ['projets', 'scenarios'], name: 'Comparer des projets',
    short: 'Coût, durée, marge et versement possible : effort mensuel et délai de chaque projet.',
    goal: 'Choisir l’ordre de vos projets en connaissance de cause.',
    inputs: [Rw('projets', 'Projets (fictifs)', [h.ct('nom', 'Projet'), h.cm('cout', 'Coût'), h.cn('duree', 'Durée souhaitée (mois)', 12, 1, 240), h.cp('marge', 'Marge %', 10, { min: 0, max: 100 }), h.cm('versement', 'Versement possible / mois')],
      [{ nom: 'Cuisine', cout: 6000, duree: 18, marge: 15, versement: 300 }, { nom: 'Vélo électrique', cout: 1800, duree: 8, marge: 5, versement: 150 }, { nom: 'Permis de conduire', cout: 1600, duree: 10, marge: 20, versement: 120 }])],
    hypotheses: ['Versements constants, sans rendement ; la marge couvre les imprévus éventuels.'], formulas: ['Effort = coût × (1 + marge) ÷ durée', 'Délai réel = ⌈coût × (1 + marge) ÷ versement possible⌉'], limits: [],
    example: 'Un projet peut tenir dans les délais seulement si le versement couvre l’effort.',
    compute: function (p) {
      var rows = p.projets.map(function (x) { var need = R(C(x.cout) * (1 + x.marge / 100)), eff = Math.ceil(need / x.duree), delai = C(x.versement) > 0 ? Math.ceil(need / C(x.versement)) : null; return { nom: x.nom, besoin: need, effort: eff, versement: C(x.versement), delai: T.fmtMonths(delai), ok: delai != null && delai <= x.duree ? 'Oui' : 'Non' }; });
      return { summary: rows.filter(function (r) { return r.ok === 'Oui'; }).length + ' projet(s) sur ' + rows.length + ' tiennent dans la durée souhaitée.',
        kpis: [km('Effort mensuel total', T.sum(rows, function (r) { return r.effort; }), { tone: 'main' }), km('Versements possibles totaux', T.sum(rows, function (r) { return r.versement; })), km('Besoin total', T.sum(rows, function (r) { return r.besoin; }))],
        charts: [{ type: 'bar', title: 'Effort nécessaire et versement possible', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Effort nécessaire', data: rows.map(function (r) { return r.effort; }) }, { name: 'Versement possible', data: rows.map(function (r) { return r.versement; }) }], unit: 'money' }],
        table: { title: 'Projets', columns: [col('nom', 'Projet'), col('besoin', 'Besoin', 'money'), col('effort', 'Effort / mois', 'money'), col('versement', 'Possible / mois', 'money'), col('delai', 'Délai réel'), col('ok', 'Dans les temps')], rows: rows } };
    }
  });

  /* 19.4 / 19.6 Rentabilité et trésorerie de projet */
  T.register({
    id: 'rentabilite-projet', cat: ['projets', 'independant'], name: 'Rentabilité et trésorerie d’un projet',
    short: 'Investissement initial, recettes et coûts mensuels : résultat cumulé et mois de retour.',
    goal: 'Comprendre quand un petit projet fictif devient rentable.',
    inputs: [M('investissement', 'Investissement initial', 2500), I('mois', 'Horizon', 18, 'mois', 1, 120), M('recettes', 'Recettes mensuelles au départ', 400), PS('croissance', 'Croissance mensuelle des recettes', 5, { min: -50, max: 50 }), M('couts', 'Coûts mensuels', 250)],
    hypotheses: ['Croissance composée des recettes chaque mois.'], formulas: ['Résultat du mois = recettes − coûts', 'Trésorerie cumulée = −investissement + Σ résultats'], limits: ['Fiscalité et cotisations non incluses.'],
    example: 'Le point de retour est le premier mois où la trésorerie cumulée redevient positive.',
    compute: function (p) {
      var c = -C(p.investissement), lab = [], s = [], back = null, rows = [], tr = 0, tc = 0;
      for (var m = 1; m <= p.mois; m++) { var r = R(C(p.recettes) * Math.pow(1 + p.croissance / 100, m - 1)), res = r - C(p.couts); c += res; tr += r; tc += C(p.couts); if (back === null && c >= 0) back = m; lab.push('M' + m); s.push(c); rows.push({ mois: 'M' + m, recettes: r, couts: C(p.couts), resultat: res, cumul: c }); }
      return { summary: back ? 'Investissement récupéré au mois ' + back + '.' : 'Investissement non récupéré sur l’horizon.',
        kpis: [kt('Mois de retour', back ? 'M' + back : 'Non atteint', { tone: 'main' }), km('Trésorerie finale', c, { tone: h.tone(c) }), km('Recettes totales', tr), km('Coûts totaux', tc + C(p.investissement))],
        charts: [{ type: 'bar', title: 'Trésorerie cumulée', labels: lab, series: [{ name: 'Cumul', data: s }], unit: 'money' }],
        table: { title: 'Mois par mois', columns: [col('mois', 'Mois'), col('recettes', 'Recettes', 'money'), col('couts', 'Coûts', 'money'), col('resultat', 'Résultat', 'money'), col('cumul', 'Cumul', 'money')], rows: rows } };
    }
  });

  /* 19.5 Seuil de rentabilité */
  T.register({
    id: 'seuil-rentabilite', cat: ['independant', 'projets'], name: 'Seuil de rentabilité',
    short: 'Coûts fixes, coût variable et prix unitaire : le volume minimal à vendre.',
    goal: 'Savoir à partir de combien de ventes une activité couvre ses coûts.',
    inputs: [M('fixes', 'Coûts fixes (période)', 1200), M('variable', 'Coût variable par unité', 6), M('prix', 'Prix de vente unitaire', 15), N('volume', 'Volume prévu', 180, 'unités', 0, 1e7, 1)],
    hypotheses: ['Prix et coût variable constants.'], formulas: ['Marge unitaire = prix − coût variable', 'Seuil = ⌈coûts fixes ÷ marge unitaire⌉', 'Résultat = volume × marge − coûts fixes'], limits: ['Si la marge unitaire est nulle ou négative, aucun seuil n’existe.'],
    example: '1 200 € ÷ 9 € de marge = 134 unités.',
    compute: function (p) {
      var mu = C(p.prix) - C(p.variable); if (mu <= 0) return { error: 'La marge unitaire est nulle ou négative : il n’existe pas de seuil de rentabilité.' };
      var seuil = Math.ceil(C(p.fixes) / mu), res = Math.round(p.volume) * mu - C(p.fixes), lab = [], s = [], maxV = Math.max(seuil * 2, Math.round(p.volume) * 1.3), st = Math.max(1, Math.round(maxV / 12));
      for (var v = 0; v <= maxV; v += st) { lab.push(String(v)); s.push(v * mu - C(p.fixes)); }
      return { summary: 'Seuil de rentabilité : ' + seuil + ' unités (' + T.fmt(seuil * C(p.prix)) + ' de chiffre d’affaires).',
        kpis: [kn('Seuil (unités)', seuil, { tone: 'main' }), km('Chiffre d’affaires au seuil', seuil * C(p.prix)), km('Marge unitaire', mu), km('Résultat au volume prévu', res, { tone: h.tone(res) }), kp('Taux de marge', C(p.prix) ? mu / C(p.prix) * 100 : 0)],
        charts: [{ type: 'line', title: 'Résultat selon le volume', labels: lab, series: [{ name: 'Résultat', data: s }], unit: 'money' }] };
    }
  });

  /* 19.7 Activité indépendante */
  T.register({
    id: 'independant', cat: ['independant', 'revenus'], name: 'Activité indépendante (pédagogique)',
    short: 'Chiffre d’affaires, frais, taux de cotisations et d’impôt saisis par vous : revenu net estimé.',
    goal: 'Comprendre le passage du chiffre d’affaires au revenu disponible.',
    inputs: [M('ca', 'Chiffre d’affaires mensuel', 3000), M('frais', 'Frais professionnels mensuels', 300), P('cotisations', 'Taux de cotisations (hypothèse, sur la base choisie)', 22), S('base', 'Base des cotisations', [['ca', 'Chiffre d’affaires'], ['benefice', 'Bénéfice (CA − frais)']], 'ca'), P('impot', 'Taux d’impôt (hypothèse)', 2), M('cible', 'Revenu net mensuel visé', 2000)],
    hypotheses: ['Tous les taux sont saisis par vous : ce simulateur ne calcule aucune obligation fiscale ou sociale réelle.'], formulas: ['Cotisations = base × taux', 'Impôt = CA × taux d’impôt', 'Net = CA − frais − cotisations − impôt', 'CA nécessaire pour la cible : résolu à partir des mêmes taux'], limits: ['Les régimes réels comportent des plafonds, abattements et seuils non simulés ici.'],
    example: '3 000 € de CA avec 22 % + 2 % saisis donnent 1 980 € net.',
    compute: function (p) {
      var ca = C(p.ca), fr = C(p.frais), base = p.base === 'ca' ? ca : Math.max(0, ca - fr), co = R(base * p.cotisations / 100), im = R(ca * p.impot / 100), net = ca - fr - co - im;
      var t = C(p.cible), k = p.base === 'ca' ? (1 - p.cotisations / 100 - p.impot / 100) : (1 - p.cotisations / 100 - p.impot / 100), needed = k > 0 ? Math.ceil(p.base === 'ca' ? (t + fr) / k : (t + fr * (1 - p.cotisations / 100)) / k) : NaN;
      return { summary: 'Revenu net estimé : ' + T.fmt(net) + ' par mois.',
        kpis: [km('Net mensuel estimé', net, { tone: 'main' }), km('Cotisations', co), km('Impôt', im), kp('Part du CA conservée', ca ? net / ca * 100 : 0), km('CA nécessaire pour la cible', needed, { allowInfinite: true })],
        charts: [{ type: 'donut', title: 'Répartition du chiffre d’affaires', labels: ['Frais', 'Cotisations', 'Impôt', 'Net'], series: [{ name: 'Montant', data: [fr, co, im, Math.max(0, net)] }], unit: 'money' }],
        steps: ['Base : ' + T.fmt(base), 'Cotisations : ' + T.fmt(base) + ' × ' + T.fmtPct(p.cotisations) + ' = ' + T.fmt(co), 'Impôt : ' + T.fmt(ca) + ' × ' + T.fmtPct(p.impot) + ' = ' + T.fmt(im), 'Net : ' + T.fmt(ca) + ' − ' + T.fmt(fr) + ' − ' + T.fmt(co) + ' − ' + T.fmt(im) + ' = ' + T.fmt(net)],
        warnings: ['Outil pédagogique : vérifiez vos taux réels auprès des organismes compétents.'] };
    }
  });

  /* Impôt progressif pédagogique */
  T.register({
    id: 'impot-progressif', cat: ['impots'], name: 'Comprendre un impôt progressif',
    short: 'Un barème par tranches que vous saisissez : impôt, taux moyen et taux marginal.',
    goal: 'Comprendre pourquoi le taux marginal n’est pas le taux appliqué à tout le revenu.',
    inputs: [M('revenu', 'Revenu imposable annuel', 32000), N('parts', 'Nombre de parts (diviseur)', 1, '', 1, 20, 0.5, { help: 'Le revenu est divisé par ce nombre, l’impôt par part est multiplié d’autant. Mécanisme simplifié, sans plafonnement.' }),
      Rw('tranches', 'Barème d’exemple (fictif, à remplacer par un barème officiel)', [h.cm('de', 'À partir de'), h.cp('taux', 'Taux %', 0, { min: 0, max: 100 })], [{ de: 0, taux: 0 }, { de: 10000, taux: 10 }, { de: 25000, taux: 25 }, { de: 75000, taux: 40 }])],
    hypotheses: ['Le barème proposé est FICTIF et arrondi pour l’exemple. Pour un calcul réel, saisissez le barème officiel en vigueur.'], formulas: ['Impôt = Σ (part du revenu dans la tranche × taux de la tranche)', 'Taux moyen = impôt ÷ revenu', 'Taux marginal = taux de la dernière tranche atteinte'], limits: ['Aucune décote, réduction, crédit d’impôt ni plafonnement n’est appliqué.'],
    example: 'Avec le barème fictif, 32 000 € donnent 3 250 € d’impôt : taux moyen 10,2 %, marginal 25 %.',
    compute: function (p) {
      var br = p.tranches.map(function (t) { return { fromC: C(t.de), pct: t.taux }; }), part = R(C(p.revenu) / p.parts), r = T.progressiveTax(part, br), tax = R(r.tax * p.parts);
      return { summary: 'Impôt estimé avec ce barème : ' + T.fmt(tax) + ' (taux moyen ' + T.fmtPct(C(p.revenu) ? tax / C(p.revenu) * 100 : 0) + ').',
        kpis: [km('Impôt estimé', tax, { tone: 'main' }), kp('Taux moyen', C(p.revenu) ? tax / C(p.revenu) * 100 : 0), kp('Taux marginal', r.marginal), km('Revenu après impôt', C(p.revenu) - tax)],
        charts: [{ type: 'bar', title: 'Impôt par tranche (pour une part)', labels: r.detail.map(function (d) { return T.fmtPct(d.pct, 0); }), series: [{ name: 'Impôt', data: r.detail.map(function (d) { return d.tax; }) }], unit: 'money' }],
        table: { title: 'Détail par tranche (pour une part)', columns: [col('tr', 'Tranche'), col('base', 'Revenu dans la tranche', 'money'), col('pct', 'Taux', 'pct'), col('tax', 'Impôt', 'money')], rows: r.detail.map(function (d) { return { tr: T.fmt0(d.from) + ' → ' + (isFinite(d.to) ? T.fmt0(d.to) : '…'), base: d.base, pct: d.pct, tax: d.tax }; }) },
        warnings: ['Barème d’exemple fictif : ce résultat n’est pas votre impôt.'] };
    }
  });

  /* 20.1 / 15.8 Dépense exceptionnelle */
  T.register({
    id: 'depense-imprevue', cat: ['imprevus', 'famille'], popular: true, name: 'Dépense imprévue',
    short: 'Une réparation, une panne, un frais médical : son impact sur les mois suivants, payé d’un coup ou étalé.',
    goal: 'Voir comment absorber une dépense imprévue.',
    inputs: [M('revenu', 'Revenu mensuel', 2100), M('depenses', 'Dépenses mensuelles', 1850), M('epargne', 'Épargne disponible', 900), M('montant', 'Dépense imprévue', 1300), I('mois', 'Survient au mois', 2, '', 1, 24), I('etalement', 'Payée en', 1, 'fois', 1, 24), I('horizon', 'Horizon', 12, 'mois', 3, 36)],
    hypotheses: ['Un paiement en plusieurs fois est simulé sans frais.'], formulas: ['Épargne(m) = épargne(m−1) + revenu − dépenses − part de l’imprévu'], limits: [],
    example: '1 300 € en une fois avec 900 € d’épargne et 250 € de marge mensuelle.',
    compute: function (p) {
      var parts = T.allocate(C(p.montant), Array.apply(null, Array(p.etalement)).map(function () { return 1; })), bal = C(p.epargne), base = C(p.epargne), lab = [], s = [], s0 = [], minB = bal, rec = null;
      for (var m = 1; m <= p.horizon; m++) { var k = m - p.mois, imp = k >= 0 && k < parts.length ? parts[k] : 0, r = C(p.revenu) - C(p.depenses); bal += r - imp; base += r; minB = Math.min(minB, bal); if (rec === null && m >= p.mois + parts.length - 1 && bal >= C(p.epargne)) rec = m; lab.push('M' + m); s.push(bal); s0.push(base); }
      return { summary: 'Épargne la plus basse : ' + T.fmt(minB) + (rec ? ' ; niveau initial retrouvé au mois ' + rec + '.' : '.'),
        kpis: [km('Épargne la plus basse', minB, { tone: minB < 0 ? 'neg' : 'main' }), kt('Retour au niveau initial', rec ? 'M' + rec : 'Non atteint'), km('Mensualité de l’imprévu', parts[0]), km('Écart final avec / sans imprévu', bal - base)],
        charts: [{ type: 'line', title: 'Épargne', labels: lab, series: [{ name: 'Avec l’imprévu', data: s }, { name: 'Sans imprévu', data: s0, dashed: true }], unit: 'money' }],
        warnings: minB < 0 ? ['L’épargne ne suffit pas à absorber la dépense au moment où elle survient.'] : [] };
    }
  });

  /* 20.2 Baisse de revenus */
  T.register({
    id: 'baisse-revenus', cat: ['imprevus', 'revenus', 'resilience'], name: 'Baisse de revenus',
    short: 'Une baisse temporaire ou durable : combien de temps la réserve tient-elle ?',
    goal: 'Anticiper une baisse de revenus.',
    inputs: [M('revenu', 'Revenu mensuel', 2400), M('depenses', 'Dépenses mensuelles', 2000), M('epargne', 'Épargne disponible', 2500), P('baisse', 'Baisse', 25), I('debut', 'À partir du mois', 2, '', 1, 36), S('nature', 'Nature', [['temporaire', 'Temporaire'], ['durable', 'Durable']], 'temporaire'), I('duree', 'Durée (si temporaire)', 6, 'mois', 1, 36), P('ajustement', 'Réduction de dépenses que vous appliqueriez', 0, { max: 80 }), I('horizon', 'Horizon', 18, 'mois', 3, 60)],
    hypotheses: ['La réduction de dépenses s’applique pendant la baisse.'], formulas: ['Revenu réduit = revenu × (1 − baisse)'], limits: [],
    example: '−25 % sur 2 400 € = 600 € de moins par mois.',
    compute: function (p) {
      var bal = C(p.epargne), lab = [], s = [], minB = bal, empty = null;
      for (var m = 1; m <= p.horizon; m++) { var on = m >= p.debut && (p.nature === 'durable' || m < p.debut + p.duree); var rv = on ? R(C(p.revenu) * (1 - p.baisse / 100)) : C(p.revenu), dp = on ? R(C(p.depenses) * (1 - p.ajustement / 100)) : C(p.depenses); bal += rv - dp; minB = Math.min(minB, bal); if (empty === null && bal < 0) empty = m; lab.push('M' + m); s.push(bal); }
      return { summary: empty ? 'La réserve est épuisée au mois ' + empty + '.' : 'La réserve tient sur l’horizon ; point bas : ' + T.fmt(minB) + '.',
        kpis: [km('Point bas de l’épargne', minB, { tone: minB < 0 ? 'neg' : 'main' }), kt('Réserve épuisée', empty ? 'Au mois ' + empty : 'Non'), km('Écart mensuel pendant la baisse', R(C(p.revenu) * (1 - p.baisse / 100)) - R(C(p.depenses) * (1 - p.ajustement / 100)))],
        charts: [{ type: 'line', title: 'Épargne', labels: lab, series: [{ name: 'Épargne', data: s }], unit: 'money' }] };
    }
  });

  /* 20.4 Augmentation de charges */
  T.register({
    id: 'augmentation-charges', cat: ['imprevus', 'depenses', 'inflation'], name: 'Augmentation de plusieurs charges',
    short: 'Plusieurs dépenses augmentent en même temps : l’effet sur la marge mensuelle.',
    goal: 'Mesurer l’effet combiné de plusieurs hausses.',
    inputs: [M('revenu', 'Revenu mensuel', 2300), Rw('charges', 'Charges', [h.ct('nom', 'Charge'), h.cm('montant', 'Mensuel'), h.cp('hausse', 'Hausse %')], [{ nom: 'Loyer', montant: 780, hausse: 3 }, { nom: 'Énergie', montant: 95, hausse: 15 }, { nom: 'Assurances', montant: 70, hausse: 8 }, { nom: 'Courses', montant: 420, hausse: 6 }, { nom: 'Transport', montant: 130, hausse: 0 }])],
    hypotheses: ['Chaque hausse s’applique une fois, immédiatement, au montant mensuel du poste.'], formulas: ['Nouvelle charge = montant × (1 + hausse)'], limits: [],
    example: 'Cinq hausses modérées peuvent représenter plus de 60 € par mois.',
    compute: function (p) {
      var rows = p.charges.map(function (c) { var n = R(C(c.montant) * (1 + c.hausse / 100)); return { nom: c.nom, avant: C(c.montant), apres: n, ecart: n - C(c.montant) }; }), a = T.sum(rows, function (r) { return r.avant; }), b = T.sum(rows, function (r) { return r.apres; });
      return { summary: 'Les charges augmentent de ' + T.fmt(b - a) + ' par mois.',
        kpis: [km('Hausse mensuelle', b - a, { tone: 'main' }), km('Hausse annuelle', (b - a) * 12), km('Marge avant', C(p.revenu) - a, { tone: h.tone(C(p.revenu) - a) }), km('Marge après', C(p.revenu) - b, { tone: h.tone(C(p.revenu) - b) }), kp('Hausse moyenne', a ? (b - a) / a * 100 : 0)],
        charts: [{ type: 'bar', title: 'Avant et après', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Avant', data: rows.map(function (r) { return r.avant; }) }, { name: 'Après', data: rows.map(function (r) { return r.apres; }) }], unit: 'money' }],
        table: { title: 'Charges', columns: [col('nom', 'Charge'), col('avant', 'Avant', 'money'), col('apres', 'Après', 'money'), col('ecart', 'Écart', 'money')], rows: rows } };
    }
  });

  /* 20.6 Résistance budgétaire */
  T.register({
    id: 'resistance-budgetaire', cat: ['resilience'], name: 'Résistance budgétaire',
    short: 'Combien de temps une trésorerie hypothétique couvre-t-elle vos dépenses essentielles ?',
    goal: 'Mesurer votre autonomie financière en cas de coup dur.',
    inputs: [M('tresorerie', 'Trésorerie disponible', 6000), M('essentiel', 'Dépenses essentielles mensuelles', 1600), M('residuel', 'Revenus qui continueraient (le cas échéant)', 400), M('reduction', 'Dépenses que vous pourriez supprimer', 150)],
    hypotheses: ['Dépenses, réductions et revenus résiduels supposés constants pendant toute la période.'], formulas: ['Besoin mensuel net = essentiel − réductions − revenus résiduels', 'Durée de couverture = trésorerie ÷ besoin mensuel net'], limits: ['Indicateur descriptif, sans jugement : il dépend uniquement de vos hypothèses.'],
    example: '6 000 € ÷ 1 050 € de besoin net = 5,7 mois.',
    compute: function (p) {
      var need = C(p.essentiel) - C(p.reduction) - C(p.residuel), months = need > 0 ? C(p.tresorerie) / need : Infinity, lab = [], s = [], bal = C(p.tresorerie);
      for (var m = 0; m <= Math.min(36, isFinite(months) ? Math.ceil(months) + 1 : 12); m++) { lab.push('M' + m); s.push(bal - Math.max(0, need) * m); }
      return { summary: isFinite(months) ? 'Couverture estimée : ' + T.fmtNum(Math.round(months * 10) / 10) + ' mois.' : 'Les revenus résiduels couvrent le besoin : pas d’épuisement.',
        kpis: [kt('Durée de couverture', isFinite(months) ? T.fmtNum(Math.round(months * 10) / 10) + ' mois' : 'Illimitée', { tone: 'main' }), km('Besoin mensuel net', need), km('Couverture brute (sans aide ni réduction)', C(p.essentiel) ? C(p.tresorerie) : 0, { hint: T.fmtNum(C(p.essentiel) ? Math.round(C(p.tresorerie) / C(p.essentiel) * 10) / 10 : 0) + ' mois' })],
        charts: [{ type: 'line', title: 'Trésorerie restante', labels: lab, series: [{ name: 'Trésorerie', data: s }], unit: 'money' }] };
    }
  });

  /* 20.7 – 20.9 Stress test */
  T.register({
    id: 'stress-test', cat: ['resilience', 'imprevus', 'scenarios'], popular: true, name: 'Stress test budgétaire',
    short: 'Situation normale, dégradée et améliorée : solde minimal, déficit, couverture, récupération.',
    goal: 'Tester la solidité d’un budget face à plusieurs chocs combinés.',
    inputs: [M('revenu', 'Revenu mensuel', 2500), M('depenses', 'Dépenses mensuelles', 2100), M('epargne', 'Épargne de départ', 3000), P('hausseDep', 'Choc : hausse des dépenses', 10, { max: 100 }), P('baisseRev', 'Choc : baisse des revenus', 20, { max: 100 }), M('imprevu', 'Choc : dépense imprévue', 800), I('debut', 'Début du choc (mois)', 2, '', 1, 24), I('duree', 'Durée du choc', 4, 'mois', 1, 24), P('amelioration', 'Scénario amélioré : marge supplémentaire', 5, { max: 50 }), I('horizon', 'Horizon', 18, 'mois', 6, 60)],
    hypotheses: ['Les chocs s’appliquent ensemble pendant la durée indiquée ; l’imprévu tombe au premier mois du choc.', 'Scénario amélioré : revenus + x % et dépenses − x % sur toute la période.'],
    formulas: ['Solde(m) = solde(m−1) + revenu(m) − dépenses(m) − imprévu(m)', 'Montant à reconstituer = épargne de départ − solde minimal', 'Récupération = premier mois après le choc où le solde retrouve son niveau de départ'], limits: ['Indicateurs descriptifs, non culpabilisants : ils décrivent seulement les hypothèses saisies.'],
    example: 'Un choc de 4 mois peut demander plus d’un an pour être compensé.',
    compute: function (p) {
      function sim(kind) { var bal = C(p.epargne), s = [], min = bal, def = 0, rec = null; for (var m = 1; m <= p.horizon; m++) { var on = kind === 'degrade' && m >= p.debut && m < p.debut + p.duree, rv = C(p.revenu), dp = C(p.depenses); if (on) { rv = R(rv * (1 - p.baisseRev / 100)); dp = R(dp * (1 + p.hausseDep / 100)); } if (kind === 'ameliore') { rv = R(rv * (1 + p.amelioration / 100)); dp = R(dp * (1 - p.amelioration / 100)); } var imp = kind === 'degrade' && m === p.debut ? C(p.imprevu) : 0, r = rv - dp - imp; bal += r; if (r < 0) def += -r; s.push(bal); min = Math.min(min, bal); if (kind === 'degrade' && rec === null && m >= p.debut + p.duree && bal >= C(p.epargne)) rec = m; } return { s: s, min: min, def: def, rec: rec, fin: bal }; }
      var n = sim('normal'), d = sim('degrade'), a = sim('ameliore'), lab = n.s.map(function (x, i) { return 'M' + (i + 1); }), need = C(p.depenses);
      return { summary: 'En situation dégradée, le solde minimal est de ' + T.fmt(d.min) + (d.rec ? ' et le niveau de départ est retrouvé au mois ' + d.rec + '.' : '.'),
        kpis: [km('Solde minimal (dégradé)', d.min, { tone: d.min < 0 ? 'neg' : 'main' }), km('Déficit cumulé pendant le choc', d.def), kt('Durée de couverture au départ', T.fmtNum(need ? Math.round(C(p.epargne) / need * 10) / 10 : 0) + ' mois de dépenses'), kt('Capacité de récupération', d.rec ? 'Mois ' + d.rec : 'Non atteinte sur l’horizon'), km('Montant à reconstituer', Math.max(0, C(p.epargne) - d.min))],
        charts: [{ type: 'line', title: 'Solde selon la situation', labels: lab, series: [{ name: 'Normale', data: n.s }, { name: 'Dégradée', data: d.s }, { name: 'Améliorée', data: a.s, dashed: true }], unit: 'money' }],
        table: { title: 'Synthèse des trois situations', columns: [col('sit', 'Situation'), col('min', 'Solde minimal', 'money'), col('def', 'Déficit cumulé', 'money'), col('fin', 'Solde final', 'money')], rows: [{ sit: 'Normale', min: n.min, def: n.def, fin: n.fin }, { sit: 'Dégradée', min: d.min, def: d.def, fin: d.fin }, { sit: 'Améliorée', min: a.min, def: a.def, fin: a.fin }] } };
    }
  });

  /* 21.5 Scénarios combinés */
  T.register({
    id: 'scenarios-combines', cat: ['scenarios', 'avance', 'imprevus'], popular: true, name: 'Scénarios combinés',
    short: 'Changement de logement, hausse de dépenses, baisse de revenu et nouvel objectif d’épargne en même temps.',
    goal: 'Combiner plusieurs événements fictifs et comparer avec la situation de référence.',
    inputs: [M('revenu', 'Revenu mensuel', 2600), M('depenses', 'Dépenses mensuelles', 2050), MS('solde', 'Épargne de départ', 2000), I('horizon', 'Horizon', 24, 'mois', 6, 120),
      B('evLogement', 'Événement : changement de logement', true), I('moisLogement', 'Mois du déménagement', 4, '', 1, 120), MS('deltaLoyer', 'Écart de loyer mensuel', 140), M('coutDem', 'Coût du déménagement', 900),
      B('evDepenses', 'Événement : hausse de dépenses', true), I('moisDepenses', 'À partir du mois', 6, '', 1, 120), P('hausse', 'Hausse', 4, { max: 100 }),
      B('evRevenu', 'Événement : baisse de revenu', false), I('moisRevenu', 'À partir du mois', 10, '', 1, 120), I('dureeRevenu', 'Pendant', 3, 'mois', 1, 120), P('baisse', 'Baisse', 30),
      B('evObjectif', 'Événement : nouvel objectif d’épargne', true), I('moisObjectif', 'À partir du mois', 8, '', 1, 120), M('versementObjectif', 'Versement mensuel dédié', 150)],
    hypotheses: ['Chaque événement coché s’ajoute aux autres ; l’épargne dédiée à l’objectif est comptée à part.'], formulas: ['Épargne disponible(m) = précédente + revenu(m) − dépenses(m) − coûts ponctuels − versement objectif', 'Épargne objectif(m) = précédente + versement'], limits: [],
    example: 'Un déménagement suivi d’une hausse de dépenses réduit durablement la marge.',
    compute: function (p) {
      var ref = C(p.solde), bal = C(p.solde), obj = 0, lab = [], sR = [], sS = [], sO = [], rows = [], minB = bal;
      for (var m = 1; m <= p.horizon; m++) {
        var rv = C(p.revenu), dp = C(p.depenses), ponct = 0, ev = [];
        ref += rv - dp;
        if (p.evLogement && m >= p.moisLogement) { dp += C(p.deltaLoyer); if (m === p.moisLogement) { ponct += C(p.coutDem); ev.push('Déménagement'); } }
        if (p.evDepenses && m >= p.moisDepenses) { dp += R(C(p.depenses) * p.hausse / 100); if (m === p.moisDepenses) ev.push('Hausse des dépenses'); }
        if (p.evRevenu && m >= p.moisRevenu && m < p.moisRevenu + p.dureeRevenu) { rv = R(rv * (1 - p.baisse / 100)); if (m === p.moisRevenu) ev.push('Baisse de revenu'); }
        var vo = p.evObjectif && m >= p.moisObjectif ? C(p.versementObjectif) : 0; if (p.evObjectif && m === p.moisObjectif) ev.push('Nouvel objectif');
        bal += rv - dp - ponct - vo; obj += vo; minB = Math.min(minB, bal);
        lab.push('M' + m); sR.push(ref); sS.push(bal); sO.push(obj); rows.push({ mois: 'M' + m, ev: ev.join(', ') || '—', revenu: rv, depenses: dp + ponct, objectif: obj, epargne: bal, reference: ref });
      }
      return { summary: 'Fin d’horizon : ' + T.fmt(bal) + ' disponibles + ' + T.fmt(obj) + ' sur l’objectif, contre ' + T.fmt(ref) + ' en référence.',
        kpis: [km('Épargne disponible finale', bal, { tone: 'main' }), km('Épargne objectif', obj), km('Référence sans événement', ref), km('Écart total (dispo + objectif − référence)', bal + obj - ref, { tone: h.tone(bal + obj - ref) }), km('Point bas', minB, { tone: h.tone(minB) })],
        charts: [{ type: 'line', title: 'Référence et scénario combiné', labels: lab, series: [{ name: 'Référence', data: sR, dashed: true }, { name: 'Scénario : disponible', data: sS }, { name: 'Scénario : objectif', data: sO }], unit: 'money' }],
        table: { title: 'Mois par mois', columns: [col('mois', 'Mois'), col('ev', 'Événements'), col('revenu', 'Revenu', 'money'), col('depenses', 'Dépenses', 'money'), col('objectif', 'Objectif', 'money'), col('epargne', 'Disponible', 'money'), col('reference', 'Référence', 'money')], rows: rows } };
    }
  });

  /* 22.10 Épargne et incertitude (Monte-Carlo) */
  T.register({
    id: 'epargne-incertitude', cat: ['avance', 'epargne', 'patrimoine'], name: 'Épargne et incertitude (simulation statistique)',
    short: 'Des milliers de trajectoires avec un rendement variable : fourchette de résultats possibles.',
    goal: 'Comprendre qu’un rendement moyen ne garantit pas un résultat, et visualiser une dispersion.',
    inputs: [M('depart', 'Capital de départ', 2000), M('mensuel', 'Versement mensuel', 200), PS('moyenne', 'Rendement annuel moyen supposé', 4, { min: -20, max: 20 }), P('volatilite', 'Volatilité annuelle supposée', 10, { max: 60 }), I('annees', 'Durée', 15, 'ans', 1, 50), I('tirages', 'Nombre de trajectoires', 1000, '', 100, 5000), I('graine', 'Graine aléatoire (reproductibilité)', 42, '', 1, 999999)],
    hypotheses: ['Rendements annuels indépendants suivant une loi normale (moyenne, volatilité saisies) — modèle volontairement simple.', 'La même graine redonne exactement les mêmes résultats.'],
    formulas: ['Chaque année : solde × (1 + rendement tiré) + 12 versements', 'P10 / P50 / P90 = 10e, 50e et 90e centiles des soldes simulés'], limits: ['Un modèle statistique ne prédit pas l’avenir : il illustre une incertitude sous des hypothèses choisies.', 'Les marchés réels ne suivent pas une loi normale.'],
    example: 'Avec 10 % de volatilité, l’écart entre P10 et P90 peut dépasser le total versé.',
    compute: function (p) {
      var rand = T.rng(p.graine), n = p.tirages, Y = p.annees, paths = []; for (var y = 0; y <= Y; y++) paths.push([]);
      var fin = [];
      for (var i = 0; i < n; i++) { var bal = C(p.depart); paths[0].push(bal); for (var y2 = 1; y2 <= Y; y2++) { var r = p.moyenne / 100 + p.volatilite / 100 * T.normal(rand); bal = Math.max(0, R(bal * (1 + r))) + C(p.mensuel) * 12; paths[y2].push(bal); } fin.push(bal); }
      paths.forEach(function (a) { a.sort(function (x, y) { return x - y; }); }); fin.sort(function (x, y) { return x - y; });
      var lab = paths.map(function (a, y) { return 'An ' + y; }), pc = function (q) { return paths.map(function (a) { return T.percentile(a, q); }); }, verse = C(p.depart) + C(p.mensuel) * 12 * Y;
      var below = fin.filter(function (x) { return x < verse; }).length / n * 100;
      return { summary: 'Après ' + Y + ' ans : 8 trajectoires sur 10 entre ' + T.fmt0(T.percentile(fin, 0.1)) + ' et ' + T.fmt0(T.percentile(fin, 0.9)) + ' (hypothèses saisies).',
        kpis: [km('Médiane (P50)', T.percentile(fin, 0.5), { tone: 'main' }), km('Bas (P10)', T.percentile(fin, 0.1)), km('Haut (P90)', T.percentile(fin, 0.9)), km('Total versé', verse), kp('Trajectoires sous le total versé', below)],
        charts: [{ type: 'line', title: 'Fourchette des trajectoires', labels: lab, series: [{ name: 'P10', data: pc(0.1), dashed: true }, { name: 'Médiane', data: pc(0.5) }, { name: 'P90', data: pc(0.9), dashed: true }, { name: 'Total versé', data: lab.map(function (l, y) { return C(p.depart) + C(p.mensuel) * 12 * y; }) }], unit: 'money' }],
        table: { title: 'Centiles par année', columns: [col('an', 'Année'), col('p10', 'P10', 'money'), col('p50', 'P50', 'money'), col('p90', 'P90', 'money')], rows: lab.map(function (l, y) { return { an: l, p10: T.percentile(paths[y], 0.1), p50: T.percentile(paths[y], 0.5), p90: T.percentile(paths[y], 0.9) }; }) },
        warnings: ['Simulation statistique : ce n’est pas une prédiction.'] };
    }
  });
})(typeof window !== 'undefined' ? window : globalThis);

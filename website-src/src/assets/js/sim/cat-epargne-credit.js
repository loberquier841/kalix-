/* Catalogue 2/4 — Épargne, objectifs, crédit, dettes, logement. */
(function (G) {
  'use strict';
  var T = G.KALIX, h = T.h, C = T.C, R = T.roundHalfAway;
  var M = h.M, MS = h.MS, P = h.P, PS = h.PS, I = h.I, S = h.S, D = h.D, B = h.B, Rw = h.R, km = h.km, kp = h.kp, kt = h.kt, kmo = h.kmo, kn = h.kn, col = h.col;
  var RATE_NOTE = 'Le taux est une hypothèse que vous choisissez ; ce n’est ni une promesse ni une prévision de rendement.';
  var LOAN_NOTE = 'Résultat pédagogique : il ne remplace pas une offre de prêt, qui comporte ses propres conditions, frais et garanties.';

  function yearsTable(rows, keyLabel) {
    return rows.filter(function (r) { return r.m % 12 === 0; }).map(function (r) { return { periode: (keyLabel || 'Année ') + r.m / 12, versements: r.contributions, interets: r.interest, solde: r.balance, reel: r.real }; });
  }

  /* 10.1 Objectif d'épargne */
  T.register({
    id: 'objectif-epargne', cat: ['epargne', 'objectifs'], popular: true, name: 'Objectif d’épargne',
    short: 'Montant visé, versements réguliers et date cible : durée, date d’atteinte et effort nécessaire.',
    goal: 'Savoir quand un objectif sera atteint et combien verser pour tenir une date.',
    inputs: [M('objectif', 'Objectif', 6000), M('depart', 'Déjà épargné', 900), M('versement', 'Versement', 250), S('freq', 'Fréquence des versements', [['mensuel', 'Mensuelle'], ['hebdo', 'Hebdomadaire'], ['trimestriel', 'Trimestrielle']], 'mensuel'), P('taux', 'Rendement annuel hypothétique', 0, { max: 20, help: RATE_NOTE }), D('debut', 'Date de départ', '2027-01-01'), D('cible', 'Date cible (facultative)', '2028-06-01')],
    hypotheses: ['Les versements hebdomadaires et trimestriels sont convertis en équivalent mensuel (× 52 ÷ 12, × 4 ÷ 12).', 'Les intérêts éventuels sont calculés chaque mois au taux mensuel équivalent.', RATE_NOTE],
    formulas: ['Mois nécessaires : plus petit n tel que solde(n) ≥ objectif, avec solde(n) = solde(n−1) × (1 + r) + versement', 'Versement pour la date cible : (objectif − départ × (1+r)^n) × r ÷ ((1+r)^n − 1) ; si r = 0 : (objectif − départ) ÷ n'],
    limits: ['Au-delà de 100 ans, l’objectif est considéré comme non atteint.'],
    example: '5 100 € restants à 250 € par mois : 21 mois.',
    compute: function (p) {
      var target = C(p.objectif), start = C(p.depart), mo = T.perMonth(C(p.versement), p.freq), n = T.monthsToTarget(start, mo, p.taux, target), d0 = T.parseISO(p.debut), dc = T.parseISO(p.cible);
      var nC = dc ? (dc.getUTCFullYear() - d0.getUTCFullYear()) * 12 + dc.getUTCMonth() - d0.getUTCMonth() : 0, need = nC > 0 ? T.monthlyNeeded(start, target, p.taux, nC) : NaN;
      var g = T.grow({ startC: start, monthlyC: mo, annualPct: p.taux, months: Math.min(n == null ? 120 : n, 600) });
      var lab = g.rows.map(function (r) { return T.monthLabel(T.addMonths(d0, r.m)); }), w = [];
      if (n == null) w.push('Avec ces versements, l’objectif n’est pas atteint en moins de 100 ans.');
      if (nC <= 0 && p.cible) w.push('La date cible est antérieure ou égale à la date de départ.');
      return {
        summary: n == null ? 'Objectif non atteint avec ces paramètres.' : 'Objectif atteint en ' + T.fmtMonths(n) + ', vers ' + T.fmtDate(T.addMonths(d0, n)) + '.',
        kpis: [kmo('Durée estimée', n, { tone: 'main' }), kt('Date d’atteinte estimée', n == null ? '—' : T.fmtDate(T.addMonths(d0, n))), km('Reste à épargner', Math.max(0, target - start)), kp('Progression actuelle', target ? Math.min(100, start / target * 100) : 0), km('Versement mensuel pour la date cible', need, { hint: nC > 0 ? nC + ' mois disponibles' : 'Date cible non valide' }), km('Versement mensuel équivalent', mo)],
        charts: [{ type: 'line', title: 'Progression vers l’objectif', labels: lab, series: [{ name: 'Épargne', data: g.rows.map(function (r) { return r.balance; }) }, { name: 'Objectif', data: g.rows.map(function () { return target; }), dashed: true }], unit: 'money' }],
        table: { title: 'Par année', columns: [col('periode', 'Période'), col('versements', 'Versements cumulés', 'money'), col('interets', 'Intérêts cumulés', 'money'), col('solde', 'Solde', 'money')], rows: yearsTable(g.rows) },
        steps: ['Versement mensuel équivalent : ' + T.fmt(mo), 'Reste : ' + T.fmt(target) + ' − ' + T.fmt(start) + ' = ' + T.fmt(Math.max(0, target - start))], warnings: w
      };
    }
  });

  /* 10.2 Comparaison de versements */
  T.register({
    id: 'epargne-comparaison', cat: ['epargne'], name: 'Comparer des versements mensuels',
    short: 'Trois montants de versement, la même durée : l’écart final.',
    goal: 'Voir ce que change quelques dizaines d’euros de plus par mois.',
    inputs: [M('depart', 'Épargne de départ', 500), M('a', 'Versement A', 50), M('b', 'Versement B', 100), M('c', 'Versement C', 200), P('taux', 'Rendement annuel hypothétique', 2, { max: 20, help: RATE_NOTE }), I('annees', 'Durée', 10, 'ans', 1, 50)],
    hypotheses: [RATE_NOTE, 'Versement en fin de mois, intérêts mensuels au taux équivalent.'], formulas: ['solde(n) = solde(n−1) × (1 + r) + versement, r = (1 + taux)^(1/12) − 1'], limits: [],
    example: 'Sur 10 ans à 2 %, passer de 100 € à 200 € par mois ajoute environ 13 300 €.',
    compute: function (p) {
      var n = p.annees * 12, gs = ['a', 'b', 'c'].map(function (k) { return T.grow({ startC: C(p.depart), monthlyC: C(p[k]), annualPct: p.taux, months: n }); }), lab = [];
      for (var y = 1; y <= p.annees; y++) lab.push('An ' + y);
      var pick = function (g) { return g.rows.filter(function (r) { return r.m % 12 === 0; }).map(function (r) { return r.balance; }); };
      return { summary: 'Après ' + p.annees + ' ans : ' + gs.map(function (g) { return T.fmt(g.final); }).join(' / ') + '.',
        kpis: [km('Final A', gs[0].final), km('Final B', gs[1].final), km('Final C', gs[2].final, { tone: 'main' }), km('Écart C − A', gs[2].final - gs[0].final), km('Intérêts estimés (C)', gs[2].interest)],
        charts: [{ type: 'line', title: 'Solde en fin d’année', labels: lab, series: [{ name: 'A (' + T.fmt(C(p.a)) + ')', data: pick(gs[0]) }, { name: 'B (' + T.fmt(C(p.b)) + ')', data: pick(gs[1]) }, { name: 'C (' + T.fmt(C(p.c)) + ')', data: pick(gs[2]) }], unit: 'money' }],
        table: { title: 'Synthèse', columns: [col('v', 'Versement'), col('verse', 'Total versé', 'money'), col('int', 'Intérêts estimés', 'money'), col('fin', 'Solde final', 'money')], rows: gs.map(function (g, i) { return { v: ['A', 'B', 'C'][i] + ' — ' + T.fmt(C(p[['a', 'b', 'c'][i]])), verse: g.contributions, int: g.interest, fin: g.final }; }) } };
    }
  });

  /* 10.3 Versement unique */
  T.register({
    id: 'versement-unique', cat: ['epargne'], name: 'Épargne ponctuelle (versement unique)',
    short: 'Un seul versement placé à un taux hypothétique pendant une durée choisie.',
    goal: 'Comprendre l’effet des intérêts composés sur une somme unique.',
    inputs: [M('montant', 'Versement unique', 5000), P('taux', 'Rendement annuel hypothétique', 3, { max: 20, help: RATE_NOTE }), I('annees', 'Durée', 8, 'ans', 1, 60), P('inflation', 'Inflation hypothétique (facultatif)', 0, { max: 20 })],
    hypotheses: [RATE_NOTE, 'Capitalisation mensuelle au taux équivalent (équivaut à une capitalisation annuelle au taux saisi).'],
    formulas: ['Valeur finale = montant × (1 + taux)^années', 'Valeur en euros d’aujourd’hui = valeur finale ÷ (1 + inflation)^années'], limits: ['Fiscalité et frais éventuels non inclus.'],
    example: '5 000 € à 3 % pendant 8 ans ≈ 6 333,85 €.',
    compute: function (p) {
      var g = T.grow({ startC: C(p.montant), monthlyC: 0, annualPct: p.taux, months: p.annees * 12, inflationPct: p.inflation }), yt = yearsTable(g.rows);
      return { summary: 'Valeur estimée après ' + p.annees + ' ans : ' + T.fmt(g.final) + '.',
        kpis: [km('Valeur finale estimée', g.final, { tone: 'main' }), km('Intérêts estimés', g.interest), kp('Gain total', C(p.montant) ? g.interest / C(p.montant) * 100 : 0), km('En euros d’aujourd’hui', g.rows[g.rows.length - 1].real, { hint: 'Corrigé de l’inflation saisie' })],
        charts: [{ type: 'stacked', title: 'Versement et intérêts', labels: yt.map(function (r) { return r.periode; }), series: [{ name: 'Versement', data: yt.map(function (r) { return r.versements; }) }, { name: 'Intérêts', data: yt.map(function (r) { return r.interets; }) }], unit: 'money' }],
        table: { title: 'Par année', columns: [col('periode', 'Année'), col('interets', 'Intérêts cumulés', 'money'), col('solde', 'Valeur', 'money'), col('reel', 'En euros d’aujourd’hui', 'money')], rows: yt } };
    }
  });

  /* 10.4 Versements variables */
  T.register({
    id: 'versements-variables', cat: ['epargne'], name: 'Épargne avec versements variables',
    short: 'Des versements différents selon les périodes (études, premier emploi, enfant…).',
    goal: 'Projeter une épargne dont l’effort change dans le temps.',
    inputs: [M('depart', 'Épargne de départ', 0), P('taux', 'Rendement annuel hypothétique', 1.5, { max: 20, help: RATE_NOTE }),
      Rw('periodes', 'Périodes de versement', [h.cn('de', 'Du mois', 1, 1, 600), h.cn('a', 'Au mois', 12, 1, 600), h.cm('montant', 'Versement mensuel')], [{ de: 1, a: 12, montant: 50 }, { de: 13, a: 36, montant: 150 }, { de: 37, a: 60, montant: 300 }])],
    hypotheses: [RATE_NOTE, 'Si des périodes se chevauchent, les versements s’additionnent.'], formulas: ['Versement du mois m = Σ versements des périodes contenant m'], limits: [],
    example: '50 € la 1re année, 150 € les deux suivantes, 300 € ensuite.',
    compute: function (p) {
      var n = Math.max.apply(null, p.periodes.map(function (x) { return Math.round(x.a); }).concat([12]));
      var f = function (m) { return T.sum(p.periodes.filter(function (x) { return m >= x.de && m <= x.a; }), function (x) { return C(x.montant); }); };
      var g = T.grow({ startC: C(p.depart), monthlyC: f, annualPct: p.taux, months: n });
      return { summary: 'Solde estimé au mois ' + n + ' : ' + T.fmt(g.final) + '.',
        kpis: [km('Solde final estimé', g.final, { tone: 'main' }), km('Total versé', g.contributions), km('Intérêts estimés', g.interest), kn('Durée (mois)', n)],
        charts: [{ type: 'line', title: 'Solde', labels: g.rows.map(function (r) { return 'M' + r.m; }), series: [{ name: 'Solde', data: g.rows.map(function (r) { return r.balance; }) }, { name: 'Versements cumulés', data: g.rows.map(function (r) { return r.contributions; }), dashed: true }], unit: 'money' }],
        table: { title: 'Par année', columns: [col('periode', 'Période'), col('versements', 'Versé', 'money'), col('interets', 'Intérêts', 'money'), col('solde', 'Solde', 'money')], rows: yearsTable(g.rows) } };
    }
  });

  /* 10.5 Intérêts composés */
  T.register({
    id: 'interets-composes', cat: ['epargne', 'patrimoine'], popular: true, name: 'Épargne avec rendement paramétrable',
    short: 'Versements réguliers, taux hypothétique, inflation : versements et intérêts affichés séparément.',
    goal: 'Distinguer ce que vous versez de ce que les intérêts hypothétiques ajoutent.',
    inputs: [M('depart', 'Capital de départ', 1000), M('mensuel', 'Versement mensuel', 150), P('taux', 'Rendement annuel hypothétique', 3, { max: 20, help: RATE_NOTE }), I('annees', 'Durée', 15, 'ans', 1, 60), P('inflation', 'Inflation hypothétique', 2, { max: 20 })],
    hypotheses: [RATE_NOTE, 'Rendement constant, sans frais ni fiscalité.'], formulas: ['solde(m) = solde(m−1) × (1 + r) + versement, r = (1 + taux)^(1/12) − 1', 'Valeur réelle = solde ÷ (1 + inflation)^(m/12)'],
    limits: ['Un rendement réel varie d’une année à l’autre ; voir la simulation « Épargne et incertitude » pour une approche statistique.'],
    example: '150 € par mois à 3 % pendant 15 ans : 28 000 € versés.',
    compute: function (p) {
      var g = T.grow({ startC: C(p.depart), monthlyC: C(p.mensuel), annualPct: p.taux, months: p.annees * 12, inflationPct: p.inflation }), yt = yearsTable(g.rows);
      return { summary: 'Solde estimé : ' + T.fmt(g.final) + ', dont ' + T.fmt(g.interest) + ' d’intérêts hypothétiques.',
        kpis: [km('Solde final estimé', g.final, { tone: 'main' }), km('Total versé', g.contributions), km('Intérêts estimés', g.interest), kp('Part des intérêts', g.final ? g.interest / g.final * 100 : 0), km('En euros d’aujourd’hui', g.rows[g.rows.length - 1].real)],
        charts: [{ type: 'stacked', title: 'Versements et intérêts cumulés', labels: yt.map(function (r) { return r.periode.replace('Année ', 'An '); }), series: [{ name: 'Versements', data: yt.map(function (r) { return r.versements; }) }, { name: 'Intérêts', data: yt.map(function (r) { return r.interets; }) }], unit: 'money' }],
        table: { title: 'Par année', columns: [col('periode', 'Année'), col('versements', 'Versements', 'money'), col('interets', 'Intérêts', 'money'), col('solde', 'Solde', 'money'), col('reel', 'Euros d’aujourd’hui', 'money')], rows: yt } };
    }
  });

  /* 10.6 – 10.8 Plusieurs objectifs : comparaison, répartition, priorités */
  T.register({
    id: 'repartition-objectifs', cat: ['objectifs', 'epargne'], popular: true, name: 'Plusieurs objectifs : répartition et priorités',
    short: 'Répartissez une capacité d’épargne entre plusieurs objectifs selon la règle que vous choisissez.',
    goal: 'Comparer plusieurs façons de financer plusieurs objectifs — c’est vous qui décidez.',
    inputs: [M('budget', 'Épargne disponible par mois', 400), S('regle', 'Règle de répartition', [['priorite', 'Par priorité (l’un après l’autre)'], ['egal', 'Parts égales'], ['proportionnel', 'Proportionnelle au reste à financer'], ['pondere', 'Pondérée par la priorité']], 'priorite'),
      Rw('objectifs', 'Objectifs', [h.ct('nom', 'Objectif'), h.cm('cible', 'Montant visé'), h.cm('deja', 'Déjà épargné'), h.cn('priorite', 'Priorité (1 = haute)', 1, 1, 9)],
        [{ nom: 'Réserve de sécurité', cible: 4000, deja: 1500, priorite: 1 }, { nom: 'Ordinateur', cible: 1200, deja: 200, priorite: 2 }, { nom: 'Voyage', cible: 2000, deja: 0, priorite: 3 }])],
    hypotheses: ['Quand un objectif est atteint, sa part est redistribuée selon la même règle.', 'Pondérée : poids = 10 − priorité.', 'Aucun rendement.'],
    formulas: ['Chaque mois, le budget est réparti entre les objectifs non atteints selon la règle, au centime près (plus fort reste).'],
    limits: ['Le simulateur ne choisit pas vos priorités : il montre les conséquences de la règle retenue.'],
    example: 'Par priorité, la réserve est complétée en 7 mois avant de financer l’ordinateur.',
    compute: function (p) {
      var os = p.objectifs.map(function (o) { return { nom: o.nom, cible: C(o.cible), bal: C(o.deja), pr: o.priorite, done: C(o.deja) >= C(o.cible) ? 0 : null }; }), b = C(p.budget), m = 0, series = os.map(function () { return []; }), lab = [];
      while (os.some(function (o) { return o.done === null; }) && m < 600 && b > 0) {
        m++; var open = os.filter(function (o) { return o.done === null; }), left = b;
        while (left > 0 && open.length) {
          var w = p.regle === 'egal' ? open.map(function () { return 1; }) : p.regle === 'proportionnel' ? open.map(function (o) { return o.cible - o.bal; }) : p.regle === 'pondere' ? open.map(function (o) { return 10 - o.pr; }) : open.map(function (o) { var best = Math.min.apply(null, open.map(function (x) { return x.pr; })); return o.pr === best ? 1 : 0; });
          if (p.regle === 'priorite') { var tie = open.filter(function (o, i) { return w[i] > 0; }); w = open.map(function (o) { return o === tie[0] ? 1 : 0; }); }
          var parts = T.allocate(left, w), used = 0;
          open.forEach(function (o, i) { var a = Math.min(parts[i], o.cible - o.bal); o.bal += a; used += a; if (o.bal >= o.cible && o.done === null) o.done = m; });
          left -= used; open = open.filter(function (o) { return o.done === null; }); if (used === 0) break;
        }
        lab.push('M' + m); os.forEach(function (o, i) { series[i].push(o.bal); });
      }
      var warn = b <= 0 ? ['Aucune épargne disponible saisie.'] : [];
      return { summary: os.every(function (o) { return o.done !== null; }) ? 'Tous les objectifs sont atteints en ' + T.fmtMonths(Math.max.apply(null, os.map(function (o) { return o.done; }))) + '.' : 'Certains objectifs ne sont pas atteints dans l’horizon simulé.',
        kpis: os.map(function (o, i) { return kmo(o.nom, o.done, { tone: i === 0 ? 'main' : '' }); }).concat([km('Total restant à financer', T.sum(p.objectifs, function (o) { return Math.max(0, C(o.cible) - C(o.deja)); }))]),
        charts: [{ type: 'line', title: 'Progression de chaque objectif', labels: lab, series: os.map(function (o, i) { return { name: o.nom, data: series[i] }; }), unit: 'money' }],
        table: { title: 'Résultat par objectif', columns: [col('nom', 'Objectif'), col('cible', 'Visé', 'money'), col('deja', 'Déjà', 'money'), col('pr', 'Priorité', 'num'), col('mois', 'Atteint en')], rows: os.map(function (o, i) { return { nom: o.nom, cible: o.cible, deja: C(p.objectifs[i].deja), pr: o.pr, mois: T.fmtMonths(o.done) }; }) }, warnings: warn };
    }
  });

  /* 10.9 / 20.5 Fonds d'urgence */
  T.register({
    id: 'fonds-urgence', cat: ['epargne', 'resilience'], popular: true, name: 'Fonds d’urgence',
    short: 'Réserve cible en mois de dépenses essentielles, couverture actuelle et délai pour la constituer.',
    goal: 'Dimensionner une réserve de sécurité adaptée à vos dépenses.',
    inputs: [M('essentiel', 'Dépenses essentielles mensuelles', 1500), I('mois', 'Nombre de mois de réserve souhaité', 3, 'mois', 1, 24), M('dispo', 'Montant déjà disponible', 1200), M('versement', 'Versement mensuel prévu', 200)],
    hypotheses: ['Le nombre de mois est un choix personnel ; il n’existe pas de valeur universelle.'], formulas: ['Cible = dépenses essentielles × mois', 'Couverture actuelle = disponible ÷ dépenses essentielles', 'Délai = ⌈(cible − disponible) ÷ versement⌉'], limits: ['Sans rendement.'],
    example: '3 mois × 1 500 € = 4 500 € ; avec 1 200 € et 200 € par mois : 17 mois.',
    compute: function (p) {
      var e = C(p.essentiel), t = e * p.mois, d = C(p.dispo), v = C(p.versement), gap = Math.max(0, t - d), n = gap === 0 ? 0 : (v > 0 ? Math.ceil(gap / v) : null);
      var lab = [], s = []; for (var m = 0; m <= Math.min(n == null ? 24 : n, 240); m++) { lab.push('M' + m); s.push(Math.min(t, d + v * m)); }
      return { summary: 'Réserve visée : ' + T.fmt(t) + '. Couverture actuelle : ' + T.fmtNum(e ? d / e : 0) + ' mois.',
        kpis: [km('Réserve visée', t, { tone: 'main' }), kn('Couverture actuelle (mois)', e ? Math.round(d / e * 10) / 10 : 0), km('Reste à constituer', gap), kmo('Délai estimé', n), kp('Progression', t ? Math.min(100, d / t * 100) : 0)],
        charts: [{ type: 'line', title: 'Constitution de la réserve', labels: lab, series: [{ name: 'Réserve', data: s }, { name: 'Cible', data: lab.map(function () { return t; }), dashed: true }], unit: 'money' }],
        warnings: n == null ? ['Aucun versement mensuel : la réserve ne progresse pas.'] : [] };
    }
  });

  /* 10.10 Date d'atteinte — trois scénarios */
  T.register({
    id: 'date-trois-scenarios', cat: ['objectifs', 'scenarios'], name: 'Date d’atteinte : prudent, intermédiaire, ambitieux',
    short: 'Trois jeux d’hypothèses explicites (versement et rendement) pour un même objectif.',
    goal: 'Encadrer une date d’atteinte au lieu d’une seule estimation.',
    inputs: [M('objectif', 'Objectif', 15000), M('depart', 'Déjà épargné', 2000), D('debut', 'Date de départ', '2027-01-01'),
      M('vP', 'Prudent : versement', 150), P('tP', 'Prudent : rendement', 0, { max: 20 }), M('vI', 'Intermédiaire : versement', 250), P('tI', 'Intermédiaire : rendement', 1.5, { max: 20 }), M('vA', 'Ambitieux : versement', 400), P('tA', 'Ambitieux : rendement', 3, { max: 20 })],
    hypotheses: ['Les noms des scénarios ne désignent que les hypothèses que vous saisissez.', RATE_NOTE], formulas: ['Même calcul que « Objectif d’épargne », pour chaque jeu d’hypothèses.'], limits: [],
    example: 'Prudent 150 € à 0 %, intermédiaire 250 € à 1,5 %, ambitieux 400 € à 3 %.',
    compute: function (p) {
      var d0 = T.parseISO(p.debut), sc = [['Prudent', p.vP, p.tP], ['Intermédiaire', p.vI, p.tI], ['Ambitieux', p.vA, p.tA]].map(function (s) { var n = T.monthsToTarget(C(p.depart), C(s[1]), s[2], C(p.objectif)); return { nom: s[0], v: C(s[1]), t: s[2], n: n, date: n == null ? '—' : T.fmtDate(T.addMonths(d0, n)) }; });
      var nmax = Math.min(600, Math.max.apply(null, sc.map(function (s) { return s.n == null ? 120 : s.n; }))), lab = []; for (var m = 1; m <= nmax; m++) lab.push('M' + m);
      return { summary: 'Entre ' + sc[2].date + ' et ' + sc[0].date + ' selon les hypothèses.',
        kpis: sc.map(function (s, i) { return kt(s.nom, s.n == null ? 'Non atteint' : s.date + ' (' + T.fmtMonths(s.n) + ')', { tone: i === 1 ? 'main' : '' }); }),
        charts: [{ type: 'line', title: 'Progression selon les hypothèses', labels: lab, series: sc.map(function (s) { return { name: s.nom, data: T.grow({ startC: C(p.depart), monthlyC: s.v, annualPct: s.t, months: nmax }).rows.map(function (r) { return Math.min(r.balance, C(p.objectif) * 1.2); }) }; }).concat([{ name: 'Objectif', data: lab.map(function () { return C(p.objectif); }), dashed: true }]), unit: 'money' }],
        table: { title: 'Hypothèses et résultats', columns: [col('nom', 'Scénario'), col('v', 'Versement', 'money'), col('t', 'Rendement', 'pct'), col('duree', 'Durée'), col('date', 'Date estimée')], rows: sc.map(function (s) { return { nom: s.nom, v: s.v, t: s.t, duree: T.fmtMonths(s.n), date: s.date }; }) } };
    }
  });

  /* 11.1 / 11.2 Crédit amortissable */
  function loanInputs(o) { return [M('capital', 'Montant emprunté', o.capital), P('taux', 'Taux nominal annuel (hypothèse)', o.taux, { max: 25 }), I('duree', 'Durée', o.duree, 'mois', 1, 480), S('periodicite', 'Périodicité', [['12', 'Mensuelle'], ['4', 'Trimestrielle']], '12'), M('frais', 'Frais de dossier', o.frais || 0), P('assurance', 'Assurance (% du capital par an)', o.assurance || 0, { max: 5 })]; }
  T.register({
    id: 'credit', cat: ['credit'], popular: true, name: 'Crédit à échéances constantes',
    short: 'Mensualité, coût total, intérêts, assurance et tableau d’amortissement complet.',
    goal: 'Comprendre comment se décompose un remboursement de prêt.',
    inputs: loanInputs({ capital: 15000, taux: 4.5, duree: 60, frais: 150, assurance: 0.3 }),
    hypotheses: ['Taux périodique = taux nominal ÷ nombre d’échéances par an (taux proportionnel).', 'Assurance calculée sur le capital initial, constante.', 'Intérêts arrondis au centime à chaque échéance ; la dernière échéance solde le capital restant.', LOAN_NOTE],
    formulas: ['Échéance = C × r ÷ (1 − (1 + r)^−n) ; si r = 0 : C ÷ n', 'Intérêt k = capital restant × r', 'Capital remboursé k = échéance − intérêt k', 'Coût total = Σ intérêts + Σ assurance + frais', 'Taux effectif estimé : taux actuariel annuel égalisant capital net reçu et échéances (assurance incluse)'],
    limits: [LOAN_NOTE, 'Le taux effectif affiché est une estimation pédagogique, pas un TAEG réglementaire.'],
    example: '15 000 € à 4,5 % sur 60 mois : environ 279,65 € par mois hors assurance.',
    compute: function (p) {
      var per = Number(p.periodicite), n = per === 12 ? p.duree : Math.max(1, Math.round(p.duree / 3)), cap = C(p.capital), ins = R(cap * p.assurance / 100 / per);
      var a = T.amortize({ principalC: cap, annualPct: p.taux, n: n, perYear: per, insuranceC: ins, feesC: C(p.frais) });
      if (a.error) return { error: a.error };
      var flows = []; a.rows.forEach(function (r) { if (per === 12) flows.push(r.payment + r.insurance); else { flows.push(0, 0, r.payment + r.insurance); } });
      var teg = T.effectiveAnnualRate(cap - C(p.frais), flows), unit = per === 12 ? 'Mensualité' : 'Échéance trimestrielle';
      return { summary: unit + ' : ' + T.fmt(a.firstPayment + ins) + ' assurance comprise, pendant ' + n + ' échéances.',
        kpis: [km(unit + ' (hors assurance)', a.firstPayment, { tone: 'main' }), km(unit + ' avec assurance', a.firstPayment + ins), km('Intérêts totaux', a.totalInterest), km('Assurance totale', a.totalInsurance), km('Coût total du crédit', a.totalCost), kp('Taux effectif estimé', teg, { hint: 'Estimation pédagogique', digits: 2 })],
        charts: [{ type: 'stacked', title: 'Composition de chaque échéance', labels: a.rows.map(function (r) { return String(r.k); }), series: [{ name: 'Capital', data: a.rows.map(function (r) { return r.principal; }) }, { name: 'Intérêts', data: a.rows.map(function (r) { return r.interest; }) }, { name: 'Assurance', data: a.rows.map(function (r) { return r.insurance; }) }], unit: 'money' },
          { type: 'line', title: 'Capital restant dû', labels: a.rows.map(function (r) { return String(r.k); }), series: [{ name: 'Capital restant', data: a.rows.map(function (r) { return r.balance; }) }], unit: 'money' }],
        table: { title: 'Tableau d’amortissement', columns: [col('k', 'N°', 'num'), col('payment', 'Échéance', 'money'), col('principal', 'Capital', 'money'), col('interest', 'Intérêts', 'money'), col('insurance', 'Assurance', 'money'), col('balance', 'Restant dû', 'money')], rows: a.rows },
        steps: ['r = ' + T.fmtPct(p.taux, 3) + ' ÷ ' + per + ' = ' + (p.taux / per).toFixed(4) + ' % par échéance', 'Échéance = ' + T.fmt(cap) + ' × r ÷ (1 − (1 + r)^−' + n + ') = ' + T.fmt(a.firstPayment), 'Assurance : ' + T.fmt(cap) + ' × ' + T.fmtPct(p.assurance, 2) + ' ÷ ' + per + ' = ' + T.fmt(ins), 'Coût total : ' + T.fmt(a.totalInterest) + ' + ' + T.fmt(a.totalInsurance) + ' + ' + T.fmt(C(p.frais)) + ' = ' + T.fmt(a.totalCost)],
        warnings: [] };
    }
  });

  /* 11.3 Comparateur de crédits */
  T.register({
    id: 'comparateur-credits', cat: ['credit', 'scenarios'], name: 'Comparateur de crédits',
    short: 'Plusieurs hypothèses de taux, de durée, de frais et d’assurance pour un même montant.',
    goal: 'Voir l’arbitrage entre mensualité plus basse et coût total plus élevé.',
    inputs: [M('capital', 'Montant emprunté', 20000), Rw('offres', 'Hypothèses (fictives)', [h.ct('nom', 'Nom'), h.cp('taux', 'Taux %', 0, { min: 0, max: 25 }), h.cn('duree', 'Durée (mois)', 60, 1, 480), h.cm('frais', 'Frais'), h.cp('assurance', 'Assurance %/an', 0, { min: 0, max: 5 })],
      [{ nom: 'Hypothèse 1', taux: 4.2, duree: 48, frais: 0, assurance: 0.3 }, { nom: 'Hypothèse 2', taux: 4.6, duree: 72, frais: 200, assurance: 0.3 }, { nom: 'Hypothèse 3', taux: 3.9, duree: 60, frais: 400, assurance: 0.4 }])],
    hypotheses: ['Échéances mensuelles constantes, assurance sur capital initial.', LOAN_NOTE], formulas: ['Voir « Crédit à échéances constantes ».'], limits: [LOAN_NOTE],
    example: 'Allonger la durée baisse la mensualité mais augmente les intérêts.',
    compute: function (p) {
      var cap = C(p.capital), rows = p.offres.map(function (o) { var ins = R(cap * o.assurance / 100 / 12), a = T.amortize({ principalC: cap, annualPct: o.taux, n: Math.round(o.duree), insuranceC: ins, feesC: C(o.frais) }); return { nom: o.nom, mensualite: (a.firstPayment || 0) + ins, interets: a.totalInterest, assurance: a.totalInsurance, frais: C(o.frais), cout: a.totalCost, duree: Math.round(o.duree) }; });
      var best = rows.slice().sort(function (a, b) { return a.cout - b.cout; })[0], low = rows.slice().sort(function (a, b) { return a.mensualite - b.mensualite; })[0];
      return { summary: 'Coût le plus bas : ' + (best ? best.nom : '—') + ' ; mensualité la plus basse : ' + (low ? low.nom : '—') + '.',
        kpis: [kt('Coût total le plus bas', best ? best.nom + ' (' + T.fmt(best.cout) + ')' : '—', { tone: 'main' }), kt('Mensualité la plus basse', low ? low.nom + ' (' + T.fmt(low.mensualite) + ')' : '—'), km('Écart de coût max', rows.length ? Math.max.apply(null, rows.map(function (r) { return r.cout; })) - Math.min.apply(null, rows.map(function (r) { return r.cout; })) : 0)],
        charts: [{ type: 'bar', title: 'Coût total par hypothèse', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Intérêts', data: rows.map(function (r) { return r.interets; }) }, { name: 'Assurance + frais', data: rows.map(function (r) { return r.assurance + r.frais; }) }], unit: 'money', stacked: true }],
        table: { title: 'Comparaison', columns: [col('nom', 'Hypothèse'), col('duree', 'Durée (mois)', 'num'), col('mensualite', 'Mensualité', 'money'), col('interets', 'Intérêts', 'money'), col('assurance', 'Assurance', 'money'), col('frais', 'Frais', 'money'), col('cout', 'Coût total', 'money')], rows: rows } };
    }
  });

  /* 11.4 Remboursement anticipé */
  T.register({
    id: 'remboursement-anticipe', cat: ['credit'], name: 'Remboursement anticipé',
    short: 'Un versement supplémentaire : réduire la durée ou réduire la mensualité ?',
    goal: 'Mesurer l’effet d’un remboursement anticipé sur la durée, la mensualité et les intérêts.',
    inputs: [M('capital', 'Montant emprunté', 180000), P('taux', 'Taux nominal annuel', 3.6, { max: 25 }), I('duree', 'Durée initiale', 240, 'mois', 1, 480), I('apres', 'Remboursement après l’échéance n°', 60, '', 1, 479), M('montant', 'Montant remboursé par anticipation', 15000), P('indemnite', 'Indemnité (% du montant, hypothèse)', 0, { max: 10 })],
    hypotheses: ['Option « réduire la durée » : la mensualité reste identique.', 'Option « réduire la mensualité » : la durée reste identique, l’échéance est recalculée.', 'Le taux d’indemnité est saisi par vous.', LOAN_NOTE],
    formulas: ['Nouvelle échéance (option mensualité) = capital restant × r ÷ (1 − (1 + r)^−(n − k))'], limits: [LOAN_NOTE],
    example: '15 000 € remboursés après 5 ans d’un prêt de 20 ans.',
    compute: function (p) {
      var base = { principalC: C(p.capital), annualPct: p.taux, n: p.duree }, ex = [{ k: Math.min(p.apres, p.duree - 1), amountC: C(p.montant), penaltyPct: p.indemnite }];
      var a0 = T.amortize(base), a1 = T.amortize(Object.assign({}, base, { extra: ex, keep: 'duree' })), a2 = T.amortize(Object.assign({}, base, { extra: ex, keep: 'echeance' }));
      var newPay = a2.rows[ex[0].k] ? a2.rows[ex[0].k].payment : 0;
      var sumRow = function (nom, a, pay) { return { option: nom, duree: a.periods, mensualite: pay, interets: a.totalInterest, indemnite: a.totalPenalty, economie: a0.totalInterest - a.totalInterest - a.totalPenalty }; };
      var rows = [sumRow('Sans remboursement anticipé', a0, a0.firstPayment), sumRow('Réduire la durée', a1, a1.firstPayment), sumRow('Réduire la mensualité', a2, newPay)];
      var lab = a0.rows.map(function (r) { return String(r.k); });
      var pad = function (a) { return lab.map(function (l, i) { return a.rows[i] ? a.rows[i].balance : 0; }); };
      return { summary: 'Réduire la durée économise ' + T.fmt(rows[1].economie) + ' ; réduire la mensualité économise ' + T.fmt(rows[2].economie) + ' (indemnité déduite).',
        kpis: [km('Économie — durée réduite', rows[1].economie, { tone: 'main' }), kn('Échéances gagnées', a0.periods - a1.periods), km('Économie — mensualité réduite', rows[2].economie), km('Nouvelle mensualité', newPay), km('Indemnité estimée', a1.totalPenalty)],
        charts: [{ type: 'line', title: 'Capital restant dû', labels: lab, series: [{ name: 'Sans anticipation', data: pad(a0) }, { name: 'Durée réduite', data: pad(a1) }, { name: 'Mensualité réduite', data: pad(a2), dashed: true }], unit: 'money' }],
        table: { title: 'Comparaison des options', columns: [col('option', 'Option'), col('duree', 'Échéances', 'num'), col('mensualite', 'Mensualité', 'money'), col('interets', 'Intérêts totaux', 'money'), col('indemnite', 'Indemnité', 'money'), col('economie', 'Économie nette', 'money')], rows: rows } };
    }
  });

  /* 11.5 / 11.6 Remboursement de dettes */
  var STRATS = [['avalanche', 'Taux le plus élevé d’abord'], ['snowball', 'Plus petit solde d’abord'], ['proportionnel', 'Surplus réparti au prorata'], ['prioritaire', 'Une dette prioritaire choisie'], ['minimums', 'Mensualités minimales seulement']];
  T.register({
    id: 'remboursement-dettes', cat: ['dettes'], popular: true, name: 'Remboursement de plusieurs dettes',
    short: 'Comparez les ordres de remboursement : taux élevé d’abord, petit solde d’abord, au prorata, prioritaire, accéléré.',
    goal: 'Voir la durée et les intérêts selon l’ordre de remboursement choisi.',
    inputs: [M('budget', 'Budget mensuel consacré aux dettes', 600), M('extra', 'Versement accéléré supplémentaire', 0, { help: 'S’ajoute au budget pour simuler un remboursement accéléré.' }), S('strategie', 'Stratégie affichée', STRATS, 'avalanche'),
      Rw('dettes', 'Dettes (fictives)', [h.ct('nom', 'Nom'), h.cm('solde', 'Restant dû'), h.cp('taux', 'Taux %/an', 0, { min: 0, max: 30 }), h.cm('min', 'Mensualité minimale')],
        [{ nom: 'Carte renouvelable', solde: 2400, taux: 18, min: 80 }, { nom: 'Prêt travaux', solde: 6500, taux: 5.5, min: 190 }, { nom: 'Prêt personnel', solde: 3800, taux: 7.9, min: 140 }]),
      { type: 'text', key: 'prioritaire', label: 'Nom de la dette prioritaire', default: 'Prêt personnel' }],
    hypotheses: ['Intérêts mensuels = restant dû × taux ÷ 12, arrondis au centime.', 'Chaque mois : mensualités minimales, puis le surplus du budget selon la stratégie.', 'Une mensualité libérée reste dans le budget (effet « report »), sauf stratégie « minimums ».'],
    formulas: ['Surplus = budget + versement accéléré − Σ minimums payés'], limits: ['Les pénalités, frais et conditions contractuelles ne sont pas simulés.'],
    example: 'Taux le plus élevé d’abord minimise en général les intérêts ; plus petit solde d’abord libère plus vite une mensualité.',
    compute: function (p) {
      var ds = p.dettes.map(function (d) { return { name: d.nom, balanceC: C(d.solde), annualPct: d.taux, minC: C(d.min) }; }), b = C(p.budget) + C(p.extra);
      var all = STRATS.map(function (s) { var r = T.debtPlan(ds, b, s[0], p.prioritaire); return { id: s[0], nom: s[1], duree: r.duration, interets: r.totalInterest, plan: r }; });
      var cur = all.filter(function (x) { return x.id === p.strategie; })[0], plan = cur.plan;
      var w = plan.warning ? [plan.warning] : [];
      return { summary: plan.duration ? 'Dettes soldées en ' + T.fmtMonths(plan.duration) + ' avec ' + T.fmt(plan.totalInterest) + ' d’intérêts.' : 'Dettes non soldées dans l’horizon simulé.',
        kpis: [kmo('Durée totale', plan.duration, { tone: 'main' }), km('Intérêts totaux', plan.totalInterest), km('Total remboursé', plan.totalPaid), km('Restant dû initial', T.sum(ds, function (d) { return d.balanceC; }))],
        charts: [(function () { var shown = all.filter(function (x) { return x.id !== 'prioritaire'; }), L = Math.max.apply(null, shown.map(function (x) { return x.plan.months.length; })), lab = []; for (var i = 1; i <= L; i++) lab.push('M' + i); return { type: 'line', title: 'Restant dû total selon la stratégie', labels: lab, series: shown.map(function (x) { return { name: x.nom, data: lab.map(function (l, i) { var mm = x.plan.months[i]; return mm ? mm.total : (x.plan.duration ? 0 : null); }), dashed: x.id === 'minimums' }; }), unit: 'money' }; })(),
          { type: 'line', title: 'Restant dû par dette (stratégie affichée)', labels: plan.months.map(function (x) { return 'M' + x.m; }), series: ds.map(function (d, i) { return { name: d.name, data: plan.months.map(function (m) { return m.balances[i]; }) }; }), unit: 'money' }],
        table: { title: 'Comparaison des stratégies', columns: [col('nom', 'Stratégie'), col('duree', 'Durée'), col('interets', 'Intérêts', 'money'), col('ordre', 'Ordre de solde')], rows: all.map(function (x) { return { nom: x.nom, duree: T.fmtMonths(x.duree), interets: x.interets, ordre: x.plan.debts.slice().sort(function (a, b) { return (a.paidOff || 9999) - (b.paidOff || 9999); }).map(function (d) { return d.name + (d.paidOff ? ' (M' + d.paidOff + ')' : ''); }).join(' → ') }; }) }, warnings: w };
    }
  });

  /* 11.7 Difficulté de remboursement */
  T.register({
    id: 'difficulte-remboursement', cat: ['dettes', 'imprevus'], name: 'Difficulté de remboursement',
    short: 'Une baisse de revenu ou une dépense imprévue : l’effet sur le reste disponible avec des mensualités en cours.',
    goal: 'Anticiper les mois difficiles quand des crédits sont en cours.',
    inputs: [M('revenu', 'Revenu mensuel', 2300), M('charges', 'Charges hors crédits', 1350), M('mensualites', 'Mensualités de crédit', 520), M('epargne', 'Épargne disponible', 1500), P('baisse', 'Baisse de revenu', 30), I('debut', 'À partir du mois', 3, '', 1, 24), I('duree', 'Pendant', 4, 'mois', 0, 24), M('imprevu', 'Dépense imprévue', 600), I('moisImprevu', 'Au mois', 4, '', 1, 24)],
    hypotheses: ['Les mensualités restent dues pendant la baisse.'], formulas: ['Reste du mois = revenu (éventuellement réduit) − charges − mensualités − imprévu', 'Épargne = épargne précédente + reste'], limits: ['Ne simule pas de renégociation ni de report d’échéance.'],
    example: '−30 % de revenu pendant 4 mois avec 520 € de mensualités.',
    compute: function (p) {
      var bal = C(p.epargne), lab = [], rest = [], eps = [], neg = 0, minB = bal, rows = [];
      for (var m = 1; m <= 12; m++) { var rv = C(p.revenu); if (m >= p.debut && m < p.debut + p.duree) rv = R(rv * (1 - p.baisse / 100)); var imp = m === p.moisImprevu ? C(p.imprevu) : 0; var r = rv - C(p.charges) - C(p.mensualites) - imp; bal += r; if (r < 0) neg++; minB = Math.min(minB, bal); lab.push('M' + m); rest.push(r); eps.push(bal); rows.push({ mois: 'M' + m, revenu: rv, imprevu: imp, reste: r, epargne: bal }); }
      return { summary: neg + ' mois avec un reste négatif ; épargne la plus basse : ' + T.fmt(minB) + '.',
        kpis: [kn('Mois au reste négatif', neg, { tone: 'main' }), km('Épargne la plus basse', minB, { tone: h.tone(minB) }), kp('Part des mensualités dans le revenu normal', C(p.revenu) ? C(p.mensualites) / C(p.revenu) * 100 : 0), km('Épargne après 12 mois', bal)],
        charts: [{ type: 'bar', title: 'Reste disponible chaque mois', labels: lab, series: [{ name: 'Reste', data: rest }], unit: 'money' }, { type: 'line', title: 'Épargne', labels: lab, series: [{ name: 'Épargne', data: eps }], unit: 'money' }],
        table: { title: '12 mois', columns: [col('mois', 'Mois'), col('revenu', 'Revenu', 'money'), col('imprevu', 'Imprévu', 'money'), col('reste', 'Reste', 'money'), col('epargne', 'Épargne', 'money')], rows: rows } };
    }
  });

  /* Capacité d'emprunt pédagogique */
  T.register({
    id: 'capacite-emprunt', cat: ['credit', 'logement'], name: 'Capacité d’emprunt (pédagogique)',
    short: 'À partir d’une mensualité maximale que vous fixez, le montant empruntable selon taux et durée.',
    goal: 'Comprendre le lien entre mensualité, taux, durée et capital.',
    inputs: [M('revenus', 'Revenus mensuels', 3200), P('effort', 'Part maximale des revenus que vous acceptez', 33, { help: 'Choix personnel saisi ; ce n’est pas une règle d’octroi.' }), M('credits', 'Mensualités déjà en cours', 0), P('taux', 'Taux nominal annuel (hypothèse)', 3.5, { max: 25 }), I('duree', 'Durée', 240, 'mois', 12, 480), P('assurance', 'Assurance (% du capital / an)', 0.3, { max: 5 })],
    hypotheses: ['Mensualité disponible = revenus × part − mensualités en cours.', LOAN_NOTE], formulas: ['Capital = mensualité × (1 − (1 + r)^−n) ÷ (r + a), a = assurance mensuelle en proportion du capital'], limits: [LOAN_NOTE],
    example: '33 % de 3 200 € = 1 056 € par mois.',
    compute: function (p) {
      var m = R(C(p.revenus) * p.effort / 100) - C(p.credits), r = T.ratePeriod(p.taux, 12), a = p.assurance / 100 / 12, n = p.duree;
      var factor = r > 0 ? (1 - Math.pow(1 + r, -n)) / r : n, cap = m > 0 ? Math.floor(m / (1 / factor + a)) : 0;
      var durs = [120, 180, 240, 300], rows = durs.map(function (d) { var f = r > 0 ? (1 - Math.pow(1 + r, -d)) / r : d; return { duree: d / 12 + ' ans', capital: m > 0 ? Math.floor(m / (1 / f + a)) : 0 }; });
      return { summary: 'Avec une mensualité de ' + T.fmt(m) + ', le capital correspondant est d’environ ' + T.fmt0(cap) + '.',
        kpis: [km('Mensualité disponible', m, { tone: 'main' }), km('Capital correspondant', cap), km('Coût des intérêts estimé', Math.max(0, m * n - cap - R(cap * a) * n))],
        charts: [{ type: 'bar', title: 'Capital selon la durée', labels: rows.map(function (r) { return r.duree; }), series: [{ name: 'Capital', data: rows.map(function (r) { return r.capital; }) }], unit: 'money' }],
        table: { title: 'Capital selon la durée', columns: [col('duree', 'Durée'), col('capital', 'Capital', 'money')], rows: rows }, warnings: m <= 0 ? ['Aucune mensualité disponible avec ces paramètres.'] : [] };
    }
  });

  /* 12.1 / 12.2 Budget logement (location) */
  T.register({
    id: 'budget-logement', cat: ['logement'], popular: true, name: 'Budget logement',
    short: 'Loyer, charges, énergie, assurance, internet, entretien : coût mensuel, annuel et part des revenus.',
    goal: 'Connaître le coût réel d’un logement, au-delà du seul loyer.',
    inputs: [M('loyer', 'Loyer', 720), M('charges', 'Charges', 60), M('energie', 'Énergie', 85), M('assurance', 'Assurance habitation (annuelle)', 180), M('internet', 'Internet', 30), M('entretien', 'Entretien (annuel)', 150), M('annexes', 'Frais annexes mensuels', 20), M('revenus', 'Revenus mensuels', 2400)],
    hypotheses: ['Les montants annuels sont lissés ÷ 12.'], formulas: ['Coût mensuel = loyer + charges + énergie + internet + annexes + (assurance + entretien) ÷ 12', 'Part des revenus = coût mensuel ÷ revenus'], limits: [],
    example: '720 € de loyer représentent en réalité 942,50 € par mois tout compris.',
    compute: function (p) {
      var items = [['Loyer', C(p.loyer)], ['Charges', C(p.charges)], ['Énergie', C(p.energie)], ['Assurance (lissée)', R(C(p.assurance) / 12)], ['Internet', C(p.internet)], ['Entretien (lissé)', R(C(p.entretien) / 12)], ['Annexes', C(p.annexes)]], tot = T.sum(items, function (x) { return x[1]; });
      return { summary: 'Coût réel : ' + T.fmt(tot) + ' par mois.',
        kpis: [km('Coût mensuel', tot, { tone: 'main' }), km('Coût annuel', tot * 12), kp('Part des revenus', C(p.revenus) ? tot / C(p.revenus) * 100 : 0), km('Au-delà du loyer', tot - C(p.loyer))],
        charts: [{ type: 'donut', title: 'Composition du coût', labels: items.map(function (x) { return x[0]; }), series: [{ name: 'Mensuel', data: items.map(function (x) { return x[1]; }) }], unit: 'money' }],
        table: { title: 'Détail', columns: [col('poste', 'Poste'), col('m', 'Mensuel', 'money'), col('a', 'Annuel', 'money')], rows: items.map(function (x) { return { poste: x[0], m: x[1], a: x[1] * 12 }; }) } };
    }
  });

  /* 12.3 Achat immobilier */
  T.register({
    id: 'achat-immobilier', cat: ['logement', 'credit'], name: 'Achat immobilier (pédagogique)',
    short: 'Prix, apport, frais, taux, assurance et charges : mensualité, coût total et budget mensuel du propriétaire.',
    goal: 'Comprendre les grandes masses d’un achat financé par emprunt.',
    inputs: [M('prix', 'Prix du bien', 220000), M('apport', 'Apport', 30000), P('frais', 'Frais d’acquisition (% du prix, hypothèse)', 7.5, { max: 15 }), P('taux', 'Taux nominal (hypothèse)', 3.5, { max: 15 }), I('duree', 'Durée', 300, 'mois', 12, 360), P('assurance', 'Assurance (% du capital / an)', 0.3, { max: 3 }), M('charges', 'Charges et taxes annuelles du propriétaire', 2200), M('entretien', 'Entretien annuel provisionné', 1000)],
    hypotheses: ['Les frais d’acquisition sont financés par l’apport en priorité ; le reste du prix est emprunté.', LOAN_NOTE], formulas: ['Emprunt = prix + frais − apport', 'Coût mensuel propriétaire = mensualité + assurance + (charges + entretien) ÷ 12'], limits: [LOAN_NOTE, 'Les frais réels dépendent du bien et de la réglementation : saisissez votre propre estimation.'],
    example: 'Avec 7,5 % de frais, 220 000 € coûtent 236 500 € avant financement.',
    compute: function (p) {
      var fr = R(C(p.prix) * p.frais / 100), emp = Math.max(0, C(p.prix) + fr - C(p.apport)), ins = R(emp * p.assurance / 100 / 12), a = T.amortize({ principalC: emp, annualPct: p.taux, n: p.duree, insuranceC: ins });
      var mens = (a.firstPayment || 0) + ins, prop = mens + R((C(p.charges) + C(p.entretien)) / 12);
      return { summary: 'Emprunt de ' + T.fmt0(emp) + ' ; coût mensuel du propriétaire ≈ ' + T.fmt(prop) + '.',
        kpis: [km('Coût mensuel propriétaire', prop, { tone: 'main' }), km('Mensualité avec assurance', mens), km('Montant emprunté', emp), km('Frais d’acquisition', fr), km('Intérêts totaux', a.totalInterest), km('Coût total du crédit', a.totalCost)],
        charts: [{ type: 'line', title: 'Capital restant dû (par an)', labels: a.rows.filter(function (r) { return r.k % 12 === 0; }).map(function (r) { return 'An ' + r.k / 12; }), series: [{ name: 'Restant dû', data: a.rows.filter(function (r) { return r.k % 12 === 0; }).map(function (r) { return r.balance; }) }], unit: 'money' }],
        table: { title: 'Synthèse annuelle', columns: [col('an', 'Année'), col('interets', 'Intérêts payés', 'money'), col('capital', 'Capital remboursé', 'money'), col('restant', 'Restant dû', 'money')], rows: (function () { var out = []; for (var y = 0; y * 12 < a.rows.length; y++) { var sl = a.rows.slice(y * 12, y * 12 + 12); out.push({ an: 'Année ' + (y + 1), interets: T.sum(sl, function (r) { return r.interest; }), capital: T.sum(sl, function (r) { return r.principal; }), restant: sl[sl.length - 1].balance }); } return out; })() } };
    }
  });

  /* 12.4 Louer ou acheter */
  T.register({
    id: 'louer-ou-acheter', cat: ['logement', 'scenarios', 'patrimoine'], name: 'Louer ou acheter',
    short: 'Deux trajectoires de patrimoine net sur plusieurs années, avec toutes les hypothèses visibles.',
    goal: 'Comparer deux scénarios — sans recommandation automatique.',
    inputs: [I('horizon', 'Horizon', 12, 'ans', 1, 30), M('loyer', 'Loyer mensuel (hors charges)', 950), PS('hausseLoyer', 'Évolution annuelle du loyer', 1.5), M('prix', 'Prix d’achat', 240000), M('apport', 'Apport', 40000), P('frais', 'Frais d’acquisition (%)', 7.5, { max: 15 }), P('taux', 'Taux du prêt', 3.5, { max: 15 }), I('duree', 'Durée du prêt', 300, 'mois', 12, 360), P('assurance', 'Assurance (%/an)', 0.3, { max: 3 }), M('chargesProp', 'Charges et taxes propriétaire / an', 2800), PS('valorisation', 'Évolution annuelle du prix du bien', 1), P('fraisRevente', 'Frais de revente (%)', 5, { max: 15 }), P('placement', 'Rendement du placement du locataire', 2.5, { max: 15 })],
    hypotheses: ['Le locataire place l’apport et les frais évités, puis chaque mois la différence si le coût propriétaire est plus élevé que le loyer (et inversement pour le propriétaire).', 'Patrimoine net propriétaire = valeur du bien − frais de revente − capital restant dû + placement éventuel.', 'Toutes les évolutions sont des hypothèses constantes.'],
    formulas: ['Coût propriétaire mensuel = mensualité + assurance + charges ÷ 12', 'Écart mensuel = coût propriétaire − loyer ; investi par celui qui paie le moins'], limits: ['Ne tient pas compte de la fiscalité, des travaux importants, ni des frais de déménagement.', 'Ce résultat n’est pas une recommandation.'],
    example: 'Changer l’évolution du prix du bien de 1 % à 0 % peut inverser la comparaison.',
    compute: function (p) {
      var fr = R(C(p.prix) * p.frais / 100), emp = Math.max(0, C(p.prix) + fr - C(p.apport)), ins = R(emp * p.assurance / 100 / 12), a = T.amortize({ principalC: emp, annualPct: p.taux, n: p.duree, insuranceC: ins });
      var rP = T.rateEquivMonthly(p.placement), loc = C(p.apport), prop = 0, loyer = C(p.loyer), lab = [], sL = [], sP = [], rows = [];
      for (var m = 1; m <= p.horizon * 12; m++) {
        if (m > 1 && (m - 1) % 12 === 0) loyer = R(loyer * (1 + p.hausseLoyer / 100));
        var row = a.rows[m - 1], mens = row ? row.payment + row.insurance : 0, cp = mens + R(C(p.chargesProp) / 12), diff = cp - loyer;
        loc += R(loc * rP); prop += R(prop * rP);
        if (diff > 0) loc += diff; else prop += -diff;
        if (m % 12 === 0) { var y = m / 12, val = R(C(p.prix) * Math.pow(1 + p.valorisation / 100, y)), crd = row ? row.balance : 0, netP = val - R(val * p.fraisRevente / 100) - crd + prop; lab.push('An ' + y); sL.push(loc); sP.push(netP); rows.push({ an: 'Année ' + y, loyer: loyer, coutProp: cp, locataire: loc, valeur: val, crd: crd, proprietaire: netP, ecart: netP - loc }); }
      }
      var last = rows[rows.length - 1];
      return { summary: 'Après ' + p.horizon + ' ans, avec ces hypothèses, l’écart de patrimoine net (propriétaire − locataire) est de ' + T.fmt0(last.ecart) + '.',
        kpis: [km('Patrimoine net locataire', last.locataire), km('Patrimoine net propriétaire', last.proprietaire), km('Écart propriétaire − locataire', last.ecart, { tone: 'main' }), km('Coût propriétaire mensuel initial', rows[0] ? rows[0].coutProp : 0)],
        charts: [{ type: 'line', title: 'Patrimoine net selon le scénario', labels: lab, series: [{ name: 'Locataire', data: sL }, { name: 'Propriétaire', data: sP }], unit: 'money' }],
        table: { title: 'Année par année', columns: [col('an', 'Année'), col('loyer', 'Loyer mensuel', 'money'), col('coutProp', 'Coût propriétaire', 'money'), col('valeur', 'Valeur du bien', 'money'), col('crd', 'Restant dû', 'money'), col('locataire', 'Net locataire', 'money'), col('proprietaire', 'Net propriétaire', 'money')], rows: rows },
        warnings: ['Comparaison pédagogique : elle dépend entièrement des hypothèses saisies et ne constitue pas un conseil.'] };
    }
  });

  /* 12.5 / 15.5 Déménagement et premier logement */
  T.register({
    id: 'demenagement', cat: ['logement', 'famille'], name: 'Déménagement et premier logement',
    short: 'Coût initial (dépôt, transport, mobilier, installation) et nouveau budget mensuel.',
    goal: 'Préparer le budget d’un déménagement ou d’une première installation.',
    inputs: [M('depot', 'Dépôt de garantie', 750), M('transport', 'Transport et déménagement', 450), M('mobilier', 'Mobilier et équipement', 1200), M('admin', 'Frais administratifs', 150), M('installation', 'Installation (ouvertures de contrats…)', 80), M('ancien', 'Ancien coût mensuel du logement', 0), M('nouveau', 'Nouveau coût mensuel du logement', 820), M('epargne', 'Épargne disponible', 2000)],
    hypotheses: ['Le dépôt de garantie est compté dans le coût initial (il est en principe restitué à la sortie).'], formulas: ['Coût initial = Σ frais ponctuels', 'Écart mensuel = nouveau − ancien'], limits: [],
    example: 'Une première installation peut demander plus de 2 600 € avant le premier loyer.',
    compute: function (p) {
      var it = [['Dépôt de garantie', C(p.depot)], ['Transport', C(p.transport)], ['Mobilier', C(p.mobilier)], ['Administratif', C(p.admin)], ['Installation', C(p.installation)]], ini = T.sum(it, function (x) { return x[1]; }), d = C(p.nouveau) - C(p.ancien);
      return { summary: 'Coût initial : ' + T.fmt(ini) + ' ; budget logement mensuel : ' + (d >= 0 ? '+' : '') + T.fmt(d) + '.',
        kpis: [km('Coût initial', ini, { tone: 'main' }), km('Écart mensuel', d, { tone: d > 0 ? 'neg' : 'pos' }), km('Épargne après installation', C(p.epargne) - ini, { tone: h.tone(C(p.epargne) - ini) }), km('Coût la première année', ini + C(p.nouveau) * 12)],
        charts: [{ type: 'donut', title: 'Coût initial', labels: it.map(function (x) { return x[0]; }), series: [{ name: 'Montant', data: it.map(function (x) { return x[1]; }) }], unit: 'money' }],
        warnings: C(p.epargne) < ini ? ['L’épargne disponible ne couvre pas le coût initial (manque ' + T.fmt(ini - C(p.epargne)) + ').'] : [] };
    }
  });

  /* 12.6 Colocation */
  T.register({
    id: 'colocation', cat: ['logement', 'famille'], name: 'Colocation : partage des dépenses',
    short: 'Parts égales, personnalisées, selon les revenus ou selon l’usage.',
    goal: 'Trouver une répartition que chacun comprend.',
    inputs: [M('total', 'Total mensuel à partager', 1650), S('mode', 'Répartition', [['egal', 'Parts égales'], ['revenus', 'Au prorata des revenus'], ['usage', 'Selon l’usage (%)'], ['perso', 'Parts personnalisées (€)']], 'egal'),
      Rw('personnes', 'Colocataires (fictifs)', [h.ct('nom', 'Nom'), h.cm('revenu', 'Revenu'), h.cp('usage', 'Usage %', 0, { min: 0, max: 100 }), h.cm('perso', 'Part personnalisée')], [{ nom: 'Personne A', revenu: 1800, usage: 40, perso: 600 }, { nom: 'Personne B', revenu: 1400, usage: 35, perso: 550 }, { nom: 'Personne C', revenu: 1100, usage: 25, perso: 500 }])],
    hypotheses: ['Répartition au centime près sans perte (plus fort reste).'], formulas: ['Part = total × poids ÷ Σ poids (poids = 1, revenu, ou usage)'], limits: ['En mode personnalisé, l’écart avec le total est signalé.'],
    example: 'Au prorata des revenus, la personne A paie 690,70 €.',
    compute: function (p) {
      var t = C(p.total), ps = p.personnes, w = p.mode === 'egal' ? ps.map(function () { return 1; }) : p.mode === 'revenus' ? ps.map(function (x) { return C(x.revenu); }) : ps.map(function (x) { return x.usage; });
      var parts = p.mode === 'perso' ? ps.map(function (x) { return C(x.perso); }) : T.allocate(t, w), gap = t - T.sum(parts);
      var rows = ps.map(function (x, i) { return { nom: x.nom, part: parts[i], pct: t ? parts[i] / t * 100 : 0, effort: C(x.revenu) ? parts[i] / C(x.revenu) * 100 : 0 }; });
      return { summary: 'Répartition ' + ({ egal: 'en parts égales', revenus: 'au prorata des revenus', usage: 'selon l’usage', perso: 'personnalisée' })[p.mode] + '.',
        kpis: rows.map(function (r, i) { return km(r.nom, r.part, { tone: i === 0 ? 'main' : '', hint: T.fmtPct(r.effort) + ' de son revenu' }); }),
        charts: [{ type: 'donut', title: 'Parts', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Part', data: parts }], unit: 'money' }],
        table: { title: 'Répartition', columns: [col('nom', 'Colocataire'), col('part', 'Part', 'money'), col('pct', 'Part du total', 'pct'), col('effort', 'Part de son revenu', 'pct')], rows: rows },
        warnings: gap !== 0 ? ['Les parts ne couvrent pas exactement le total (écart ' + T.fmt(gap) + ').'] : [] };
    }
  });
})(typeof window !== 'undefined' ? window : globalThis);

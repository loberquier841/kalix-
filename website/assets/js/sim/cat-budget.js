/* Catalogue 1/4 — Budget, trésorerie, revenus, dépenses, abonnements. */
(function (G) {
  'use strict';
  var T = G.KALIX, h = T.h, C = T.C, R = T.roundHalfAway;
  var M = h.M, MS = h.MS, P = h.P, PS = h.PS, I = h.I, S = h.S, D = h.D, Rw = h.R, km = h.km, kp = h.kp, kt = h.kt, kmo = h.kmo, kn = h.kn, col = h.col;
  var FO = T.FREQ_OPTIONS;

  /* 8.1 Budget mensuel */
  T.register({
    id: 'budget-mensuel', cat: ['budget'], popular: true, name: 'Budget mensuel',
    short: 'Revenus, dépenses fixes, variables et occasionnelles : votre reste disponible et votre taux d’épargne.',
    goal: 'Voir en un coup d’œil ce qui reste chaque mois et comment se répartissent les dépenses.',
    inputs: [M('revenus', 'Revenus nets du mois', 2400), M('fixes', 'Dépenses fixes (loyer, assurances…)', 950), M('variables', 'Dépenses variables (courses, sorties…)', 650),
      M('occasionnelles', 'Dépenses occasionnelles annuelles', 1200, { help: 'Total sur une année (cadeaux, entretien…). Mensualisé ÷ 12.' }),
      M('remboursements', 'Remboursements de crédit', 0), M('autres', 'Autres charges', 50), M('epargne', 'Épargne programmée', 200), I('mois', 'Projection sur', 12, 'mois', 1, 60)],
    hypotheses: ['Les montants sont constants chaque mois.', 'Les dépenses occasionnelles sont lissées : montant annuel ÷ 12, arrondi au centime.'],
    formulas: ['Dépenses = fixes + variables + occasionnelles/12 + remboursements + autres', 'Reste disponible = revenus − dépenses − épargne programmée', 'Capacité d’épargne = revenus − dépenses', 'Taux d’épargne = capacité d’épargne ÷ revenus × 100'],
    limits: ['Ne tient pas compte des variations d’un mois à l’autre (voir « Budget annuel »).'],
    example: 'Avec 2 400 € de revenus et 1 750 € de dépenses lissées, la capacité d’épargne est de 650 € (27,1 %).',
    compute: function (p) {
      var rev = C(p.revenus), occ = R(C(p.occasionnelles) / 12);
      var parts = [['Fixes', C(p.fixes)], ['Variables', C(p.variables)], ['Occasionnelles (lissées)', occ], ['Remboursements', C(p.remboursements)], ['Autres', C(p.autres)]];
      var dep = T.sum(parts, function (x) { return x[1]; }), cap = rev - dep, ep = C(p.epargne), reste = cap - ep, taux = rev > 0 ? cap / rev * 100 : 0;
      var labels = [], cum = [], epc = [], c = 0, e = 0;
      for (var i = 1; i <= p.mois; i++) { c += reste; e += ep; labels.push('M' + i); cum.push(c); epc.push(e); }
      var w = [];
      if (rev === 0) w.push('Aucun revenu saisi : le taux d’épargne n’est pas calculable.');
      if (reste < 0) w.push('Le reste disponible est négatif : les dépenses et l’épargne programmée dépassent les revenus.');
      return {
        summary: 'Chaque mois, il reste ' + T.fmt(reste) + ' après dépenses et épargne programmée.',
        kpis: [km('Reste disponible / mois', reste, { tone: 'main' }), km('Total des revenus', rev), km('Total des dépenses', dep), km('Capacité d’épargne', cap, { tone: h.tone(cap) }), kp('Taux d’épargne', taux, { hint: 'Capacité ÷ revenus' }), km('Épargne cumulée sur ' + p.mois + ' mois', e + Math.max(0, c))],
        steps: ['Occasionnelles lissées : ' + T.fmt(C(p.occasionnelles)) + ' ÷ 12 = ' + T.fmt(occ), 'Dépenses : ' + parts.map(function (x) { return T.fmt(x[1]); }).join(' + ') + ' = ' + T.fmt(dep), 'Capacité : ' + T.fmt(rev) + ' − ' + T.fmt(dep) + ' = ' + T.fmt(cap), 'Reste : ' + T.fmt(cap) + ' − ' + T.fmt(ep) + ' = ' + T.fmt(reste)],
        charts: [{ type: 'donut', title: 'Répartition des dépenses', labels: parts.map(function (x) { return x[0]; }), series: [{ name: 'Dépenses', data: parts.map(function (x) { return x[1]; }) }], unit: 'money' },
          { type: 'line', title: 'Cumul sur ' + p.mois + ' mois', labels: labels, series: [{ name: 'Reste cumulé', data: cum }, { name: 'Épargne programmée cumulée', data: epc, dashed: true }], unit: 'money' }],
        table: { title: 'Détail des postes', columns: [col('poste', 'Poste'), col('mensuel', 'Par mois', 'money'), col('annuel', 'Par an', 'money'), col('part', 'Part des revenus', 'pct')],
          rows: parts.map(function (x) { return { poste: x[0], mensuel: x[1], annuel: x[1] * 12, part: rev ? x[1] / rev * 100 : 0 }; }).concat([{ poste: 'Épargne programmée', mensuel: ep, annuel: ep * 12, part: rev ? ep / rev * 100 : 0 }, { poste: 'Reste disponible', mensuel: reste, annuel: reste * 12, part: rev ? reste / rev * 100 : 0 }]) },
        warnings: w
      };
    }
  });

  /* 8.2 Budget annuel */
  T.register({
    id: 'budget-annuel', cat: ['budget'], popular: true, name: 'Budget annuel (12 mois)',
    short: 'Un budget de base et des variations saisonnières : vacances, rentrée, impôts, assurances…',
    goal: 'Repérer à l’avance les mois tendus et les mois plus favorables.',
    inputs: [D('debut', 'Premier mois', '2027-01-01'), M('revenu', 'Revenu mensuel de base', 2300), M('depenses', 'Dépenses mensuelles de base', 1850), MS('solde', 'Solde de départ', 500),
      Rw('variations', 'Variations ponctuelles', [h.ct('libelle', 'Libellé'), h.cn('mois', 'Mois (1-12)', 1, 1, 12), h.cms('montant', 'Montant (+ revenu / − dépense)')],
        [{ libelle: 'Assurance auto', mois: 2, montant: -420 }, { libelle: 'Prime', mois: 6, montant: 600 }, { libelle: 'Vacances d’été', mois: 8, montant: -1100 }, { libelle: 'Rentrée', mois: 9, montant: -350 }, { libelle: 'Impôt (montant saisi)', mois: 9, montant: -300 }, { libelle: 'Fêtes', mois: 12, montant: -450 }])],
    hypotheses: ['Le revenu et les dépenses de base sont identiques chaque mois.', 'Chaque variation s’applique au mois indiqué (1 = premier mois de la période).'],
    formulas: ['Résultat du mois = revenu − dépenses + Σ variations du mois', 'Solde fin de mois = solde précédent + résultat du mois'],
    limits: ['Les montants d’impôt ou d’assurance sont ceux que vous saisissez : aucun barème officiel n’est appliqué.'],
    example: 'Un mois d’août avec 1 100 € de vacances fait passer le résultat de +450 € à −650 €.',
    compute: function (p) {
      var start = T.parseISO(p.debut), rev = C(p.revenu), dep = C(p.depenses), bal = C(p.solde), rows = [], res = [], sold = [], labels = [];
      for (var m = 1; m <= 12; m++) {
        var v = p.variations.filter(function (x) { return Math.round(x.mois) === m; }), dv = T.sum(v, function (x) { return C(x.montant); });
        var r = rev - dep + dv; bal += r; var lab = T.monthLabel(T.addMonths(start, m - 1));
        labels.push(lab); res.push(r); sold.push(bal);
        rows.push({ mois: lab, base: rev - dep, variations: dv, detail: v.map(function (x) { return x.libelle; }).join(', ') || '—', resultat: r, solde: bal });
      }
      var minR = Math.min.apply(null, res), maxR = Math.max.apply(null, res), iMin = res.indexOf(minR), iMax = res.indexOf(maxR), neg = res.filter(function (x) { return x < 0; }).length;
      return {
        summary: 'Sur 12 mois, le solde passe de ' + T.fmt(C(p.solde)) + ' à ' + T.fmt(bal) + '. Mois le plus tendu : ' + labels[iMin] + '.',
        kpis: [km('Solde en fin de période', bal, { tone: 'main' }), km('Résultat annuel', bal - C(p.solde), { tone: h.tone(bal - C(p.solde)) }), kt('Mois le plus tendu', labels[iMin] + ' (' + T.fmt(minR) + ')'), kt('Mois le plus favorable', labels[iMax] + ' (' + T.fmt(maxR) + ')'), kn('Mois en déficit', neg), km('Solde le plus bas', Math.min.apply(null, sold))],
        charts: [{ type: 'bar', title: 'Résultat de chaque mois', labels: labels, series: [{ name: 'Résultat', data: res }], unit: 'money' }, { type: 'line', title: 'Solde fin de mois', labels: labels, series: [{ name: 'Solde', data: sold }], unit: 'money' }],
        table: { title: 'Mois par mois', columns: [col('mois', 'Mois'), col('base', 'Base', 'money'), col('variations', 'Variations', 'money'), col('detail', 'Détail'), col('resultat', 'Résultat', 'money'), col('solde', 'Solde', 'money')], rows: rows },
        steps: ['Base mensuelle : ' + T.fmt(rev) + ' − ' + T.fmt(dep) + ' = ' + T.fmt(rev - dep), 'Total des variations : ' + T.fmt(T.sum(p.variations, function (x) { return C(x.montant); }))]
      };
    }
  });

  /* 8.3 Budget hebdomadaire */
  T.register({
    id: 'budget-hebdo', cat: ['budget'], name: 'Budget hebdomadaire',
    short: 'Répartit un budget mensuel sur les semaines réelles du mois (fin de mois et années bissextiles comprises).',
    goal: 'Savoir combien dépenser par semaine et repérer un dépassement en cours de mois.',
    inputs: [I('annee', 'Année', 2027, '', 2000, 2100), S('mois', 'Mois', T.MOIS_LONG.map(function (m, i) { return [String(i), m]; }), '1'), M('budget', 'Budget du mois pour les dépenses courantes', 600),
      Rw('depense', 'Dépensé par semaine (simulé)', [h.cn('semaine', 'Semaine n°', 1, 1, 6), h.cm('montant', 'Dépensé')], [{ semaine: 1, montant: 120 }, { semaine: 2, montant: 175 }])],
    hypotheses: ['Les semaines vont du lundi au dimanche ; la première et la dernière peuvent être incomplètes.', 'Le budget est réparti au prorata du nombre de jours de chaque semaine, au centime près.'],
    formulas: ['Budget de la semaine = budget × jours de la semaine ÷ jours du mois (méthode du plus fort reste pour ne perdre aucun centime)', 'Moyenne quotidienne = budget ÷ jours du mois'],
    limits: ['Ne tient pas compte des dépenses concentrées sur un jour précis (loyer…) : saisissez uniquement les dépenses courantes.'],
    example: 'En février 2028 (29 jours), 600 € donnent 20,69 € par jour.',
    compute: function (p) {
      var y = p.annee, m0 = Number(p.mois), nd = T.daysInMonth(y, m0), b = C(p.budget), weeks = [], cur = null;
      for (var d = 1; d <= nd; d++) { var dt = new Date(Date.UTC(y, m0, d)), wd = (dt.getUTCDay() + 6) % 7; if (!cur || wd === 0) { cur = { from: d, to: d, days: 0 }; weeks.push(cur); } cur.to = d; cur.days++; }
      var alloc = T.allocate(b, weeks.map(function (w) { return w.days; })), rows = [], over = 0, carry = 0;
      weeks.forEach(function (w, i) { var sp = T.sum(p.depense.filter(function (x) { return Math.round(x.semaine) === i + 1; }), function (x) { return C(x.montant); }); var rest = alloc[i] - sp; if (rest < 0) over++; carry += rest; rows.push({ semaine: 'S' + (i + 1) + ' (' + w.from + '–' + w.to + ')', jours: w.days, budget: alloc[i], depense: sp, reste: rest, cumul: carry }); });
      var spent = T.sum(rows, function (r) { return r.depense; });
      return {
        summary: T.MOIS_LONG[m0] + ' ' + y + ' compte ' + nd + ' jours et ' + weeks.length + ' semaines entamées.',
        kpis: [km('Budget moyen / jour', R(b / nd), { tone: 'main' }), km('Budget consommé', spent), km('Reste sur le mois', b - spent, { tone: h.tone(b - spent) }), kn('Semaines en dépassement', over), kn('Jours dans le mois', nd)],
        charts: [{ type: 'bar', title: 'Budget et dépenses par semaine', labels: rows.map(function (r, i) { return 'S' + (i + 1); }), series: [{ name: 'Budget', data: rows.map(function (r) { return r.budget; }) }, { name: 'Dépensé', data: rows.map(function (r) { return r.depense; }) }], unit: 'money' }],
        table: { title: 'Semaines du mois', columns: [col('semaine', 'Semaine'), col('jours', 'Jours', 'num'), col('budget', 'Budget', 'money'), col('depense', 'Dépensé', 'money'), col('reste', 'Reste', 'money'), col('cumul', 'Reste cumulé', 'money')], rows: rows },
        steps: ['Jours du mois : ' + nd + (m0 === 1 ? (T.isLeap(y) ? ' (année bissextile)' : ' (année non bissextile)') : ''), 'Répartition : ' + alloc.map(T.fmt).join(' + ') + ' = ' + T.fmt(b)]
      };
    }
  });

  /* 8.4 Budget quotidien */
  T.register({
    id: 'budget-quotidien', cat: ['budget'], name: 'Budget quotidien',
    short: 'Combien dépenser par jour jusqu’à une date donnée, en gardant une réserve.',
    goal: 'Transformer l’argent disponible en un montant quotidien simple à suivre.',
    inputs: [M('disponible', 'Argent disponible aujourd’hui', 640), D('debut', 'Date du jour', '2027-03-12'), D('fin', 'Fin de la période (veille du prochain revenu)', '2027-03-31'), M('prevues', 'Dépenses déjà prévues d’ici là', 180), M('reserve', 'Réserve à conserver', 100)],
    hypotheses: ['Le jour de début et le jour de fin sont tous deux comptés.'],
    formulas: ['Jours = fin − début + 1', 'Montant libre = disponible − dépenses prévues − réserve', 'Budget quotidien = montant libre ÷ jours (arrondi au centime inférieur pour ne jamais dépasser)'],
    limits: ['Si le montant libre est négatif, aucun budget quotidien n’est possible sans entamer la réserve.'],
    example: '640 € − 180 € − 100 € = 360 € sur 20 jours, soit 18,00 € par jour.',
    compute: function (p) {
      var a = T.parseISO(p.debut), b = T.parseISO(p.fin), days = T.daysBetween(a, b) + 1, free = C(p.disponible) - C(p.prevues) - C(p.reserve), w = [];
      if (days <= 0) return { error: 'La date de fin doit être postérieure ou égale à la date du jour.' };
      var daily = free > 0 ? Math.floor(free / days) : 0; if (free < 0) w.push('Les dépenses prévues et la réserve dépassent l’argent disponible de ' + T.fmt(-free) + '.');
      var labels = [], line = [], left = free;
      for (var i = 0; i < Math.min(days, 92); i++) { labels.push(T.addDays(a, i).getUTCDate() + ' ' + T.MOIS[T.addDays(a, i).getUTCMonth()]); left -= daily; line.push(left); }
      return {
        summary: 'Vous pouvez dépenser ' + T.fmt(daily) + ' par jour pendant ' + days + ' jours.',
        kpis: [km('Budget par jour', daily, { tone: 'main' }), kn('Jours restants', days), km('Montant libre', free, { tone: h.tone(free) }), km('Budget par semaine', daily * 7), km('Reste théorique final (hors réserve)', free - daily * days)],
        charts: [{ type: 'line', title: 'Montant libre restant si vous dépensez exactement le budget du jour', labels: labels, series: [{ name: 'Montant libre restant', data: line }], unit: 'money' }],
        steps: ['Jours : du ' + T.fmtDate(a) + ' au ' + T.fmtDate(b) + ' = ' + days + ' jours', 'Montant libre : ' + T.fmt(C(p.disponible)) + ' − ' + T.fmt(C(p.prevues)) + ' − ' + T.fmt(C(p.reserve)) + ' = ' + T.fmt(free), 'Par jour : ' + T.fmt(free) + ' ÷ ' + days + ' = ' + T.fmt(daily) + ' (arrondi inférieur)'],
        warnings: w
      };
    }
  });

  /* 8.5 Enveloppes */
  T.register({
    id: 'enveloppes', cat: ['budget', 'depenses'], popular: true, name: 'Budget par enveloppes',
    short: 'Répartissez vos revenus en enveloppes et déplacez des montants de l’une à l’autre.',
    goal: 'Visualiser l’impact d’un transfert entre enveloppes sur ce qui reste dans chacune.',
    inputs: [M('revenu', 'Montant à répartir', 2200),
      Rw('env', 'Enveloppes', [h.ct('nom', 'Enveloppe'), h.cm('alloue', 'Alloué'), h.cm('depense', 'Déjà dépensé')],
        [{ nom: 'Logement', alloue: 800, depense: 800 }, { nom: 'Alimentation', alloue: 420, depense: 310 }, { nom: 'Transport', alloue: 120, depense: 95 }, { nom: 'Loisirs', alloue: 150, depense: 170 }, { nom: 'Santé', alloue: 60, depense: 20 }, { nom: 'Abonnements', alloue: 70, depense: 68 }, { nom: 'Épargne', alloue: 300, depense: 0 }, { nom: 'Imprévus', alloue: 100, depense: 0 }]),
      Rw('transferts', 'Transferts entre enveloppes', [h.ct('de', 'De (nom exact)'), h.ct('vers', 'Vers (nom exact)'), h.cm('montant', 'Montant')], [{ de: 'Santé', vers: 'Loisirs', montant: 25 }])],
    hypotheses: ['Les transferts sont appliqués dans l’ordre saisi.', 'Le nom de l’enveloppe doit être identique (majuscules ignorées).'],
    formulas: ['Reste d’une enveloppe = alloué ± transferts − dépensé', 'Non alloué = montant à répartir − Σ alloué'],
    limits: ['Les transferts vers une enveloppe inconnue sont ignorés et signalés.'],
    example: 'Déplacer 25 € de « Santé » vers « Loisirs » ramène le dépassement des loisirs de 20 € à 0 €.',
    compute: function (p) {
      var env = p.env.map(function (e) { return { nom: e.nom, init: C(e.alloue), alloue: C(e.alloue), depense: C(e.depense), delta: 0 }; }), w = [];
      function find(n) { n = String(n).trim().toLowerCase(); for (var i = 0; i < env.length; i++) if (env[i].nom.trim().toLowerCase() === n) return env[i]; return null; }
      p.transferts.forEach(function (t, i) { var a = find(t.de), b = find(t.vers), m = C(t.montant); if (!a || !b) { w.push('Transfert n°' + (i + 1) + ' ignoré : enveloppe « ' + (!a ? t.de : t.vers) + ' » introuvable.'); return; } a.alloue -= m; a.delta -= m; b.alloue += m; b.delta += m; });
      var tot = T.sum(env, function (e) { return e.alloue; }), rev = C(p.revenu), un = rev - tot, overN = 0;
      var rows = env.map(function (e) { var r = e.alloue - e.depense; if (r < 0) overN++; return { nom: e.nom, init: e.init, delta: e.delta, alloue: e.alloue, depense: e.depense, reste: r, conso: e.alloue > 0 ? e.depense / e.alloue * 100 : (e.depense > 0 ? 100 : 0) }; });
      if (un < 0) w.push('Les enveloppes dépassent le montant à répartir de ' + T.fmt(-un) + '.');
      return {
        summary: overN ? overN + ' enveloppe(s) en dépassement après transferts.' : 'Aucune enveloppe en dépassement après transferts.',
        kpis: [km('Non alloué', un, { tone: 'main' }), km('Total alloué', tot), km('Total dépensé', T.sum(rows, function (r) { return r.depense; })), km('Reste total dans les enveloppes', T.sum(rows, function (r) { return r.reste; })), kn('Enveloppes en dépassement', overN)],
        charts: [{ type: 'bar', title: 'Alloué et dépensé par enveloppe', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Alloué', data: rows.map(function (r) { return r.alloue; }) }, { name: 'Dépensé', data: rows.map(function (r) { return r.depense; }) }], unit: 'money' }],
        table: { title: 'Enveloppes après transferts', columns: [col('nom', 'Enveloppe'), col('init', 'Alloué initial', 'money'), col('delta', 'Transferts', 'money'), col('alloue', 'Alloué final', 'money'), col('depense', 'Dépensé', 'money'), col('reste', 'Reste', 'money'), col('conso', 'Consommé', 'pct')], rows: rows },
        warnings: w
      };
    }
  });

  /* 8.6 Revenus variables */
  T.register({
    id: 'revenus-variables', cat: ['budget', 'revenus'], name: 'Budget à revenus variables',
    short: 'Comparez un mois faible, moyen et fort, avec une saisonnalité simple.',
    goal: 'Construire un budget qui tient même les mois où les revenus sont bas.',
    inputs: [M('min', 'Revenu d’un mois faible', 1300), M('moy', 'Revenu d’un mois moyen', 2100), M('max', 'Revenu d’un mois fort', 3200), I('creux', 'Nombre de mois faibles par an', 3, 'mois', 0, 12), I('forts', 'Nombre de mois forts par an', 2, 'mois', 0, 12), M('fixes', 'Charges fixes', 1050), M('variables', 'Dépenses variables', 550), MS('solde', 'Réserve de départ', 800)],
    hypotheses: ['Les mois faibles sont placés en début d’année, les mois forts en fin d’année (cas le plus défavorable pour la trésorerie).', 'Les autres mois sont des mois moyens.'],
    formulas: ['Résultat d’un mois = revenu du mois − charges fixes − dépenses variables', 'Revenu annuel = faible × n₁ + fort × n₂ + moyen × (12 − n₁ − n₂)'],
    limits: ['La répartition réelle des mois faibles et forts peut être différente : testez plusieurs hypothèses avec les scénarios.'],
    example: 'Avec 3 mois faibles en début d’année, la réserve de 800 € descend à 50 € avant de remonter.',
    compute: function (p) {
      var nC = Math.min(p.creux, 12), nF = Math.min(p.forts, 12 - nC), dep = C(p.fixes) + C(p.variables), bal = C(p.solde), labels = [], sol = [], rows = [], minB = bal, revs = [];
      for (var m = 1; m <= 12; m++) { var type = m <= nC ? 'faible' : (m > 12 - nF ? 'fort' : 'moyen'); var rv = C(type === 'faible' ? p.min : type === 'fort' ? p.max : p.moy); revs.push(rv); var r = rv - dep; bal += r; minB = Math.min(minB, bal); labels.push('M' + m); sol.push(bal); rows.push({ mois: 'M' + m, type: type, revenu: rv, resultat: r, solde: bal }); }
      var annual = T.sum(revs), smooth = R(annual / 12);
      return {
        summary: 'Revenu lissé de ' + T.fmt(smooth) + ' par mois ; le solde le plus bas atteint ' + T.fmt(minB) + '.',
        kpis: [km('Revenu mensuel lissé', smooth, { tone: 'main' }), km('Résultat d’un mois faible', C(p.min) - dep, { tone: h.tone(C(p.min) - dep) }), km('Résultat d’un mois moyen', C(p.moy) - dep, { tone: h.tone(C(p.moy) - dep) }), km('Résultat d’un mois fort', C(p.max) - dep, { tone: h.tone(C(p.max) - dep) }), km('Solde le plus bas', minB, { tone: h.tone(minB) }), km('Résultat annuel', annual - dep * 12, { tone: h.tone(annual - dep * 12) })],
        charts: [{ type: 'line', title: 'Solde au fil de l’année', labels: labels, series: [{ name: 'Solde', data: sol }], unit: 'money' }, { type: 'bar', title: 'Revenu par mois', labels: labels, series: [{ name: 'Revenu', data: revs }, { name: 'Dépenses', data: labels.map(function () { return dep; }) }], unit: 'money' }],
        table: { title: 'Année simulée', columns: [col('mois', 'Mois'), col('type', 'Type de mois'), col('revenu', 'Revenu', 'money'), col('resultat', 'Résultat', 'money'), col('solde', 'Solde', 'money')], rows: rows }
      };
    }
  });

  /* 8.7 Trésorerie prévisionnelle */
  T.register({
    id: 'tresorerie', cat: ['budget'], popular: true, name: 'Trésorerie prévisionnelle',
    short: 'Projection jour par jour, semaine par semaine ou mois par mois de vos entrées et sorties.',
    goal: 'Identifier les périodes de tension et le solde minimum estimé.',
    inputs: [MS('solde', 'Solde de départ (fictif)', 350), D('debut', 'Date de départ', '2027-01-01'), I('duree', 'Durée', 3, 'mois', 1, 24), S('pas', 'Affichage', [['jour', 'Par jour'], ['semaine', 'Par semaine'], ['mois', 'Par mois']], 'semaine'), MS('seuil', 'Seuil de tension', 100, { help: 'Un solde sous ce seuil est signalé.' }),
      Rw('flux', 'Entrées et sorties', [h.ct('libelle', 'Libellé'), h.cms('montant', 'Montant (+/−)'), h.cs('freq', 'Fréquence', [['mensuel', 'Mensuel'], ['hebdo', 'Hebdomadaire'], ['unique', 'Unique']], 'mensuel'), h.cn('jour', 'Jour du mois / n° de jour', 1, 1, 731)],
        [{ libelle: 'Salaire', montant: 2100, freq: 'mensuel', jour: 28 }, { libelle: 'Loyer', montant: -780, freq: 'mensuel', jour: 3 }, { libelle: 'Courses', montant: -95, freq: 'hebdo', jour: 6 }, { libelle: 'Énergie', montant: -85, freq: 'mensuel', jour: 10 }, { libelle: 'Téléphone et internet', montant: -45, freq: 'mensuel', jour: 15 }, { libelle: 'Assurance annuelle', montant: -380, freq: 'unique', jour: 20 }])],
    hypotheses: ['Mensuel : le flux tombe ce jour du mois (borné au dernier jour, ex. 31 → 28 février).', 'Hebdomadaire : premier flux au n° de jour indiqué (1 = date de départ), puis tous les 7 jours.', 'Unique : le flux tombe au n° de jour indiqué depuis la date de départ.'],
    formulas: ['Solde du jour = solde de la veille + Σ flux du jour'],
    limits: ['Les dates bancaires réelles (week-ends, jours fériés) ne sont pas simulées.'],
    example: 'Un loyer prélevé le 3 avant un salaire versé le 28 crée une tension en début de mois.',
    compute: function (p) {
      var a = T.parseISO(p.debut), end = T.addMonths(a, p.duree), days = T.daysBetween(a, end), bal = C(p.solde), seuil = C(p.seuil), daily = [], minB = bal, minD = a, tension = 0, ins = 0, outs = 0;
      for (var i = 0; i < days; i++) {
        var dt = T.addDays(a, i), dom = dt.getUTCDate(), dim = T.daysInMonth(dt.getUTCFullYear(), dt.getUTCMonth()), dayFlow = 0, lab = [];
        p.flux.forEach(function (f) { var j = Math.round(f.jour), hit = false; if (f.freq === 'mensuel') hit = Math.min(j, dim) === dom; else if (f.freq === 'hebdo') hit = i + 1 >= j && (i + 1 - j) % 7 === 0; else hit = i + 1 === j; if (hit) { var c = C(f.montant); dayFlow += c; if (c > 0) ins += c; else outs -= c; lab.push(f.libelle); } });
        bal += dayFlow; if (bal < minB) { minB = bal; minD = dt; } if (bal < seuil) tension++;
        daily.push({ dt: dt, flow: dayFlow, bal: bal, lab: lab });
      }
      var groups = [], key = function (x) { if (p.pas === 'jour') return T.toISO(x.dt); if (p.pas === 'mois') return x.dt.getUTCFullYear() + '-' + x.dt.getUTCMonth(); var k = Math.floor(T.daysBetween(a, x.dt) / 7); return 'w' + k; };
      daily.forEach(function (x) { var k = key(x), g = groups[groups.length - 1]; if (!g || g.k !== k) { g = { k: k, from: x.dt, to: x.dt, in: 0, out: 0, end: 0, min: x.bal }; groups.push(g); } g.to = x.dt; if (x.flow > 0) g.in += x.flow; else g.out -= x.flow; g.end = x.bal; g.min = Math.min(g.min, x.bal); });
      var lbl = function (g) { return p.pas === 'mois' ? T.monthLabel(g.from) : (g.from.getUTCDate() + ' ' + T.MOIS[g.from.getUTCMonth()]); };
      return {
        summary: 'Solde minimum estimé : ' + T.fmt(minB) + ' le ' + T.fmtDate(minD) + '.',
        kpis: [km('Solde minimum estimé', minB, { tone: minB < 0 ? 'neg' : 'main' }), kt('Date du solde minimum', T.fmtDate(minD)), km('Solde final', bal, { tone: h.tone(bal) }), kn('Jours sous le seuil de tension', tension), km('Total des entrées', ins), km('Total des sorties', outs)],
        charts: [{ type: 'line', title: 'Solde prévisionnel (' + (p.pas === 'jour' ? 'par jour' : p.pas === 'mois' ? 'fin de mois' : 'fin de semaine') + ')', labels: groups.map(lbl), series: [{ name: 'Solde', data: groups.map(function (g) { return g.end; }) }, { name: 'Seuil de tension', data: groups.map(function () { return seuil; }), dashed: true }], unit: 'money' }],
        table: { title: 'Projection', columns: [col('periode', 'Période'), col('entrees', 'Entrées', 'money'), col('sorties', 'Sorties', 'money'), col('min', 'Solde mini', 'money'), col('fin', 'Solde fin', 'money'), col('etat', 'État')],
          rows: groups.map(function (g) { return { periode: lbl(g) + (p.pas === 'semaine' ? ' → ' + g.to.getUTCDate() + ' ' + T.MOIS[g.to.getUTCMonth()] : ''), entrees: g.in, sorties: g.out, min: g.min, fin: g.end, etat: g.min < 0 ? 'Découvert simulé' : g.min < seuil ? 'Tension' : 'Normal' }; }) },
        steps: ['Période : ' + days + ' jours à partir du ' + T.fmtDate(a), 'Entrées − sorties = ' + T.fmt(ins) + ' − ' + T.fmt(outs) + ' = ' + T.fmt(ins - outs)]
      };
    }
  });

  /* 8.8 Reste à vivre */
  T.register({
    id: 'reste-a-vivre', cat: ['budget', 'famille'], name: 'Reste à vivre',
    short: 'Ce qui reste après les dépenses essentielles, par personne et par jour.',
    goal: 'Distinguer clairement le nécessaire du reste.',
    inputs: [M('revenus', 'Revenus du foyer', 2900), M('fixes', 'Essentiel fixe (logement, énergie, assurances, crédits)', 1350), M('variables', 'Essentiel variable (alimentation, santé, transport)', 720), M('exceptionnelles', 'Essentiel exceptionnel annuel', 900), I('personnes', 'Personnes dans le foyer', 2, '', 1, 15)],
    hypotheses: ['Le mois compte 30,4 jours en moyenne (365,25 ÷ 12).'],
    formulas: ['Reste à vivre = revenus − essentiel fixe − essentiel variable − exceptionnel annuel ÷ 12', 'Par personne = reste ÷ personnes', 'Par jour = reste ÷ 30,4375'],
    limits: ['La définition des dépenses « essentielles » vous appartient : aucun seuil officiel n’est appliqué.'],
    example: '2 900 € − 1 350 € − 720 € − 75 € = 755 € de reste à vivre.',
    compute: function (p) {
      var exc = R(C(p.exceptionnelles) / 12), r = C(p.revenus) - C(p.fixes) - C(p.variables) - exc;
      return { summary: 'Reste à vivre : ' + T.fmt(r) + ' par mois.',
        kpis: [km('Reste à vivre / mois', r, { tone: r < 0 ? 'neg' : 'main' }), km('Par personne', R(r / p.personnes)), km('Par jour (foyer)', R(r / 30.4375)), km('Par jour et par personne', R(r / 30.4375 / p.personnes)), kp('Part des revenus', C(p.revenus) ? r / C(p.revenus) * 100 : 0)],
        charts: [{ type: 'donut', title: 'Où vont les revenus', labels: ['Essentiel fixe', 'Essentiel variable', 'Exceptionnel lissé', 'Reste à vivre'], series: [{ name: 'Montant', data: [C(p.fixes), C(p.variables), exc, Math.max(0, r)] }], unit: 'money' }],
        steps: ['Exceptionnel lissé : ' + T.fmt(C(p.exceptionnelles)) + ' ÷ 12 = ' + T.fmt(exc), 'Reste : ' + T.fmt(C(p.revenus)) + ' − ' + T.fmt(C(p.fixes)) + ' − ' + T.fmt(C(p.variables)) + ' − ' + T.fmt(exc) + ' = ' + T.fmt(r)] };
    }
  });

  /* 8.9 Comparateur de budgets */
  T.register({
    id: 'comparateur-budgets', cat: ['budget', 'scenarios'], name: 'Comparateur de budgets',
    short: 'Deux répartitions côte à côte : l’écart par catégorie et l’impact global.',
    goal: 'Mesurer ce que change une nouvelle répartition avant de l’adopter.',
    inputs: [M('revenu', 'Revenus mensuels', 2500), Rw('cats', 'Catégories', [h.ct('cat', 'Catégorie'), h.cm('a', 'Budget A'), h.cm('b', 'Budget B')],
      [{ cat: 'Logement', a: 850, b: 850 }, { cat: 'Alimentation', a: 450, b: 380 }, { cat: 'Transport', a: 220, b: 160 }, { cat: 'Loisirs', a: 260, b: 180 }, { cat: 'Abonnements', a: 85, b: 45 }, { cat: 'Épargne', a: 200, b: 400 }, { cat: 'Divers', a: 150, b: 150 }])],
    hypotheses: ['Les deux budgets portent sur les mêmes revenus.'],
    formulas: ['Écart = B − A pour chaque catégorie', 'Non affecté = revenus − Σ catégories'],
    limits: ['La comparaison ne dit pas quel budget est « meilleur » : elle montre les différences.'],
    example: 'Réduire alimentation, transport, loisirs et abonnements de 250 € permet de doubler l’épargne.',
    compute: function (p) {
      var rev = C(p.revenu), rows = p.cats.map(function (x) { return { cat: x.cat, a: C(x.a), b: C(x.b), ecart: C(x.b) - C(x.a), ecartAn: (C(x.b) - C(x.a)) * 12 }; }), ta = T.sum(rows, function (r) { return r.a; }), tb = T.sum(rows, function (r) { return r.b; });
      return { summary: 'Le budget B affecte ' + T.fmt(tb - ta) + ' de plus que A par mois.',
        kpis: [km('Non affecté (A)', rev - ta, { tone: h.tone(rev - ta) }), km('Non affecté (B)', rev - tb, { tone: h.tone(rev - tb) }), km('Écart total B − A / mois', tb - ta, { tone: 'main' }), km('Écart sur un an', (tb - ta) * 12)],
        charts: [{ type: 'bar', title: 'A et B par catégorie', labels: rows.map(function (r) { return r.cat; }), series: [{ name: 'Budget A', data: rows.map(function (r) { return r.a; }) }, { name: 'Budget B', data: rows.map(function (r) { return r.b; }) }], unit: 'money' }],
        table: { title: 'Écarts par catégorie', columns: [col('cat', 'Catégorie'), col('a', 'A', 'money'), col('b', 'B', 'money'), col('ecart', 'Écart / mois', 'money'), col('ecartAn', 'Écart / an', 'money')], rows: rows } };
    }
  });

  /* 8.10 Réduction des dépenses */
  T.register({
    id: 'reduction-depenses', cat: ['depenses', 'budget'], popular: true, name: 'Réduction des dépenses',
    short: 'Testez des réductions en euros ou en %, temporaires ou permanentes, et voyez les économies.',
    goal: 'Chiffrer l’effet cumulé de petites économies sur plusieurs périodes.',
    inputs: [Rw('lignes', 'Postes à réduire', [h.ct('poste', 'Poste'), h.cm('montant', 'Montant mensuel actuel'), h.cp('pct', 'Réduction %', 0, { min: 0, max: 100 }), h.cm('eur', 'Réduction €'), h.cn('duree', 'Durée (mois, 0 = permanente)', 0, 0, 120)],
      [{ poste: 'Restaurants', montant: 160, pct: 25, eur: 0, duree: 0 }, { poste: 'Abonnements', montant: 72, pct: 0, eur: 18, duree: 0 }, { poste: 'Courses', montant: 420, pct: 5, eur: 0, duree: 6 }, { poste: 'Carburant', montant: 140, pct: 10, eur: 0, duree: 0 }])],
    hypotheses: ['Réduction totale d’un poste = montant × % + réduction en euros, plafonnée au montant du poste.', 'Une réduction temporaire s’arrête après sa durée.'],
    formulas: ['Économie sur N mois = Σ réduction mensuelle × min(N, durée)'],
    limits: ['Les économies sont théoriques : elles supposent que la dépense ne se reporte pas ailleurs.'],
    example: '25 % de restaurants en moins sur 160 € = 40 € par mois, soit 480 € par an.',
    compute: function (p) {
      var hz = [1, 6, 12, 36], rows = p.lignes.map(function (l) { var m = C(l.montant), red = Math.min(m, R(m * l.pct / 100) + C(l.eur)), d = Math.round(l.duree); var o = { poste: l.poste, actuel: m, reduction: red, nouveau: m - red, type: d > 0 ? d + ' mois' : 'Permanente' }; hz.forEach(function (n) { o['h' + n] = red * (d > 0 ? Math.min(n, d) : n); }); return o; });
      var tot = function (k) { return T.sum(rows, function (r) { return r[k]; }); };
      var lab = [], cum = []; for (var n = 1; n <= 36; n++) { lab.push('M' + n); cum.push(T.sum(rows, function (r) { var d = r.type === 'Permanente' ? n : Math.min(n, parseInt(r.type, 10)); return r.reduction * d; })); }
      return { summary: 'Économie de ' + T.fmt(tot('h12')) + ' sur 12 mois.',
        kpis: [km('Économie le 1er mois', tot('h1'), { tone: 'main' }), km('Sur 6 mois', tot('h6')), km('Sur 12 mois', tot('h12')), km('Sur 36 mois', tot('h36')), km('Nouveau total mensuel', tot('nouveau'))],
        charts: [{ type: 'line', title: 'Économies cumulées sur 36 mois', labels: lab, series: [{ name: 'Économies cumulées', data: cum }], unit: 'money' }],
        table: { title: 'Par poste', columns: [col('poste', 'Poste'), col('actuel', 'Actuel', 'money'), col('reduction', 'Réduction / mois', 'money'), col('nouveau', 'Nouveau', 'money'), col('type', 'Durée'), col('h12', 'Sur 12 mois', 'money'), col('h36', 'Sur 36 mois', 'money')], rows: rows } };
    }
  });

  /* 9.1 Évolution de revenus */
  T.register({
    id: 'evolution-revenus', cat: ['revenus'], name: 'Évolution de revenus',
    short: 'Hausse annuelle, revenu complémentaire et interruption temporaire sur plusieurs années.',
    goal: 'Projeter vos revenus selon vos propres hypothèses.',
    inputs: [M('revenu', 'Revenu mensuel actuel', 2000), PS('hausse', 'Évolution annuelle', 2, { help: 'Appliquée chaque 12 mois. Valeur négative = baisse.' }), M('complement', 'Revenu complémentaire mensuel', 150), I('debutComp', 'Complément à partir du mois', 4, '', 1, 240), I('interDebut', 'Interruption à partir du mois (0 = aucune)', 0, '', 0, 240), I('interDuree', 'Durée de l’interruption', 0, 'mois', 0, 60), P('interTaux', 'Revenu conservé pendant l’interruption', 0), I('annees', 'Horizon', 5, 'ans', 1, 30)],
    hypotheses: ['La hausse s’applique au revenu principal au début de chaque nouvelle année (mois 13, 25…).', 'Pendant l’interruption, seule la part conservée du revenu principal est perçue ; le complément continue.'],
    formulas: ['Revenu principal année k = revenu × (1 + hausse)^(k−1)', 'Revenu du mois = principal (× part conservée si interruption) + complément (si actif)'],
    limits: ['Les montants sont nets et saisis par vous ; aucune règle d’indemnisation officielle n’est appliquée.'],
    example: '+2 % par an sur 2 000 € donne 2 164,86 € au début de la 5e année.',
    compute: function (p) {
      var n = p.annees * 12, lab = [], s = [], tot = 0, rows = [];
      for (var m = 1; m <= n; m++) { var y = Math.floor((m - 1) / 12); var main = R(C(p.revenu) * Math.pow(1 + p.hausse / 100, y)); var inter = p.interDebut > 0 && m >= p.interDebut && m < p.interDebut + p.interDuree; if (inter) main = R(main * p.interTaux / 100); var comp = m >= p.debutComp ? C(p.complement) : 0; var v = main + comp; tot += v; lab.push('M' + m); s.push(v); if (m % 12 === 0) rows.push({ annee: 'Année ' + (m / 12), total: T.sum(s.slice(m - 12, m)), moyen: R(T.sum(s.slice(m - 12, m)) / 12) }); }
      return { summary: 'Total perçu sur ' + p.annees + ' ans : ' + T.fmt(tot) + '.',
        kpis: [km('Total sur la période', tot, { tone: 'main' }), km('Revenu du dernier mois', s[s.length - 1]), km('Moyenne mensuelle', R(tot / n)), km('Revenu de la 1re année', rows[0] ? rows[0].total : 0)],
        charts: [{ type: 'line', title: 'Revenu mensuel', labels: lab, series: [{ name: 'Revenu', data: s }], unit: 'money' }],
        table: { title: 'Par année', columns: [col('annee', 'Année'), col('total', 'Total', 'money'), col('moyen', 'Moyenne / mois', 'money')], rows: rows } };
    }
  });

  /* 9.2 Plusieurs sources de revenus */
  T.register({
    id: 'sources-revenus', cat: ['revenus'], name: 'Plusieurs sources de revenus',
    short: 'Additionnez des revenus de fréquences différentes et voyez leur part.',
    goal: 'Obtenir un équivalent mensuel fiable de revenus hétérogènes.',
    inputs: [Rw('sources', 'Sources', [h.ct('nom', 'Source'), h.cm('montant', 'Montant'), h.cs('freq', 'Fréquence', FO.concat([['ponctuel', 'Ponctuel (1 fois)']]), 'mensuel')],
      [{ nom: 'Salaire', montant: 1850, freq: 'mensuel' }, { nom: 'Cours particuliers', montant: 60, freq: 'hebdo' }, { nom: 'Prime', montant: 900, freq: 'annuel' }, { nom: 'Location ponctuelle', montant: 300, freq: 'ponctuel' }])],
    hypotheses: ['Équivalent mensuel = montant × occurrences par an ÷ 12 (hebdomadaire : 52 par an).', 'Un revenu ponctuel compte une fois dans l’année.'],
    formulas: ['Total annuel = Σ montant × occurrences', 'Équivalent mensuel = total annuel ÷ 12'],
    limits: ['Les montants sont supposés nets.'],
    example: '60 € par semaine = 3 120 € par an, soit 260 € par mois.',
    compute: function (p) {
      var rows = p.sources.map(function (s) { var c = C(s.montant), an = s.freq === 'ponctuel' ? c : T.perYear(c, s.freq); return { nom: s.nom, freq: s.freq, montant: c, annuel: an, mensuel: R(an / 12) }; }), an = T.sum(rows, function (r) { return r.annuel; });
      rows.forEach(function (r) { r.part = an ? r.annuel / an * 100 : 0; });
      return { summary: 'Équivalent mensuel : ' + T.fmt(R(an / 12)) + '.',
        kpis: [km('Équivalent mensuel', R(an / 12), { tone: 'main' }), km('Total annuel', an), kn('Nombre de sources', rows.length), kt('Source principale', rows.length ? rows.slice().sort(function (a, b) { return b.annuel - a.annuel; })[0].nom : '—')],
        charts: [{ type: 'donut', title: 'Répartition annuelle', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Annuel', data: rows.map(function (r) { return r.annuel; }) }], unit: 'money' }],
        table: { title: 'Sources', columns: [col('nom', 'Source'), col('freq', 'Fréquence'), col('montant', 'Montant', 'money'), col('annuel', 'Annuel', 'money'), col('mensuel', 'Équiv. mensuel', 'money'), col('part', 'Part', 'pct')], rows: rows } };
    }
  });

  /* 9.3 Changement de situation */
  T.register({
    id: 'changement-situation', cat: ['revenus', 'imprevus'], name: 'Changement de situation',
    short: 'Changement d’emploi, période sans revenu, reprise, temps partiel : l’effet sur votre épargne.',
    goal: 'Vérifier si votre réserve permet de traverser une transition.',
    inputs: [M('actuel', 'Revenu actuel', 2200), I('changement', 'Changement au mois', 3, '', 1, 60), I('sansRevenu', 'Mois de transition', 2, 'mois', 0, 36), M('transition', 'Revenu pendant la transition', 600), M('nouveau', 'Nouveau revenu ensuite', 2450), M('depenses', 'Dépenses mensuelles', 1800), M('epargne', 'Épargne disponible', 3000), I('horizon', 'Horizon', 18, 'mois', 3, 60)],
    hypotheses: ['Avant le changement : revenu actuel. Pendant la transition : revenu de transition. Ensuite : nouveau revenu.'],
    formulas: ['Épargne fin de mois = épargne précédente + revenu du mois − dépenses'],
    limits: ['Les dépenses sont supposées constantes pendant la transition.'],
    example: 'Deux mois à 600 € avec 1 800 € de dépenses consomment 2 400 € d’épargne.',
    compute: function (p) {
      var bal = C(p.epargne), lab = [], s = [], minB = bal, rows = [];
      for (var m = 1; m <= p.horizon; m++) { var ph = m < p.changement ? 'Avant' : (m < p.changement + p.sansRevenu ? 'Transition' : 'Après'); var rv = C(ph === 'Avant' ? p.actuel : ph === 'Transition' ? p.transition : p.nouveau); bal += rv - C(p.depenses); minB = Math.min(minB, bal); lab.push('M' + m); s.push(bal); rows.push({ mois: 'M' + m, phase: ph, revenu: rv, resultat: rv - C(p.depenses), epargne: bal }); }
      var w = minB < 0 ? ['L’épargne devient négative pendant la transition : il manquerait ' + T.fmt(-minB) + '.'] : [];
      return { summary: 'Épargne la plus basse : ' + T.fmt(minB) + ' ; en fin d’horizon : ' + T.fmt(bal) + '.',
        kpis: [km('Épargne la plus basse', minB, { tone: minB < 0 ? 'neg' : 'main' }), km('Épargne en fin d’horizon', bal, { tone: h.tone(bal - C(p.epargne)) }), km('Coût de la transition', (C(p.actuel) - C(p.transition)) * p.sansRevenu), km('Écart mensuel après', C(p.nouveau) - C(p.actuel), { tone: h.tone(C(p.nouveau) - C(p.actuel)) })],
        charts: [{ type: 'line', title: 'Épargne disponible', labels: lab, series: [{ name: 'Épargne', data: s }], unit: 'money' }],
        table: { title: 'Mois par mois', columns: [col('mois', 'Mois'), col('phase', 'Phase'), col('revenu', 'Revenu', 'money'), col('resultat', 'Résultat', 'money'), col('epargne', 'Épargne', 'money')], rows: rows }, warnings: w };
    }
  });

  /* 9.4 Revenu disponible */
  T.register({
    id: 'revenu-disponible', cat: ['revenus', 'impots'], name: 'Du brut au disponible',
    short: 'Passez du brut au net puis au disponible avec des taux que vous saisissez vous-même.',
    goal: 'Comprendre les étapes entre revenu brut, net et réellement disponible.',
    inputs: [M('brut', 'Revenu brut mensuel', 2800), P('cotisations', 'Taux de cotisations (saisi)', 22, { help: 'Hypothèse à saisir : ce simulateur n’applique aucun taux officiel.' }), P('pas', 'Taux de prélèvement à la source (saisi)', 4.5), M('engagees', 'Charges fixes engagées', 1100)],
    hypotheses: ['Les taux sont des hypothèses fournies par vous et appliqués tels quels.'],
    formulas: ['Net avant impôt = brut × (1 − cotisations)', 'Net après impôt = net avant impôt × (1 − taux de prélèvement)', 'Disponible = net après impôt − charges fixes'],
    limits: ['Les vrais calculs de cotisations dépendent du statut, de la convention et de plafonds : utilisez votre bulletin de paie pour un montant exact.'],
    example: 'Avec 22 % de cotisations saisies, 2 800 € brut donnent 2 184 € net avant impôt.',
    compute: function (p) {
      var b = C(p.brut), net = R(b * (1 - p.cotisations / 100)), apres = R(net * (1 - p.pas / 100)), disp = apres - C(p.engagees);
      return { summary: 'Disponible après charges fixes : ' + T.fmt(disp) + '.',
        kpis: [km('Disponible', disp, { tone: disp < 0 ? 'neg' : 'main' }), km('Net avant impôt', net), km('Net après impôt', apres), kp('Part du brut réellement disponible', b ? disp / b * 100 : 0)],
        charts: [{ type: 'bar', title: 'Du brut au disponible', labels: ['Brut', 'Net avant impôt', 'Net après impôt', 'Disponible'], series: [{ name: 'Montant', data: [b, net, apres, disp] }], unit: 'money' }],
        steps: ['Net avant impôt : ' + T.fmt(b) + ' × (1 − ' + T.fmtPct(p.cotisations) + ') = ' + T.fmt(net), 'Net après impôt : ' + T.fmt(net) + ' × (1 − ' + T.fmtPct(p.pas) + ') = ' + T.fmt(apres), 'Disponible : ' + T.fmt(apres) + ' − ' + T.fmt(C(p.engagees)) + ' = ' + T.fmt(disp)] };
    }
  });

  /* 9.5 / 20.3 Calendrier des revenus et retard de paiement */
  T.register({
    id: 'calendrier-revenus', cat: ['revenus', 'imprevus'], name: 'Calendrier des revenus et retard de paiement',
    short: 'Décalez la date d’un revenu et observez l’effet sur le solde au fil du mois.',
    goal: 'Mesurer le risque d’un paiement en retard sur votre trésorerie.',
    inputs: [MS('solde', 'Solde en début de mois', 250), I('annee', 'Année', 2027, '', 2000, 2100), S('mois', 'Mois', T.MOIS_LONG.map(function (m, i) { return [String(i), m]; }), '0'), M('revenu', 'Revenu attendu', 1900), I('jour', 'Jour de versement prévu', 1, '', 1, 31), I('retard', 'Retard simulé', 10, 'jours', 0, 60),
      Rw('sorties', 'Sorties du mois', [h.ct('libelle', 'Libellé'), h.cm('montant', 'Montant'), h.cn('jour', 'Jour', 1, 1, 31)], [{ libelle: 'Loyer', montant: 720, jour: 5 }, { libelle: 'Crédit auto', montant: 210, jour: 8 }, { libelle: 'Courses (cumul)', montant: 380, jour: 15 }, { libelle: 'Énergie', montant: 90, jour: 20 }])],
    hypotheses: ['Un jour au-delà de la fin du mois est ramené au dernier jour.', 'Un retard qui fait sortir le revenu du mois le retire du mois simulé.'],
    formulas: ['Solde du jour = solde de la veille + entrées − sorties du jour'],
    limits: ['Les frais bancaires éventuels d’un découvert ne sont pas simulés.'],
    example: 'Un salaire décalé du 1er au 11 laisse passer le loyer et le crédit avant son arrivée.',
    compute: function (p) {
      var y = p.annee, m0 = Number(p.mois), nd = T.daysInMonth(y, m0);
      function simulate(delay) { var bal = C(p.solde), out = [], min = bal, minDay = 1, jr = Math.min(p.jour, nd) + delay; for (var d = 1; d <= nd; d++) { if (d === jr) bal += C(p.revenu); p.sorties.forEach(function (s) { if (Math.min(Math.round(s.jour), nd) === d) bal -= C(s.montant); }); out.push(bal); if (bal < min) { min = bal; minDay = d; } } return { s: out, min: min, minDay: minDay, recu: jr <= nd }; }
      var a = simulate(0), b = simulate(p.retard), lab = []; for (var d = 1; d <= nd; d++) lab.push(String(d));
      var w = []; if (!b.recu) w.push('Avec ce retard, le revenu n’arrive pas avant la fin du mois.');
      return { summary: 'Avec ' + p.retard + ' jours de retard, le solde minimum passe de ' + T.fmt(a.min) + ' à ' + T.fmt(b.min) + '.',
        kpis: [km('Solde mini sans retard', a.min, { tone: h.tone(a.min) }), km('Solde mini avec retard', b.min, { tone: b.min < 0 ? 'neg' : 'main' }), kt('Jour le plus tendu (retard)', b.minDay + ' ' + T.MOIS_LONG[m0]), km('Écart de solde minimum', b.min - a.min, { tone: h.tone(b.min - a.min) })],
        charts: [{ type: 'line', title: 'Solde jour par jour', labels: lab, series: [{ name: 'Sans retard', data: a.s }, { name: 'Avec retard', data: b.s, dashed: true }], unit: 'money' }],
        table: { title: 'Solde quotidien', columns: [col('jour', 'Jour'), col('a', 'Sans retard', 'money'), col('b', 'Avec retard', 'money')], rows: lab.map(function (l, i) { return { jour: l, a: a.s[i], b: b.s[i] }; }) }, warnings: w };
    }
  });

  /* 14.9 Dépenses récurrentes */
  T.register({
    id: 'depenses-recurrentes', cat: ['depenses'], name: 'Dépenses récurrentes',
    short: 'Ramenez toutes vos dépenses répétées à la semaine, au mois, au trimestre et à l’année.',
    goal: 'Voir le vrai poids des petites dépenses régulières.',
    inputs: [Rw('lignes', 'Dépenses', [h.ct('nom', 'Dépense'), h.cm('montant', 'Montant'), h.cs('freq', 'Fréquence', [['quotidien', 'Quotidienne']].concat(FO), 'mensuel')],
      [{ nom: 'Café en terrasse', montant: 2.2, freq: 'quotidien' }, { nom: 'Marché', montant: 35, freq: 'hebdo' }, { nom: 'Coiffeur', montant: 28, freq: 'trimestriel' }, { nom: 'Cotisation association', montant: 45, freq: 'annuel' }])],
    hypotheses: ['Quotidien : 365 jours ; hebdomadaire : 52 semaines.'],
    formulas: ['Annuel = montant × occurrences par an', 'Hebdomadaire = annuel ÷ 52 ; mensuel = annuel ÷ 12 ; trimestriel = annuel ÷ 4'],
    limits: [],
    example: '2,20 € par jour représentent 803 € par an.',
    compute: function (p) {
      var rows = p.lignes.map(function (l) { var an = T.perYear(C(l.montant), l.freq); return { nom: l.nom, annuel: an, hebdo: R(an / 52), mensuel: R(an / 12), trimestriel: R(an / 4) }; }), an = T.sum(rows, function (r) { return r.annuel; });
      return { summary: 'Ces dépenses représentent ' + T.fmt(an) + ' par an.',
        kpis: [km('Par an', an, { tone: 'main' }), km('Par mois', R(an / 12)), km('Par trimestre', R(an / 4)), km('Par semaine', R(an / 52))],
        charts: [{ type: 'bar', title: 'Coût annuel par dépense', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Annuel', data: rows.map(function (r) { return r.annuel; }) }], unit: 'money' }],
        table: { title: 'Équivalences', columns: [col('nom', 'Dépense'), col('hebdo', 'Semaine', 'money'), col('mensuel', 'Mois', 'money'), col('trimestriel', 'Trimestre', 'money'), col('annuel', 'Année', 'money')], rows: rows } };
    }
  });

  /* 14.7 Abonnements */
  T.register({
    id: 'abonnements', cat: ['abonnements', 'depenses'], popular: true, name: 'Abonnements',
    short: 'Total mensuel et annuel, coût par catégorie, hausses hypothétiques et économies en cas de résiliation.',
    goal: 'Faire le point sur tous les prélèvements récurrents.',
    inputs: [Rw('abos', 'Abonnements (exemples fictifs)', [h.ct('nom', 'Nom'), h.ct('cat', 'Catégorie'), h.cm('montant', 'Prix'), h.cs('freq', 'Fréquence', FO, 'mensuel'), h.cp('hausse', 'Hausse supposée %', 0, { min: 0, max: 100 }), h.cb('resilier', 'À résilier ?')],
      [{ nom: 'Vidéo à la demande', cat: 'Loisirs', montant: 13.49, freq: 'mensuel', hausse: 10, resilier: false }, { nom: 'Musique en ligne', cat: 'Loisirs', montant: 10.99, freq: 'mensuel', hausse: 0, resilier: false }, { nom: 'Box internet', cat: 'Maison', montant: 34.99, freq: 'mensuel', hausse: 5, resilier: false }, { nom: 'Mobile', cat: 'Maison', montant: 12.99, freq: 'mensuel', hausse: 0, resilier: false }, { nom: 'Salle de sport', cat: 'Santé', montant: 29.9, freq: 'mensuel', hausse: 0, resilier: true }, { nom: 'Stockage en ligne', cat: 'Services', montant: 29.99, freq: 'annuel', hausse: 0, resilier: false }])],
    hypotheses: ['Les hausses sont des hypothèses de votre choix, appliquées une fois.'],
    formulas: ['Mensuel = prix × occurrences par an ÷ 12', 'Après hausse = mensuel × (1 + hausse)', 'Économie = Σ mensuel des abonnements à résilier'],
    limits: ['Les noms proposés sont génériques et fictifs.'],
    example: 'Résilier un abonnement de 29,90 € fait économiser 358,80 € par an.',
    compute: function (p) {
      var rows = p.abos.map(function (a) { var m = T.perMonth(C(a.montant), a.freq), after = R(m * (1 + a.hausse / 100)); return { nom: a.nom, cat: a.cat || 'Autre', mensuel: m, annuel: T.perYear(C(a.montant), a.freq), apres: after, resilier: a.resilier ? 'Oui' : 'Non' }; });
      var tm = T.sum(rows, function (r) { return r.mensuel; }), ta = T.sum(rows, function (r) { return r.apres; }), eco = T.sum(rows.filter(function (r) { return r.resilier === 'Oui'; }), function (r) { return r.mensuel; });
      var cats = {}; rows.forEach(function (r) { cats[r.cat] = (cats[r.cat] || 0) + r.mensuel; });
      return { summary: rows.length + ' abonnements pour ' + T.fmt(tm) + ' par mois.',
        kpis: [km('Total mensuel', tm, { tone: 'main' }), km('Total annuel', T.sum(rows, function (r) { return r.annuel; })), km('Mensuel après hausses', ta), km('Économie si résiliations / mois', eco, { tone: 'pos' }), km('Économie sur un an', eco * 12, { tone: 'pos' })],
        charts: [{ type: 'donut', title: 'Coût mensuel par catégorie', labels: Object.keys(cats), series: [{ name: 'Mensuel', data: Object.keys(cats).map(function (k) { return cats[k]; }) }], unit: 'money' }],
        table: { title: 'Abonnements', columns: [col('nom', 'Nom'), col('cat', 'Catégorie'), col('mensuel', 'Mensuel', 'money'), col('annuel', 'Annuel', 'money'), col('apres', 'Après hausse', 'money'), col('resilier', 'À résilier')], rows: rows } };
    }
  });

  /* 14.8 Hausse d'un abonnement */
  T.register({
    id: 'hausse-abonnement', cat: ['abonnements'], name: 'Hausse d’un abonnement',
    short: 'L’effet d’une augmentation en euros ou en pourcentage sur un ou plusieurs années.',
    goal: 'Chiffrer une hausse annoncée avant de décider de garder ou non le service.',
    inputs: [M('prix', 'Prix actuel', 11.99), S('freq', 'Fréquence', FO, 'mensuel'), S('mode', 'Type de hausse', [['pct', 'En pourcentage'], ['eur', 'En euros']], 'pct'), P('pct', 'Hausse en %', 15), M('eur', 'Hausse en €', 2), I('annees', 'Durée de conservation', 3, 'ans', 1, 20)],
    hypotheses: ['La hausse s’applique immédiatement et une seule fois.'],
    formulas: ['Nouveau prix = prix × (1 + %) ou prix + €', 'Surcoût sur N ans = (nouveau − actuel) × occurrences par an × N'],
    limits: [],
    example: '+15 % sur 11,99 € par mois = 1,80 € de plus, soit 64,80 € sur 3 ans.',
    compute: function (p) {
      var c = C(p.prix), n = p.mode === 'pct' ? R(c * (1 + p.pct / 100)) : c + C(p.eur), d = n - c, occ = T.FREQ[p.freq];
      return { summary: 'Le nouveau prix est de ' + T.fmt(n) + ' (' + (d >= 0 ? '+' : '') + T.fmt(d) + ').',
        kpis: [km('Nouveau prix', n, { tone: 'main' }), km('Hausse par échéance', d), kp('Hausse en %', c ? d / c * 100 : 0), km('Surcoût annuel', d * occ), km('Surcoût sur ' + p.annees + ' an(s)', d * occ * p.annees)],
        charts: [{ type: 'bar', title: 'Coût annuel', labels: ['Avant', 'Après'], series: [{ name: 'Par an', data: [c * occ, n * occ] }], unit: 'money' }] };
    }
  });
})(typeof window !== 'undefined' ? window : globalThis);

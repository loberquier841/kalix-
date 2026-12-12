/* Catalogue 3/4 — Transport, achats, famille, études, voyages, énergie, inflation. */
(function (G) {
  'use strict';
  var T = G.KALIX, h = T.h, C = T.C, R = T.roundHalfAway;
  var M = h.M, MS = h.MS, P = h.P, PS = h.PS, I = h.I, N = h.N, S = h.S, B = h.B, Rw = h.R, km = h.km, kp = h.kp, kt = h.kt, kmo = h.kmo, kn = h.kn, col = h.col;
  var PRICE_NOTE = 'Les prix et tarifs sont des hypothèses à saisir : ils ne représentent pas des tarifs actuels.';

  /* 13.1 / 13.2 Coût d'une voiture */
  T.register({
    id: 'cout-voiture', cat: ['transport'], popular: true, name: 'Coût réel d’une voiture',
    short: 'Achat, revente, carburant, assurance, entretien, stationnement, péages : coût annuel, mensuel et au kilomètre.',
    goal: 'Connaître le coût complet d’un véhicule, pas seulement son prix.',
    inputs: [M('achat', 'Prix d’achat', 14000), M('revente', 'Valeur de revente estimée', 6000), I('annees', 'Durée de détention', 6, 'ans', 1, 25), M('interets', 'Intérêts de financement (total, si crédit)', 0), N('km', 'Kilomètres par an', 12000, 'km', 0, 200000, 500), N('conso', 'Consommation', 6, 'L ou kWh /100 km', 0, 50, 0.1), N('prixEnergie', 'Prix du litre ou du kWh (hypothèse)', 1.85, '€', 0, 10, 0.01), M('assurance', 'Assurance annuelle', 650), M('entretien', 'Entretien annuel', 450), M('reparations', 'Réparations annuelles provisionnées', 200), M('stationnement', 'Stationnement mensuel', 30), M('peages', 'Péages annuels', 120), M('frais', 'Autres frais annuels (contrôle, carte grise lissée…)', 60)],
    hypotheses: ['La perte de valeur est répartie uniformément sur la durée.', PRICE_NOTE], formulas: ['Énergie annuelle = km × conso ÷ 100 × prix', 'Coût annuel = (achat − revente + intérêts) ÷ années + énergie + assurance + entretien + réparations + stationnement × 12 + péages + frais', 'Coût au km = coût annuel ÷ km'], limits: ['Les amendes, accidents et franchises ne sont pas inclus.'],
    example: '12 000 km à 6 L/100 et 1,85 € le litre = 1 332 € de carburant par an.',
    compute: function (p) {
      var dep = R((C(p.achat) - C(p.revente) + C(p.interets)) / p.annees), en = R(p.km * p.conso / 100 * C(p.prixEnergie));
      var it = [['Perte de valeur et financement', dep], ['Énergie', en], ['Assurance', C(p.assurance)], ['Entretien', C(p.entretien)], ['Réparations', C(p.reparations)], ['Stationnement', C(p.stationnement) * 12], ['Péages', C(p.peages)], ['Autres frais', C(p.frais)]], an = T.sum(it, function (x) { return x[1]; });
      return { summary: 'Coût réel : ' + T.fmt(R(an / 12)) + ' par mois, ' + (p.km ? T.fmt(R(an / p.km)) + ' par km.' : ''),
        kpis: [km('Coût mensuel', R(an / 12), { tone: 'main' }), km('Coût annuel', an), km('Coût au kilomètre', p.km ? R(an / p.km) : NaN, { allowInfinite: true }), km('Coût total sur la durée', an * p.annees)],
        charts: [{ type: 'donut', title: 'Composition du coût annuel', labels: it.map(function (x) { return x[0]; }), series: [{ name: 'Annuel', data: it.map(function (x) { return x[1]; }) }], unit: 'money' }],
        table: { title: 'Détail annuel', columns: [col('poste', 'Poste'), col('an', 'Par an', 'money'), col('mois', 'Par mois', 'money')], rows: it.map(function (x) { return { poste: x[0], an: x[1], mois: R(x[1] / 12) }; }) } };
    }
  });

  /* 13.3 / 13.5 Comparaison de véhicules (neuf / occasion) */
  T.register({
    id: 'comparaison-vehicules', cat: ['transport', 'achats'], name: 'Comparer des véhicules (neuf, occasion…)',
    short: 'Plusieurs véhicules, mêmes kilomètres et même durée : le coût total estimé de chacun.',
    goal: 'Comparer sur le coût total plutôt que sur le prix affiché.',
    inputs: [N('km', 'Kilomètres par an', 12000, 'km', 0, 200000, 500), I('annees', 'Durée d’utilisation', 5, 'ans', 1, 25),
      Rw('vehicules', 'Véhicules (fictifs)', [h.ct('nom', 'Véhicule'), h.cm('prix', 'Prix'), h.cm('revente', 'Revente estimée'), h.cn('conso', 'Conso /100 km', 6, 0, 50), h.cn('energie', 'Prix énergie (€)', 1.85, 0, 10), h.cm('entretien', 'Entretien / an'), h.cm('assurance', 'Assurance / an')],
        [{ nom: 'Neuf', prix: 24000, revente: 12500, conso: 5.2, energie: 1.85, entretien: 300, assurance: 720 }, { nom: 'Occasion 4 ans', prix: 13500, revente: 7000, conso: 5.8, energie: 1.85, entretien: 550, assurance: 600 }, { nom: 'Électrique', prix: 28000, revente: 13000, conso: 16, energie: 0.25, entretien: 220, assurance: 760 }])],
    hypotheses: [PRICE_NOTE, 'La consommation peut être en litres ou en kWh, avec le prix unitaire correspondant.'], formulas: ['Coût total = prix − revente + années × (km × conso ÷ 100 × prix énergie + entretien + assurance)'], limits: ['Aides éventuelles non intégrées : déduisez-les du prix si elles sont confirmées.'],
    example: 'Un prix plus élevé peut être compensé par une consommation et un entretien plus faibles.',
    compute: function (p) {
      var rows = p.vehicules.map(function (v) { var en = R(p.km * v.conso / 100 * C(v.energie)), an = en + C(v.entretien) + C(v.assurance), tot = C(v.prix) - C(v.revente) + an * p.annees; return { nom: v.nom, perte: C(v.prix) - C(v.revente), energie: en * p.annees, usage: (C(v.entretien) + C(v.assurance)) * p.annees, total: tot, mois: R(tot / (p.annees * 12)), km: p.km ? R(tot / (p.km * p.annees)) : 0 }; });
      var best = rows.slice().sort(function (a, b) { return a.total - b.total; })[0];
      return { summary: best ? 'Coût total le plus bas : ' + best.nom + ' (' + T.fmt0(best.total) + ').' : '',
        kpis: rows.map(function (r) { return km(r.nom, r.total, { tone: r === best ? 'main' : '', hint: T.fmt(r.mois) + ' / mois' }); }),
        charts: [{ type: 'bar', stacked: true, title: 'Coût total sur la durée', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Perte de valeur', data: rows.map(function (r) { return r.perte; }) }, { name: 'Énergie', data: rows.map(function (r) { return r.energie; }) }, { name: 'Entretien et assurance', data: rows.map(function (r) { return r.usage; }) }], unit: 'money' }],
        table: { title: 'Comparaison', columns: [col('nom', 'Véhicule'), col('perte', 'Perte de valeur', 'money'), col('energie', 'Énergie', 'money'), col('usage', 'Entretien + assurance', 'money'), col('total', 'Total', 'money'), col('mois', 'Par mois', 'money'), col('km', 'Par km', 'money')], rows: rows } };
    }
  });

  /* 13.4 Voiture ou transports en commun */
  T.register({
    id: 'voiture-ou-transports', cat: ['transport', 'scenarios'], name: 'Voiture ou transports en commun',
    short: 'Le coût cumulé des deux options sur une période définie.',
    goal: 'Comparer deux modes de vie sur la durée.',
    inputs: [M('voitureAn', 'Coût annuel complet de la voiture', 4200, { help: 'Vous pouvez reprendre le résultat du simulateur « Coût réel d’une voiture ».' }), M('abonnement', 'Abonnement transports mensuel (hypothèse)', 75), M('locations', 'Locations / taxis occasionnels par an', 600), M('velo', 'Vélo et entretien par an', 150), I('annees', 'Période', 5, 'ans', 1, 30)],
    hypotheses: [PRICE_NOTE], formulas: ['Coût sans voiture / an = abonnement × 12 + locations + vélo'], limits: ['Le temps de trajet et le confort ne sont pas chiffrés.'],
    example: '4 200 € par an contre 1 650 € sans voiture : 2 550 € d’écart annuel.',
    compute: function (p) {
      var a = C(p.voitureAn), b = C(p.abonnement) * 12 + C(p.locations) + C(p.velo), lab = [], sa = [], sb = [];
      for (var y = 1; y <= p.annees; y++) { lab.push('An ' + y); sa.push(a * y); sb.push(b * y); }
      return { summary: 'Écart sur ' + p.annees + ' ans : ' + T.fmt0((a - b) * p.annees) + '.',
        kpis: [km('Voiture / an', a), km('Sans voiture / an', b), km('Écart annuel', a - b, { tone: 'main' }), km('Écart sur la période', (a - b) * p.annees)],
        charts: [{ type: 'line', title: 'Coût cumulé', labels: lab, series: [{ name: 'Voiture', data: sa }, { name: 'Sans voiture', data: sb }], unit: 'money' }] };
    }
  });

  /* 13.7 Mobilité multimodale */
  T.register({
    id: 'mobilite-multimodale', cat: ['transport'], name: 'Mobilité multimodale',
    short: 'Combinez transports en commun, vélo, voiture, marche et covoiturage selon les jours.',
    goal: 'Chiffrer une combinaison de modes de déplacement.',
    inputs: [I('semaines', 'Semaines travaillées par an', 45, '', 1, 52),
      Rw('modes', 'Modes utilisés', [h.ct('mode', 'Mode'), h.cn('jours', 'Jours / semaine', 0, 0, 7), h.cm('trajet', 'Coût aller-retour (hypothèse)'), h.cm('fixe', 'Coût fixe mensuel')],
        [{ mode: 'Transports en commun', jours: 2, trajet: 0, fixe: 75 }, { mode: 'Vélo', jours: 2, trajet: 0, fixe: 8 }, { mode: 'Covoiturage', jours: 1, trajet: 6, fixe: 0 }, { mode: 'Marche', jours: 0, trajet: 0, fixe: 0 }])],
    hypotheses: ['Les coûts fixes mensuels sont payés 12 mois par an.', PRICE_NOTE], formulas: ['Coût annuel d’un mode = jours × semaines × coût du trajet + fixe × 12'], limits: [],
    example: '1 jour de covoiturage à 6 € pendant 45 semaines = 270 € par an.',
    compute: function (p) {
      var rows = p.modes.map(function (m) { var an = Math.round(m.jours) * p.semaines * C(m.trajet) + C(m.fixe) * 12; return { mode: m.mode, jours: Math.round(m.jours), annuel: an, mensuel: R(an / 12) }; }), tot = T.sum(rows, function (r) { return r.annuel; }), j = T.sum(rows, function (r) { return r.jours; });
      return { summary: 'Coût annuel de la combinaison : ' + T.fmt(tot) + '.',
        kpis: [km('Coût annuel', tot, { tone: 'main' }), km('Coût mensuel', R(tot / 12)), km('Par jour de déplacement', j ? R(tot / (j * p.semaines)) : 0), kn('Jours par semaine', j)],
        charts: [{ type: 'donut', title: 'Répartition', labels: rows.map(function (r) { return r.mode; }), series: [{ name: 'Annuel', data: rows.map(function (r) { return r.annuel; }) }], unit: 'money' }],
        table: { title: 'Par mode', columns: [col('mode', 'Mode'), col('jours', 'Jours / sem.', 'num'), col('mensuel', 'Mensuel', 'money'), col('annuel', 'Annuel', 'money')], rows: rows }, warnings: j > 7 ? ['Plus de 7 jours par semaine saisis au total.'] : [] };
    }
  });

  /* 14.1 Achat important */
  T.register({
    id: 'achat-important', cat: ['achats'], name: 'Achat important',
    short: 'Prix, frais annexes, entretien, financement et durée d’utilisation : coût réel et effet sur le budget.',
    goal: 'Vérifier qu’un achat important reste soutenable.',
    inputs: [M('prix', 'Prix', 1800), M('annexes', 'Dépenses annexes (livraison, accessoires…)', 120), M('budget', 'Budget disponible', 1200), I('duree', 'Durée d’utilisation prévue', 4, 'ans', 1, 30), M('entretien', 'Entretien annuel', 40), P('taux', 'Taux si financement de la différence', 6, { max: 25 }), I('mois', 'Durée du financement', 12, 'mois', 1, 120)],
    hypotheses: ['Si le budget ne suffit pas, la différence est financée au taux et sur la durée indiqués.', 'Crédit pédagogique à échéances constantes.'], formulas: ['Coût réel = prix + annexes + entretien × durée + intérêts éventuels', 'Coût par mois d’usage = coût réel ÷ (durée × 12)'], limits: [],
    example: 'Un achat de 1 800 € utilisé 4 ans coûte environ 43 € par mois d’usage.',
    compute: function (p) {
      var tot = C(p.prix) + C(p.annexes), fin = Math.max(0, tot - C(p.budget)), a = fin > 0 ? T.amortize({ principalC: fin, annualPct: p.taux, n: p.mois }) : { totalInterest: 0, firstPayment: 0 }, reel = tot + C(p.entretien) * p.duree + a.totalInterest;
      return { summary: 'Coût réel sur ' + p.duree + ' ans : ' + T.fmt(reel) + '.',
        kpis: [km('Coût réel total', reel, { tone: 'main' }), km('Par mois d’usage', R(reel / (p.duree * 12))), km('Montant à financer', fin), km('Mensualité', a.firstPayment), km('Intérêts', a.totalInterest), km('Budget restant', Math.max(0, C(p.budget) - tot))],
        charts: [{ type: 'donut', title: 'Composition du coût réel', labels: ['Prix', 'Annexes', 'Entretien', 'Intérêts'], series: [{ name: 'Montant', data: [C(p.prix), C(p.annexes), C(p.entretien) * p.duree, a.totalInterest] }], unit: 'money' }] };
    }
  });

  /* 14.2 / 14.3 Comptant, crédit ou épargne préalable */
  T.register({
    id: 'comptant-credit-epargne', cat: ['achats', 'credit', 'scenarios'], popular: true, name: 'Comptant, crédit ou épargner d’abord',
    short: 'Trois façons de financer le même achat : coût, délai et effet sur votre épargne.',
    goal: 'Comparer acheter tout de suite à crédit et attendre d’avoir épargné.',
    inputs: [M('prix', 'Prix de l’achat', 3000), M('epargne', 'Épargne actuelle', 3500), M('capacite', 'Capacité d’épargne mensuelle', 250), P('taux', 'Taux du crédit (hypothèse)', 6.5, { max: 25 }), I('duree', 'Durée du crédit', 12, 'mois', 1, 120), P('rendement', 'Rendement de l’épargne (hypothèse)', 2, { max: 15 })],
    hypotheses: ['Comptant : l’épargne baisse du prix immédiatement.', 'Crédit : l’épargne reste placée, la mensualité est prise sur la capacité d’épargne.', 'Épargner d’abord : achat quand une épargne dédiée atteint le prix (l’épargne actuelle n’est pas utilisée).'], formulas: ['Coût du crédit = Σ intérêts', 'Délai d’attente = mois pour atteindre le prix avec la capacité d’épargne'], limits: ['Pédagogique : ne tient pas compte d’une éventuelle hausse de prix pendant l’attente.'],
    example: 'Payer comptant évite les intérêts mais réduit la réserve disponible.',
    compute: function (p) {
      var pr = C(p.prix), a = T.amortize({ principalC: pr, annualPct: p.taux, n: p.duree }), wait = T.monthsToTarget(0, C(p.capacite), p.rendement, pr), hz = Math.max(p.duree, wait || 0, 12);
      var g0 = T.grow({ startC: C(p.epargne) - pr, monthlyC: C(p.capacite), annualPct: p.rendement, months: hz });
      var g1 = T.grow({ startC: C(p.epargne), monthlyC: function (m) { return C(p.capacite) - (m <= a.periods ? a.rows[m - 1].payment : 0); }, annualPct: p.rendement, months: hz });
      var lab = g0.rows.map(function (r) { return 'M' + r.m; });
      var w = C(p.epargne) < pr ? ['L’épargne actuelle ne permet pas de payer comptant (manque ' + T.fmt(pr - C(p.epargne)) + ').'] : [];
      if (a.firstPayment > C(p.capacite)) w.push('La mensualité dépasse la capacité d’épargne : l’épargne diminue chaque mois.');
      return { summary: 'Crédit : ' + T.fmt(a.totalInterest) + ' d’intérêts. Épargner d’abord : ' + T.fmtMonths(wait) + ' d’attente.',
        kpis: [km('Épargne restante si comptant', C(p.epargne) - pr, { tone: h.tone(C(p.epargne) - pr) }), km('Mensualité du crédit', a.firstPayment), km('Coût du crédit', a.totalInterest, { tone: 'main' }), kmo('Attente si épargne préalable', wait), km('Écart d’épargne à ' + hz + ' mois (crédit − comptant)', g1.final - g0.final)],
        charts: [{ type: 'line', title: 'Épargne totale selon l’option', labels: lab, series: [{ name: 'Comptant', data: g0.rows.map(function (r) { return r.balance; }) }, { name: 'Crédit', data: g1.rows.map(function (r) { return r.balance; }) }], unit: 'money' }], warnings: w };
    }
  });

  /* 14.4 / 14.5 / 13.6 Neuf, occasion, réparer ou remplacer */
  T.register({
    id: 'reparer-ou-remplacer', cat: ['achats', 'transport'], name: 'Réparer, remplacer, neuf ou occasion',
    short: 'Comparez plusieurs options sur leur coût par année d’utilisation.',
    goal: 'Mettre une réparation, un achat d’occasion et un achat neuf sur la même échelle.',
    inputs: [Rw('options', 'Options', [h.ct('nom', 'Option'), h.cm('cout', 'Coût immédiat'), h.cn('duree', 'Années d’usage attendues', 1, 0.1, 50), h.cm('entretien', 'Entretien / an'), h.cm('revente', 'Valeur résiduelle')],
      [{ nom: 'Réparer l’actuel', cout: 280, duree: 2, entretien: 60, revente: 0 }, { nom: 'Occasion', cout: 450, duree: 4, entretien: 40, revente: 50 }, { nom: 'Neuf', cout: 900, duree: 8, entretien: 20, revente: 100 }])],
    hypotheses: ['Les durées d’usage sont vos estimations.'], formulas: ['Coût annuel équivalent = (coût immédiat − valeur résiduelle) ÷ durée + entretien annuel'], limits: ['Ne prend pas en compte l’actualisation ni le risque de panne.'],
    example: 'Réparer pour 280 € et 2 ans revient à 200 € par an, contre 130 € pour le neuf sur 8 ans.',
    compute: function (p) {
      var rows = p.options.map(function (o) { var an = R((C(o.cout) - C(o.revente)) / o.duree) + C(o.entretien); return { nom: o.nom, cout: C(o.cout), duree: o.duree, annuel: an, mensuel: R(an / 12) }; }), best = rows.slice().sort(function (a, b) { return a.annuel - b.annuel; })[0];
      return { summary: best ? 'Coût annuel le plus bas : ' + best.nom + ' (' + T.fmt(best.annuel) + ').' : '',
        kpis: rows.map(function (r) { return km(r.nom + ' / an', r.annuel, { tone: r === best ? 'main' : '' }); }),
        charts: [{ type: 'bar', title: 'Coût annuel équivalent', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Par an', data: rows.map(function (r) { return r.annuel; }) }], unit: 'money' }],
        table: { title: 'Comparaison', columns: [col('nom', 'Option'), col('cout', 'Coût immédiat', 'money'), col('duree', 'Années', 'num'), col('annuel', 'Par an', 'money'), col('mensuel', 'Par mois', 'money')], rows: rows } };
    }
  });

  /* 14.6 Coût réel de possession */
  T.register({
    id: 'cout-possession', cat: ['achats'], name: 'Coût réel de possession',
    short: 'Achat, consommation, entretien, réparations, accessoires et revente : coût par an, par mois, par jour.',
    goal: 'Ramener un objet à son coût quotidien réel.',
    inputs: [M('achat', 'Prix d’achat', 1100), M('conso', 'Consommation annuelle (énergie, consommables)', 35), M('entretien', 'Entretien annuel', 20), M('reparations', 'Réparations sur toute la durée', 120), M('accessoires', 'Accessoires', 90), N('annees', 'Durée d’utilisation', 4, 'ans', 0.5, 50, 0.5), M('revente', 'Revente hypothétique', 150)],
    hypotheses: ['Durée d’utilisation et valeur de revente sont vos estimations ; coûts annuels constants.'], formulas: ['Coût total = achat + accessoires + réparations − revente + (consommation + entretien) × années', 'Par jour = coût total ÷ (années × 365)'], limits: [],
    example: 'Un téléphone à 1 100 € gardé 4 ans coûte environ 0,88 € par jour.',
    compute: function (p) {
      var tot = C(p.achat) + C(p.accessoires) + C(p.reparations) - C(p.revente) + R((C(p.conso) + C(p.entretien)) * p.annees);
      return { summary: 'Coût réel : ' + T.fmt(R(tot / (p.annees * 365))) + ' par jour.',
        kpis: [km('Coût total', tot, { tone: 'main' }), km('Par an', R(tot / p.annees)), km('Par mois', R(tot / (p.annees * 12))), km('Par jour', R(tot / (p.annees * 365)))],
        charts: [{ type: 'donut', title: 'Composition', labels: ['Achat net de revente', 'Accessoires', 'Réparations', 'Consommation', 'Entretien'], series: [{ name: 'Montant', data: [Math.max(0, C(p.achat) - C(p.revente)), C(p.accessoires), C(p.reparations), R(C(p.conso) * p.annees), R(C(p.entretien) * p.annees)] }], unit: 'money' }] };
    }
  });

  /* 14.10 Prix unitaire */
  T.register({
    id: 'prix-unitaire', cat: ['achats', 'famille'], name: 'Comparateur de prix unitaires',
    short: 'Plusieurs formats, plusieurs prix : lequel revient le moins cher au kilo, au litre ou à l’unité ?',
    goal: 'Comparer des formats différents sur une base commune.',
    inputs: [S('unite', 'Unité de comparaison', [['kg', 'kilogramme'], ['L', 'litre'], ['unité', 'unité']], 'kg'),
      Rw('produits', 'Produits', [h.ct('nom', 'Produit / format'), h.cm('prix', 'Prix'), h.cn('quantite', 'Quantité (dans l’unité choisie)', 1, 0.001, 100000)],
        [{ nom: 'Format 500 g', prix: 2.39, quantite: 0.5 }, { nom: 'Format 1 kg', prix: 4.29, quantite: 1 }, { nom: 'Lot 3 × 750 g', prix: 9.9, quantite: 2.25 }])],
    hypotheses: ['Saisissez les quantités dans la même unité (0,5 pour 500 g si l’unité est le kg).'], formulas: ['Prix unitaire = prix ÷ quantité (arrondi au centime)'], limits: [],
    example: '2,39 € les 500 g = 4,78 € le kg.',
    compute: function (p) {
      var rows = p.produits.map(function (x) { return { nom: x.nom, prix: C(x.prix), quantite: x.quantite, unitaire: R(C(x.prix) / x.quantite) }; }).sort(function (a, b) { return a.unitaire - b.unitaire; });
      rows.forEach(function (r) { r.ecart = r.unitaire - rows[0].unitaire; r.ecartPct = rows[0].unitaire ? r.ecart / rows[0].unitaire * 100 : 0; });
      return { summary: rows.length ? 'Le moins cher au ' + p.unite + ' : ' + rows[0].nom + ' (' + T.fmt(rows[0].unitaire) + ').' : '',
        kpis: rows.slice(0, 4).map(function (r, i) { return km(r.nom + ' / ' + p.unite, r.unitaire, { tone: i === 0 ? 'main' : '' }); }),
        charts: [{ type: 'bar', title: 'Prix par ' + p.unite, labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Prix unitaire', data: rows.map(function (r) { return r.unitaire; }) }], unit: 'money' }],
        table: { title: 'Classement', columns: [col('nom', 'Produit'), col('prix', 'Prix', 'money'), col('quantite', 'Quantité', 'num'), col('unitaire', 'Prix / ' + p.unite, 'money'), col('ecartPct', 'Écart', 'pct')], rows: rows } };
    }
  });

  /* 15.1 Budget familial */
  T.register({
    id: 'budget-familial', cat: ['famille', 'budget'], name: 'Budget familial',
    short: 'Plusieurs revenus, plusieurs postes, et le reste par personne.',
    goal: 'Construire le budget d’un foyer de plusieurs personnes.',
    inputs: [I('adultes', 'Adultes', 2, '', 1, 10), I('enfants', 'Enfants', 2, '', 0, 12),
      Rw('revenus', 'Revenus', [h.ct('nom', 'Source'), h.cm('montant', 'Mensuel')], [{ nom: 'Revenu 1', montant: 2100 }, { nom: 'Revenu 2', montant: 1650 }, { nom: 'Autres revenus', montant: 0 }]),
      Rw('depenses', 'Dépenses', [h.ct('nom', 'Poste'), h.cm('montant', 'Mensuel')], [{ nom: 'Logement', montant: 1150 }, { nom: 'Alimentation', montant: 780 }, { nom: 'Transport', montant: 320 }, { nom: 'Enfants (garde, école, activités)', montant: 390 }, { nom: 'Santé', montant: 80 }, { nom: 'Loisirs', montant: 220 }, { nom: 'Abonnements', montant: 95 }, { nom: 'Épargne', montant: 250 }])],
    hypotheses: ['Montants mensuels constants ; aucune unité de consommation officielle n’est appliquée.'], formulas: ['Reste = Σ revenus − Σ dépenses', 'Par personne = reste ÷ (adultes + enfants)'], limits: ['Aucune unité de consommation officielle n’est appliquée.'],
    example: '3 750 € de revenus pour 3 285 € de dépenses : 465 € de reste.',
    compute: function (p) {
      var rv = T.sum(p.revenus, function (x) { return C(x.montant); }), dp = T.sum(p.depenses, function (x) { return C(x.montant); }), n = p.adultes + p.enfants, r = rv - dp;
      return { summary: 'Reste mensuel du foyer : ' + T.fmt(r) + '.',
        kpis: [km('Reste mensuel', r, { tone: r < 0 ? 'neg' : 'main' }), km('Revenus', rv), km('Dépenses', dp), km('Reste par personne', R(r / n)), km('Dépenses par personne', R(dp / n))],
        charts: [{ type: 'donut', title: 'Dépenses du foyer', labels: p.depenses.map(function (x) { return x.nom; }), series: [{ name: 'Mensuel', data: p.depenses.map(function (x) { return C(x.montant); }) }], unit: 'money' }],
        table: { title: 'Postes', columns: [col('nom', 'Poste'), col('m', 'Mensuel', 'money'), col('a', 'Annuel', 'money'), col('pct', 'Part des revenus', 'pct')], rows: p.depenses.map(function (x) { return { nom: x.nom, m: C(x.montant), a: C(x.montant) * 12, pct: rv ? C(x.montant) / rv * 100 : 0 }; }) } };
    }
  });

  /* 15.2 Dépenses partagées */
  T.register({
    id: 'depenses-partagees', cat: ['famille', 'voyages'], popular: true, name: 'Dépenses partagées : qui doit combien ?',
    short: 'Chacun a payé des dépenses communes : les remboursements minimaux pour équilibrer.',
    goal: 'Solder un week-end, une colocation ou un événement en un minimum de virements.',
    inputs: [Rw('depenses', 'Dépenses communes', [h.ct('libelle', 'Dépense'), h.cm('montant', 'Montant'), h.ct('payeur', 'Payé par')], [{ libelle: 'Location', montant: 540, payeur: 'Alex' }, { libelle: 'Courses', montant: 186.4, payeur: 'Sam' }, { libelle: 'Carburant', montant: 92, payeur: 'Alex' }, { libelle: 'Restaurant', montant: 138, payeur: 'Lou' }]),
      Rw('participants', 'Participants et parts', [h.ct('nom', 'Nom'), h.cn('parts', 'Parts', 1, 0, 20)], [{ nom: 'Alex', parts: 1 }, { nom: 'Sam', parts: 1 }, { nom: 'Lou', parts: 1 }, { nom: 'Noa', parts: 1 }])],
    hypotheses: ['Chaque participant doit une fraction du total proportionnelle à ses parts.', 'Les remboursements sont calculés par appariement du plus gros débiteur avec le plus gros créancier.'], formulas: ['Solde d’une personne = payé − total × parts ÷ Σ parts'], limits: ['Un payeur absent de la liste des participants est signalé.'],
    example: 'Sur 956,40 € à quatre, chacun doit 239,10 €.',
    compute: function (p) {
      var tot = T.sum(p.depenses, function (d) { return C(d.montant); }), names = p.participants.map(function (x) { return x.nom.trim(); }), dues = T.allocate(tot, p.participants.map(function (x) { return x.parts; })), w = [];
      var paid = names.map(function () { return 0; });
      p.depenses.forEach(function (d) { var i = names.indexOf(String(d.payeur).trim()); if (i < 0) w.push('« ' + d.payeur + ' » a payé « ' + d.libelle + ' » mais n’est pas dans les participants.'); else paid[i] += C(d.montant); });
      var bal = names.map(function (n, i) { return { nom: n, paye: paid[i], du: dues[i], solde: paid[i] - dues[i] }; });
      var cred = bal.filter(function (b) { return b.solde > 0; }).map(function (b) { return { nom: b.nom, v: b.solde }; }), deb = bal.filter(function (b) { return b.solde < 0; }).map(function (b) { return { nom: b.nom, v: -b.solde }; }), tr = [];
      while (cred.length && deb.length) { cred.sort(function (a, b) { return b.v - a.v; }); deb.sort(function (a, b) { return b.v - a.v; }); var x = Math.min(cred[0].v, deb[0].v); if (x <= 0) break; tr.push({ de: deb[0].nom, vers: cred[0].nom, montant: x }); cred[0].v -= x; deb[0].v -= x; cred = cred.filter(function (c) { return c.v > 0; }); deb = deb.filter(function (d) { return d.v > 0; }); }
      return { summary: tr.length + ' remboursement(s) suffisent pour équilibrer ' + T.fmt(tot) + '.',
        kpis: [km('Total des dépenses', tot, { tone: 'main' }), kn('Remboursements nécessaires', tr.length)].concat(tr.slice(0, 4).map(function (t) { return km(t.de + ' → ' + t.vers, t.montant); })),
        charts: [{ type: 'bar', title: 'Solde de chacun (+ à recevoir / − à payer)', labels: bal.map(function (b) { return b.nom; }), series: [{ name: 'Solde', data: bal.map(function (b) { return b.solde; }) }], unit: 'money' }],
        table: { title: 'Soldes', columns: [col('nom', 'Personne'), col('paye', 'A payé', 'money'), col('du', 'Doit', 'money'), col('solde', 'Solde', 'money')], rows: bal }, warnings: w };
    }
  });

  /* 15.3 Courses alimentaires */
  T.register({
    id: 'courses', cat: ['famille', 'depenses'], name: 'Budget courses alimentaires',
    short: 'Repas à la maison, coût moyen par repas et trois hypothèses de dépense.',
    goal: 'Construire un budget de courses réaliste et le comparer à des variantes.',
    inputs: [I('personnes', 'Personnes', 3, '', 1, 15), I('repas', 'Repas pris à la maison par personne et par semaine', 16, '', 0, 28), M('coutRepas', 'Coût moyen d’un repas par personne (hypothèse)', 3.2), M('petitDej', 'Petits-déjeuners et goûters par personne / semaine', 6), M('entretien', 'Produits d’entretien et hygiène / mois', 35), P('econ', 'Économie testée', 10, { max: 60 }), P('hausse', 'Hausse testée', 8, { max: 60 })],
    hypotheses: ['Un mois = 52 ÷ 12 semaines.', PRICE_NOTE], formulas: ['Mensuel = personnes × (repas × coût + petit-déjeuner) × 52 ÷ 12 + entretien'], limits: [],
    example: '3 personnes, 16 repas à 3,20 € : environ 900 € par mois.',
    compute: function (p) {
      var wk = p.personnes * (p.repas * C(p.coutRepas) + C(p.petitDej)), mo = R(wk * 52 / 12) + C(p.entretien), lo = R(mo * (1 - p.econ / 100)), hi = R(mo * (1 + p.hausse / 100));
      return { summary: 'Budget courses estimé : ' + T.fmt(mo) + ' par mois.',
        kpis: [km('Budget mensuel', mo, { tone: 'main' }), km('Par semaine', R(mo * 12 / 52)), km('Par personne / mois', R(mo / p.personnes)), km('Avec économie testée', lo), km('Avec hausse testée', hi)],
        charts: [{ type: 'bar', title: 'Trois hypothèses mensuelles', labels: ['Économie (−' + p.econ + ' %)', 'Référence', 'Hausse (+' + p.hausse + ' %)'], series: [{ name: 'Mensuel', data: [lo, mo, hi] }], unit: 'money' }] };
    }
  });

  /* 15.4 / 16.2 Budget étudiant sur l'année */
  T.register({
    id: 'budget-etudiant', cat: ['etudes', 'budget'], popular: true, name: 'Budget étudiant sur une année',
    short: 'Logement, alimentation, transport, fournitures, loisirs, rentrée et revenus éventuels sur 12 mois.',
    goal: 'Anticiper toute une année universitaire, rentrée comprise.',
    inputs: [S('debut', 'Mois de rentrée', T.MOIS_LONG.map(function (m, i) { return [String(i), m]; }), '8'), I('moisCours', 'Mois de cours', 10, 'mois', 1, 12), M('logement', 'Logement', 480), M('alimentation', 'Alimentation', 220), M('transport', 'Transport', 30), M('fournitures', 'Fournitures mensuelles', 15), M('loisirs', 'Loisirs', 60), M('abonnements', 'Abonnements', 25), M('rentree', 'Dépenses de rentrée (une fois)', 650), M('bourse', 'Bourse ou aide (mensuelle, si confirmée)', 0), M('job', 'Revenu d’un job', 350), M('famille', 'Aide familiale', 300), B('ete', 'Logement payé aussi hors période de cours', true), MS('solde', 'Épargne de départ', 400)],
    hypotheses: ['Hors mois de cours : seuls le logement (si coché) et les abonnements restent dus ; le job continue.', 'Les montants d’aides sont ceux que vous saisissez.'], formulas: ['Solde du mois = revenus − dépenses du mois'], limits: ['Aucun barème de bourse n’est appliqué.'],
    example: 'La rentrée concentre souvent plusieurs centaines d’euros sur un seul mois.',
    compute: function (p) {
      var bal = C(p.solde), lab = [], s = [], rows = [], minB = bal, d0 = Number(p.debut);
      for (var m = 0; m < 12; m++) { var cours = m < p.moisCours, dep = (cours || p.ete ? C(p.logement) : 0) + C(p.abonnements) + (cours ? C(p.alimentation) + C(p.transport) + C(p.fournitures) + C(p.loisirs) : R(C(p.alimentation) * 0.5)) + (m === 0 ? C(p.rentree) : 0); var rv = C(p.job) + C(p.famille) + (cours ? C(p.bourse) : 0), r = rv - dep; bal += r; minB = Math.min(minB, bal); var lb = T.MOIS[(d0 + m) % 12]; lab.push(lb); s.push(bal); rows.push({ mois: lb, cours: cours ? 'Oui' : 'Non', revenus: rv, depenses: dep, resultat: r, solde: bal }); }
      return { summary: 'Fin d’année : ' + T.fmt(bal) + ' ; point le plus bas : ' + T.fmt(minB) + '.',
        kpis: [km('Solde en fin d’année', bal, { tone: h.tone(bal) }), km('Solde le plus bas', minB, { tone: minB < 0 ? 'neg' : 'main' }), km('Dépenses annuelles', T.sum(rows, function (r) { return r.depenses; })), km('Revenus annuels', T.sum(rows, function (r) { return r.revenus; }))],
        charts: [{ type: 'bar', title: 'Résultat de chaque mois', labels: lab, series: [{ name: 'Résultat', data: rows.map(function (r) { return r.resultat; }) }], unit: 'money' }, { type: 'line', title: 'Solde', labels: lab, series: [{ name: 'Solde', data: s }], unit: 'money' }],
        table: { title: 'Année universitaire', columns: [col('mois', 'Mois'), col('cours', 'Cours'), col('revenus', 'Revenus', 'money'), col('depenses', 'Dépenses', 'money'), col('resultat', 'Résultat', 'money'), col('solde', 'Solde', 'money')], rows: rows } };
    }
  });

  /* 16.1 / 16.3 / 16.5 Coût d'une formation */
  T.register({
    id: 'cout-formation', cat: ['etudes'], name: 'Coût d’une formation',
    short: 'Frais, matériel, vie courante et baisse de revenu pendant la formation.',
    goal: 'Connaître le coût complet d’une formation, manque à gagner compris.',
    inputs: [M('frais', 'Frais de formation', 3500), M('materiel', 'Matériel', 600), N('renouvellement', 'Renouvellement du matériel (ans)', 3, 'ans', 0, 20), I('duree', 'Durée', 10, 'mois', 1, 72), M('transport', 'Transport / mois', 60), M('logement', 'Logement supplémentaire / mois', 0), M('repas', 'Repas / mois', 120), M('autres', 'Autres dépenses / mois', 30), M('revenuAvant', 'Revenu habituel / mois', 1700), M('revenuPendant', 'Revenu pendant la formation / mois', 900), M('epargne', 'Épargne mobilisable', 4000)],
    hypotheses: ['Renouvellement du matériel : le coût est amorti sur sa durée de vie si celle-ci est plus courte que la formation.'], formulas: ['Coût direct = frais + matériel + Σ dépenses mensuelles × durée', 'Manque à gagner = (revenu habituel − revenu pendant) × durée'], limits: [],
    example: '800 € de revenu en moins pendant 10 mois = 8 000 € de manque à gagner.',
    compute: function (p) {
      var mat = C(p.materiel) * (p.renouvellement > 0 ? Math.max(1, Math.ceil(p.duree / 12 / p.renouvellement)) : 1), men = (C(p.transport) + C(p.logement) + C(p.repas) + C(p.autres)) * p.duree, dir = C(p.frais) + mat + men, mg = Math.max(0, C(p.revenuAvant) - C(p.revenuPendant)) * p.duree, tot = dir + mg;
      return { summary: 'Coût complet : ' + T.fmt(tot) + ' dont ' + T.fmt(mg) + ' de manque à gagner.',
        kpis: [km('Coût complet', tot, { tone: 'main' }), km('Coût direct', dir), km('Manque à gagner', mg), km('Effort mensuel', R(tot / p.duree)), km('Après épargne mobilisée', tot - C(p.epargne), { tone: h.tone(C(p.epargne) - tot) })],
        charts: [{ type: 'donut', title: 'Composition du coût', labels: ['Frais', 'Matériel', 'Vie courante', 'Manque à gagner'], series: [{ name: 'Montant', data: [C(p.frais), mat, men, mg] }], unit: 'money' }] };
    }
  });

  /* 16.4 Comparaison de formations */
  T.register({
    id: 'comparaison-formations', cat: ['etudes', 'scenarios'], name: 'Comparer des formations',
    short: 'Plusieurs budgets hypothétiques côte à côte.',
    goal: 'Comparer des parcours sur leur coût complet.',
    inputs: [Rw('formations', 'Formations (fictives)', [h.ct('nom', 'Formation'), h.cm('frais', 'Frais'), h.cn('duree', 'Durée (mois)', 10, 1, 120), h.cm('vie', 'Coût de vie / mois'), h.cm('revenu', 'Revenu pendant / mois')],
      [{ nom: 'Formation courte', frais: 1800, duree: 6, vie: 900, revenu: 600 }, { nom: 'Formation longue', frais: 4200, duree: 18, vie: 950, revenu: 400 }, { nom: 'En alternance', frais: 0, duree: 24, vie: 1000, revenu: 1100 }])],
    hypotheses: ['Coût de vie et revenu constants pendant toute la formation.'], formulas: ['Reste à financer = frais + (coût de vie − revenu) × durée'], limits: ['Les débouchés et revenus futurs ne sont pas simulés.'],
    example: 'Une alternance peut s’autofinancer si le revenu couvre le coût de vie.',
    compute: function (p) {
      var rows = p.formations.map(function (f) { var d = Math.round(f.duree), net = C(f.frais) + (C(f.vie) - C(f.revenu)) * d; return { nom: f.nom, duree: d, frais: C(f.frais), net: net, mois: R(net / d) }; });
      return { summary: 'Reste à financer de ' + rows.map(function (r) { return T.fmt0(r.net); }).join(' / ') + '.',
        kpis: rows.map(function (r, i) { return km(r.nom, r.net, { tone: i === 0 ? 'main' : '', hint: T.fmt(r.mois) + ' / mois' }); }),
        charts: [{ type: 'bar', title: 'Reste à financer', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Reste à financer', data: rows.map(function (r) { return r.net; }) }], unit: 'money' }],
        table: { title: 'Comparaison', columns: [col('nom', 'Formation'), col('duree', 'Mois', 'num'), col('frais', 'Frais', 'money'), col('net', 'Reste à financer', 'money'), col('mois', 'Par mois', 'money')], rows: rows } };
    }
  });

  /* 15.6 Vacances */
  T.register({
    id: 'vacances', cat: ['voyages', 'famille'], popular: true, name: 'Budget vacances',
    short: 'Transport, hébergement, repas, activités : coût total, par personne et à épargner chaque mois.',
    goal: 'Préparer un voyage sans mauvaise surprise.',
    inputs: [I('personnes', 'Personnes', 2, '', 1, 30), I('nuits', 'Nuits', 7, '', 0, 120), M('transport', 'Transport par personne (aller-retour)', 180), M('hebergement', 'Hébergement par nuit (total)', 95), M('repas', 'Repas par jour et par personne', 32), M('activites', 'Activités (total)', 260), M('annexes', 'Dépenses annexes (total)', 120), I('mois', 'Mois avant le départ', 5, 'mois', 0, 36), M('deja', 'Déjà mis de côté', 300)],
    hypotheses: ['Jours de repas = nuits + 1.'], formulas: ['Total = transport × personnes + hébergement × nuits + repas × (nuits + 1) × personnes + activités + annexes', 'À épargner / mois = (total − déjà) ÷ mois'], limits: [],
    example: '7 nuits à deux : environ 2 000 €.',
    compute: function (p) {
      var it = [['Transport', C(p.transport) * p.personnes], ['Hébergement', C(p.hebergement) * p.nuits], ['Repas', C(p.repas) * (p.nuits + 1) * p.personnes], ['Activités', C(p.activites)], ['Annexes', C(p.annexes)]], tot = T.sum(it, function (x) { return x[1]; }), rest = Math.max(0, tot - C(p.deja));
      return { summary: 'Coût total : ' + T.fmt(tot) + ', soit ' + T.fmt(R(tot / p.personnes)) + ' par personne.',
        kpis: [km('Coût total', tot, { tone: 'main' }), km('Par personne', R(tot / p.personnes)), km('Par jour', R(tot / (p.nuits + 1))), km('À épargner par mois', p.mois > 0 ? Math.ceil(rest / p.mois) : rest), km('Reste à réunir', rest)],
        charts: [{ type: 'donut', title: 'Répartition', labels: it.map(function (x) { return x[0]; }), series: [{ name: 'Montant', data: it.map(function (x) { return x[1]; }) }], unit: 'money' }] };
    }
  });

  /* 15.7 Événement familial */
  T.register({
    id: 'evenement', cat: ['famille', 'projets'], name: 'Budget d’un événement',
    short: 'Anniversaire, fête, équipement ou projet commun : total, par invité et écart au budget prévu.',
    goal: 'Tenir le budget d’un événement.',
    inputs: [S('type', 'Type d’événement', [['anniversaire', 'Anniversaire'], ['fete', 'Fête'], ['evenement', 'Autre événement'], ['equipement', 'Équipement'], ['projet', 'Projet commun']], 'anniversaire'), I('invites', 'Personnes concernées', 20, '', 1, 1000), M('budget', 'Budget prévu', 600),
      Rw('postes', 'Postes', [h.ct('poste', 'Poste'), h.cm('fixe', 'Montant fixe'), h.cm('parPersonne', 'Par personne')], [{ poste: 'Salle', fixe: 150, parPersonne: 0 }, { poste: 'Repas et boissons', fixe: 0, parPersonne: 14 }, { poste: 'Décoration', fixe: 45, parPersonne: 0 }, { poste: 'Gâteau', fixe: 60, parPersonne: 0 }])],
    hypotheses: ['Chaque poste combine un montant fixe et un montant par personne, tous deux saisis par vous.'], formulas: ['Total = Σ (fixe + par personne × personnes)'], limits: [],
    example: '20 invités à 14 € + 255 € de frais fixes = 535 €.',
    compute: function (p) {
      var rows = p.postes.map(function (x) { return { poste: x.poste, total: C(x.fixe) + C(x.parPersonne) * p.invites }; }), tot = T.sum(rows, function (r) { return r.total; }), e = C(p.budget) - tot;
      return { summary: 'Total : ' + T.fmt(tot) + ' (' + (e >= 0 ? 'reste ' + T.fmt(e) : 'dépassement de ' + T.fmt(-e)) + ').',
        kpis: [km('Total', tot, { tone: 'main' }), km('Par personne', R(tot / p.invites)), km('Écart au budget', e, { tone: h.tone(e) })],
        charts: [{ type: 'bar', title: 'Par poste', labels: rows.map(function (r) { return r.poste; }), series: [{ name: 'Total', data: rows.map(function (r) { return r.total; }) }], unit: 'money' }],
        table: { title: 'Postes', columns: [col('poste', 'Poste'), col('total', 'Total', 'money')], rows: rows } };
    }
  });

  /* 18.1 / 18.3 Électricité */
  T.register({
    id: 'electricite', cat: ['energie', 'logement'], popular: true, name: 'Facture d’électricité',
    short: 'Consommation, prix du kWh et abonnement saisis par vous : coût mensuel, annuel et niveaux de consommation.',
    goal: 'Comprendre le poids de la consommation et de l’abonnement.',
    inputs: [N('kwh', 'Consommation annuelle', 3200, 'kWh', 0, 100000, 50), N('prix', 'Prix du kWh (hypothèse)', 0.25, '€', 0, 5, 0.001), M('abonnement', 'Abonnement mensuel (hypothèse)', 14), P('taxes', 'Taxes ou frais supplémentaires (%)', 0, { max: 50, help: 'Laissez 0 si vos prix sont déjà toutes taxes comprises.' }), P('variation', 'Écart de consommation testé', 15, { max: 80 })],
    hypotheses: [PRICE_NOTE], formulas: ['Annuel = (kWh × prix + abonnement × 12) × (1 + taxes)'], limits: ['Les tarifs à plusieurs périodes (heures pleines/creuses) ne sont pas détaillés.'],
    example: '3 200 kWh à 0,25 € + 14 € par mois = 968 € par an.',
    compute: function (p) {
      var f = function (k) { return R((R(k * C(p.prix)) + C(p.abonnement) * 12) * (1 + p.taxes / 100)); }, an = f(p.kwh), lo = f(p.kwh * (1 - p.variation / 100)), hi = f(p.kwh * (1 + p.variation / 100));
      return { summary: 'Coût estimé : ' + T.fmt(an) + ' par an, ' + T.fmt(R(an / 12)) + ' par mois.',
        kpis: [km('Coût annuel', an, { tone: 'main' }), km('Coût mensuel moyen', R(an / 12)), km('Part de l’abonnement', R(C(p.abonnement) * 12 * (1 + p.taxes / 100))), km('Coût moyen du kWh tout compris', p.kwh ? R(an / p.kwh) : 0)],
        charts: [{ type: 'bar', title: 'Selon le niveau de consommation', labels: ['−' + p.variation + ' %', 'Référence', '+' + p.variation + ' %'], series: [{ name: 'Annuel', data: [lo, an, hi] }], unit: 'money' }] };
    }
  });

  /* 18.2 Gaz et autres énergies */
  T.register({
    id: 'gaz-energies', cat: ['energie'], name: 'Gaz, fioul, bois et autres énergies',
    short: 'Quantité, coefficient de conversion, prix unitaire et abonnement saisis par vous.',
    goal: 'Estimer une facture d’énergie autre que l’électricité.',
    inputs: [S('energie', 'Énergie', [['gaz', 'Gaz (m³)'], ['fioul', 'Fioul (litres)'], ['bois', 'Bois / granulés (kg)'], ['autre', 'Autre']], 'gaz'), N('quantite', 'Quantité annuelle', 1100, 'unités', 0, 1e6, 10), N('coef', 'Coefficient de conversion en kWh (hypothèse)', 11, 'kWh/unité', 0, 100, 0.01), N('prix', 'Prix du kWh (hypothèse)', 0.11, '€', 0, 5, 0.001), M('abonnement', 'Abonnement / frais fixes mensuels', 18)],
    hypotheses: [PRICE_NOTE, 'Le coefficient de conversion figure en général sur la facture : saisissez le vôtre.'], formulas: ['kWh = quantité × coefficient', 'Annuel = kWh × prix + abonnement × 12'], limits: [],
    example: '1 100 m³ × 11 kWh/m³ = 12 100 kWh.',
    compute: function (p) { var k = p.quantite * p.coef, an = R(k * C(p.prix)) + C(p.abonnement) * 12; return { summary: T.fmtNum(Math.round(k)) + ' kWh pour ' + T.fmt(an) + ' par an.', kpis: [km('Coût annuel', an, { tone: 'main' }), km('Coût mensuel moyen', R(an / 12)), kn('Énergie (kWh)', Math.round(k)), km('Coût par unité', p.quantite ? R(an / p.quantite) : 0)], charts: [{ type: 'donut', title: 'Composition', labels: ['Consommation', 'Abonnement'], series: [{ name: 'Annuel', data: [R(k * C(p.prix)), C(p.abonnement) * 12] }], unit: 'money' }] }; }
  });

  /* 18.4 Équipements domestiques */
  T.register({
    id: 'appareils', cat: ['energie'], name: 'Consommation des appareils',
    short: 'Puissance, durée d’utilisation et veille : kWh et coût annuel de chaque appareil.',
    goal: 'Repérer les appareils qui pèsent le plus sur la facture.',
    inputs: [N('prix', 'Prix du kWh (hypothèse)', 0.25, '€', 0, 5, 0.001),
      Rw('appareils', 'Appareils', [h.ct('nom', 'Appareil'), h.cn('watts', 'Puissance (W)', 100, 0, 20000), h.cn('heures', 'Heures / jour', 1, 0, 24), h.cn('jours', 'Jours / an', 365, 0, 366), h.cn('veille', 'Veille (W)', 0, 0, 500)],
        [{ nom: 'Réfrigérateur', watts: 35, heures: 24, jours: 365, veille: 0 }, { nom: 'Lave-linge', watts: 900, heures: 1, jours: 180, veille: 1 }, { nom: 'Télévision', watts: 90, heures: 3, jours: 365, veille: 2 }, { nom: 'Ordinateur', watts: 60, heures: 6, jours: 250, veille: 1.5 }, { nom: 'Chauffe-eau', watts: 2000, heures: 2.5, jours: 365, veille: 0 }])],
    hypotheses: ['La veille court pendant les heures où l’appareil n’est pas utilisé, tous les jours de l’année.', PRICE_NOTE], formulas: ['kWh/an = W × heures × jours ÷ 1000 + veille × (24 − heures) × 365 ÷ 1000'], limits: ['La puissance réelle varie selon les cycles : c’est un ordre de grandeur.'],
    example: '90 W pendant 3 h par jour = 98,6 kWh par an.',
    compute: function (p) {
      var rows = p.appareils.map(function (a) { var k = a.watts * a.heures * a.jours / 1000 + a.veille * Math.max(0, 24 - a.heures) * 365 / 1000; return { nom: a.nom, kwh: Math.round(k * 10) / 10, cout: R(k * C(p.prix)) }; }).sort(function (a, b) { return b.cout - a.cout; }), tot = T.sum(rows, function (r) { return r.cout; });
      return { summary: 'Total estimé : ' + T.fmt(tot) + ' par an pour ces appareils.',
        kpis: [km('Coût annuel total', tot, { tone: 'main' }), kn('kWh par an', Math.round(T.sum(rows, function (r) { return r.kwh; }))), kt('Appareil le plus coûteux', rows[0] ? rows[0].nom : '—')],
        charts: [{ type: 'bar', title: 'Coût annuel par appareil', labels: rows.map(function (r) { return r.nom; }), series: [{ name: 'Coût annuel', data: rows.map(function (r) { return r.cout; }) }], unit: 'money' }],
        table: { title: 'Appareils', columns: [col('nom', 'Appareil'), col('kwh', 'kWh / an', 'num'), col('cout', 'Coût / an', 'money')], rows: rows } };
    }
  });

  /* 18.5 Économie hypothétique */
  T.register({
    id: 'economie-energie', cat: ['energie', 'projets'], name: 'Économie d’énergie hypothétique',
    short: 'Situation initiale contre situation modifiée : économie annuelle et temps de retour d’un investissement.',
    goal: 'Évaluer si un équipement ou un geste est rentabilisé et en combien de temps.',
    inputs: [N('avant', 'Consommation avant', 3200, 'kWh/an', 0, 1e6, 10), N('apres', 'Consommation après', 2600, 'kWh/an', 0, 1e6, 10), N('prix', 'Prix du kWh (hypothèse)', 0.25, '€', 0, 5, 0.001), PS('hausse', 'Évolution annuelle du prix (hypothèse)', 0), M('investissement', 'Investissement nécessaire', 450), I('annees', 'Horizon', 8, 'ans', 1, 30)],
    hypotheses: [PRICE_NOTE], formulas: ['Économie année k = (avant − après) × prix × (1 + évolution)^(k−1)', 'Retour = première année où Σ économies ≥ investissement'], limits: [],
    example: '600 kWh évités à 0,25 € = 150 € par an : un achat de 450 € est remboursé en 3 ans.',
    compute: function (p) {
      var lab = [], cum = [], c = 0, pay = null; for (var y = 1; y <= p.annees; y++) { var e = R((p.avant - p.apres) * C(p.prix) * Math.pow(1 + p.hausse / 100, y - 1)); c += e; if (pay === null && c >= C(p.investissement)) pay = y; lab.push('An ' + y); cum.push(c - C(p.investissement)); }
      var e1 = R((p.avant - p.apres) * C(p.prix));
      return { summary: pay ? 'Investissement remboursé la ' + pay + 'e année.' : 'Investissement non remboursé sur l’horizon.',
        kpis: [km('Économie la 1re année', e1, { tone: 'main' }), kt('Retour sur investissement', pay ? 'Année ' + pay : 'Au-delà de ' + p.annees + ' ans'), km('Gain net sur l’horizon', c - C(p.investissement), { tone: h.tone(c - C(p.investissement)) }), kp('Réduction de consommation', p.avant ? (p.avant - p.apres) / p.avant * 100 : 0)],
        charts: [{ type: 'bar', title: 'Gain net cumulé (économies − investissement)', labels: lab, series: [{ name: 'Gain net cumulé', data: cum }], unit: 'money' }] };
    }
  });

  /* 18.6 Factures récurrentes */
  T.register({
    id: 'factures-recurrentes', cat: ['energie', 'depenses'], name: 'Factures récurrentes projetées',
    short: 'Projection mois par mois de plusieurs factures avec leur fréquence et une évolution hypothétique.',
    goal: 'Prévoir les mois où plusieurs factures tombent en même temps.',
    inputs: [I('mois', 'Horizon', 12, 'mois', 1, 60),
      Rw('factures', 'Factures', [h.ct('nom', 'Facture'), h.cm('montant', 'Montant'), h.cs('freq', 'Fréquence', [['mensuel', 'Mensuelle'], ['bimestriel', 'Bimestrielle'], ['trimestriel', 'Trimestrielle'], ['semestriel', 'Semestrielle'], ['annuel', 'Annuelle']], 'mensuel'), h.cn('premier', 'Premier mois', 1, 1, 12), h.cp('hausse', 'Évolution / an %', 0)],
        [{ nom: 'Électricité', montant: 78, freq: 'mensuel', premier: 1, hausse: 4 }, { nom: 'Eau', montant: 96, freq: 'semestriel', premier: 3, hausse: 2 }, { nom: 'Assurance', montant: 210, freq: 'annuel', premier: 9, hausse: 3 }, { nom: 'Internet', montant: 34.99, freq: 'mensuel', premier: 1, hausse: 0 }, { nom: 'Taxe (montant saisi)', montant: 640, freq: 'annuel', premier: 10, hausse: 0 }])],
    hypotheses: ['L’évolution s’applique à partir du 13e mois, puis chaque année.'], formulas: ['Une facture tombe au premier mois puis tous les 12 ÷ fréquence mois.'], limits: [],
    example: 'Septembre et octobre cumulent assurance et taxe.',
    compute: function (p) {
      var lab = [], tot = [], rows = []; for (var m = 1; m <= p.mois; m++) { var t = 0, det = []; p.factures.forEach(function (f) { var step = 12 / T.FREQ[f.freq]; if (m >= f.premier && (m - f.premier) % step === 0) { var v = R(C(f.montant) * Math.pow(1 + f.hausse / 100, Math.floor((m - 1) / 12))); t += v; det.push(f.nom); } }); lab.push('M' + m); tot.push(t); rows.push({ mois: 'M' + m, total: t, detail: det.join(', ') || '—' }); }
      var mx = Math.max.apply(null, tot);
      return { summary: 'Mois le plus chargé : ' + lab[tot.indexOf(mx)] + ' (' + T.fmt(mx) + ').',
        kpis: [km('Total sur la période', T.sum(tot), { tone: 'main' }), km('Moyenne mensuelle', R(T.sum(tot) / p.mois)), km('Mois le plus chargé', mx), km('Provision mensuelle conseillée pour lisser', Math.ceil(T.sum(tot) / p.mois))],
        charts: [{ type: 'bar', title: 'Factures par mois', labels: lab, series: [{ name: 'Total du mois', data: tot }], unit: 'money' }],
        table: { title: 'Calendrier', columns: [col('mois', 'Mois'), col('total', 'Total', 'money'), col('detail', 'Factures')], rows: rows } };
    }
  });

  /* 17.1 / 17.4 Inflation */
  T.register({
    id: 'inflation', cat: ['inflation', 'pouvoir-achat'], popular: true, name: 'Inflation : évolution d’un montant',
    short: 'Ce que coûtera demain un montant d’aujourd’hui, et ce que vaudra une somme qui ne bouge pas.',
    goal: 'Visualiser l’effet de plusieurs taux d’inflation hypothétiques.',
    inputs: [M('montant', 'Montant aujourd’hui', 1000), P('t1', 'Taux A', 1.5, { max: 30 }), P('t2', 'Taux B', 3, { max: 30 }), P('t3', 'Taux C', 5, { max: 30 }), I('annees', 'Durée', 10, 'ans', 1, 50)],
    hypotheses: ['Taux constants et hypothétiques.'], formulas: ['Coût futur = montant × (1 + taux)^années', 'Pouvoir d’achat d’une somme figée = montant ÷ (1 + taux)^années'], limits: ['Ne reflète pas l’inflation réelle passée ou future.'],
    example: 'À 3 % par an, 1 000 € d’achats coûtent 1 343,92 € dans 10 ans.',
    compute: function (p) {
      var ts = [p.t1, p.t2, p.t3], lab = []; for (var y = 0; y <= p.annees; y++) lab.push('An ' + y);
      return { summary: 'Dans ' + p.annees + ' ans, ' + T.fmt(C(p.montant)) + ' d’achats coûteraient ' + ts.map(function (t) { return T.fmt(T.inflate(C(p.montant), t, p.annees)); }).join(' / ') + '.',
        kpis: ts.map(function (t, i) { return km('Coût futur à ' + T.fmtPct(t), T.inflate(C(p.montant), t, p.annees), { tone: i === 1 ? 'main' : '' }); }).concat(ts.map(function (t) { return km('Valeur d’une somme figée à ' + T.fmtPct(t), T.deflate(C(p.montant), t, p.annees)); })),
        charts: [{ type: 'line', title: 'Coût futur des mêmes achats', labels: lab, series: ts.map(function (t, i) { return { name: ['A', 'B', 'C'][i] + ' ' + T.fmtPct(t), data: lab.map(function (l, y) { return T.inflate(C(p.montant), t, y); }) }; }), unit: 'money' }],
        table: { title: 'Par année', columns: [col('an', 'Année'), col('a', 'Taux A', 'money'), col('b', 'Taux B', 'money'), col('c', 'Taux C', 'money')], rows: lab.map(function (l, y) { return { an: l, a: T.inflate(C(p.montant), ts[0], y), b: T.inflate(C(p.montant), ts[1], y), c: T.inflate(C(p.montant), ts[2], y) }; }) } };
    }
  });

  /* 17.2 / 17.6 Pouvoir d'achat */
  T.register({
    id: 'pouvoir-achat', cat: ['pouvoir-achat', 'inflation', 'revenus'], name: 'Pouvoir d’achat : revenu et panier',
    short: 'Votre revenu évolue d’un côté, votre panier de dépenses de l’autre : l’écart en euros et en %.',
    goal: 'Mesurer un gain ou une perte de pouvoir d’achat selon vos hypothèses.',
    inputs: [M('revenu', 'Revenu mensuel', 2200), PS('hausseRevenu', 'Évolution annuelle du revenu', 1.5), M('panier', 'Panier de dépenses mensuel', 1900), PS('inflation', 'Évolution annuelle du panier', 3), I('annees', 'Durée', 5, 'ans', 1, 40)],
    hypotheses: ['Taux constants.'], formulas: ['Marge année k = revenu × (1 + g)^k − panier × (1 + i)^k', 'Évolution du pouvoir d’achat = (1 + g)^k ÷ (1 + i)^k − 1'], limits: [],
    example: '+1,5 % de revenu contre +3 % de prix : −7 % de pouvoir d’achat en 5 ans.',
    compute: function (p) {
      var lab = [], m = [], rows = []; for (var y = 0; y <= p.annees; y++) { var r = T.inflate(C(p.revenu), p.hausseRevenu, y), b = T.inflate(C(p.panier), p.inflation, y); lab.push('An ' + y); m.push(r - b); rows.push({ an: 'An ' + y, revenu: r, panier: b, marge: r - b, pa: (Math.pow(1 + p.hausseRevenu / 100, y) / Math.pow(1 + p.inflation / 100, y) - 1) * 100 }); }
      var last = rows[rows.length - 1];
      return { summary: 'Après ' + p.annees + ' ans, le pouvoir d’achat évolue de ' + T.fmtPct(last.pa) + '.',
        kpis: [kp('Évolution du pouvoir d’achat', last.pa, { tone: 'main' }), km('Marge mensuelle aujourd’hui', rows[0].marge), km('Marge mensuelle finale', last.marge, { tone: h.tone(last.marge) }), km('Écart de marge', last.marge - rows[0].marge, { tone: h.tone(last.marge - rows[0].marge) })],
        charts: [{ type: 'line', title: 'Revenu et panier', labels: lab, series: [{ name: 'Revenu', data: rows.map(function (r) { return r.revenu; }) }, { name: 'Panier', data: rows.map(function (r) { return r.panier; }) }], unit: 'money' }],
        table: { title: 'Par année', columns: [col('an', 'Année'), col('revenu', 'Revenu', 'money'), col('panier', 'Panier', 'money'), col('marge', 'Marge', 'money'), col('pa', 'Pouvoir d’achat', 'pct')], rows: rows } };
    }
  });

  /* 17.3 / 17.5 Inflation différenciée */
  T.register({
    id: 'inflation-differenciee', cat: ['inflation', 'pouvoir-achat', 'depenses'], name: 'Inflation différenciée par poste',
    short: 'Un taux distinct pour l’alimentation, le logement, le transport, l’énergie, les loisirs…',
    goal: 'Voir quels postes font le plus monter votre budget.',
    inputs: [I('annees', 'Durée', 3, 'ans', 1, 30), Rw('postes', 'Postes', [h.ct('poste', 'Poste'), h.cm('montant', 'Mensuel actuel'), h.cp('taux', 'Évolution / an %')],
      [{ poste: 'Alimentation', montant: 450, taux: 3 }, { poste: 'Logement', montant: 800, taux: 2 }, { poste: 'Transport', montant: 180, taux: 2.5 }, { poste: 'Énergie', montant: 110, taux: 6 }, { poste: 'Loisirs', montant: 150, taux: 1.5 }, { poste: 'Autres', montant: 120, taux: 2 }])],
    hypotheses: ['Taux hypothétiques constants par poste.'], formulas: ['Poste futur = montant × (1 + taux)^années', 'Inflation moyenne pondérée = (Σ futurs ÷ Σ actuels)^(1/années) − 1'], limits: [],
    example: 'L’énergie à +6 % pèse plus que les loisirs à +1,5 %.',
    compute: function (p) {
      var rows = p.postes.map(function (x) { var n = T.inflate(C(x.montant), x.taux, p.annees); return { poste: x.poste, actuel: C(x.montant), taux: x.taux, futur: n, hausse: n - C(x.montant) }; }), a = T.sum(rows, function (r) { return r.actuel; }), f = T.sum(rows, function (r) { return r.futur; });
      return { summary: 'Le budget passe de ' + T.fmt(a) + ' à ' + T.fmt(f) + ' par mois.',
        kpis: [km('Budget mensuel futur', f, { tone: 'main' }), km('Hausse mensuelle', f - a), kp('Inflation moyenne pondérée / an', a ? (Math.pow(f / a, 1 / p.annees) - 1) * 100 : 0, { digits: 2 }), km('Surcoût sur la dernière année', (f - a) * 12)],
        charts: [{ type: 'bar', title: 'Hausse mensuelle par poste', labels: rows.map(function (r) { return r.poste; }), series: [{ name: 'Hausse', data: rows.map(function (r) { return r.hausse; }) }], unit: 'money' }],
        table: { title: 'Postes', columns: [col('poste', 'Poste'), col('actuel', 'Actuel', 'money'), col('taux', 'Taux', 'pct'), col('futur', 'Futur', 'money'), col('hausse', 'Hausse', 'money')], rows: rows } };
    }
  });
})(typeof window !== 'undefined' ? window : globalThis);

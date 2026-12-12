/* KALIX — moteur de la démonstration web (règles métier adaptées de l'application Flutter, sans dépendance au navigateur).
   Sources Flutter : models/account.dart, models/transaction.dart, services/financial_rules.dart (entiers de centimes, pourcentages tronqués,
   virements exclus des revenus/dépenses, transactions supprimées exclues), services/goal_service.dart, services/category_service.dart.
   Toutes les données sont fictives. Aucune écriture hors de l'état passé en paramètre. */
(function (G) {
  'use strict';
  var K = {};
  K.ACCOUNT_TYPES = { checking: 'Compte courant', savings: 'Épargne', joint: 'Compte joint', business: 'Professionnel', cash: 'Espèces', creditCard: 'Carte de crédit', investment: 'Investissement', loan: 'Prêt / crédit' };
  K.isDebt = function (t) { return t === 'creditCard' || t === 'loan'; };
  K.CATEGORIES = ['Alimentation', 'Transport', 'Logement', 'Loisirs', 'Shopping', 'Abonnements', 'Santé', 'Éducation', 'Cadeaux', 'Voyages', 'Salaire', 'Autres'];
  K.GOAL_CATEGORIES = { emergency: 'Fonds d’urgence', vacation: 'Vacances', vehicle: 'Véhicule', housing: 'Logement', education: 'Éducation', technology: 'Technologie', health: 'Santé', leisure: 'Loisirs', other: 'Autre' };
  K.CURRENCIES = ['EUR', 'USD', 'GBP', 'CHF'];
  K.TYPES = { income: 'Revenu', expense: 'Dépense', transfer: 'Virement' };
  K.WARN_PERCENT = 80;
  K.MAX_CENTS = 100000000000;

  var seq = 0;
  K.uid = function (p) { seq++; return (p || 'id') + '-' + seq.toString(36) + Math.random().toString(36).slice(2, 6); };
  K.iso = function (dt) { return dt.getFullYear() + '-' + String(dt.getMonth() + 1).padStart(2, '0') + '-' + String(dt.getDate()).padStart(2, '0'); };
  K.parseDate = function (s) {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(String(s))) return null;
    var p = s.split('-').map(Number), dt = new Date(p[0], p[1] - 1, p[2]);
    return dt.getFullYear() === p[0] && dt.getMonth() === p[1] - 1 && dt.getDate() === p[2] ? dt : null;
  };
  /** Montant saisi (« 12,50 ») → centimes entiers ; NaN si invalide. */
  K.toCents = function (v) {
    var s = String(v).replace(/[\s  €]/g, '').replace(',', '.');
    if (!/^-?\d+(\.\d{1,2})?$/.test(s)) return NaN;
    return Math.round(parseFloat(s) * 100);
  };
  /** Pourcentage entier tronqué (comme financial_rules.dart). */
  K.pct = function (part, whole) { return whole > 0 ? Math.floor(part * 100 / whole) : 0; };

  /* ----------------------------------------------------------- Validation */
  K.validateTx = function (S, t, ignoreId) {
    var e = {};
    if (!Number.isInteger(t.amountCents) || t.amountCents <= 0) e.amount = 'Le montant doit être supérieur à 0.';
    else if (t.amountCents > K.MAX_CENTS) e.amount = 'Montant trop élevé.';
    if (!K.parseDate(t.date)) e.date = 'Date invalide.';
    if (!K.CATEGORIES.concat(S.customCategories || []).includes(t.category) && t.type !== 'transfer') e.category = 'Catégorie inconnue.';
    if (!['income', 'expense', 'transfer'].includes(t.type)) e.type = 'Type invalide.';
    var a = K.account(S, t.accountId);
    if (!a) e.account = 'Choisissez un compte.'; else if (a.archived) e.account = 'Ce compte est archivé.';
    if (t.type === 'transfer') {
      var b = K.account(S, t.transferAccountId);
      if (!b) e.transfer = 'Choisissez le compte destinataire.';
      else if (b.id === t.accountId) e.transfer = 'Le compte destinataire doit être différent.';
      else if (b.archived) e.transfer = 'Le compte destinataire est archivé.';
      else if (a && a.currency !== b.currency) e.transfer = 'Virement impossible entre deux devises : aucune conversion hors ligne.';
    }
    return Object.keys(e).length ? e : null;
  };
  K.account = function (S, id) { return S.accounts.filter(function (a) { return a.id === id; })[0] || null; };

  /* ----------------------------------------------------------- Soldes */
  K.live = function (S) { return S.tx.filter(function (t) { return !t.isDeleted; }); };
  /** Solde = solde initial + revenus − dépenses ± virements (source −, destination +). */
  K.balance = function (S, id) {
    var a = K.account(S, id); if (!a) return 0, 0;
    var b = a.initCents;
    K.live(S).forEach(function (t) {
      if (t.type === 'income' && t.accountId === id) b += t.amountCents;
      else if (t.type === 'expense' && t.accountId === id) b -= t.amountCents;
      else if (t.type === 'transfer') { if (t.accountId === id) b -= t.amountCents; if (t.transferAccountId === id) b += t.amountCents; }
    });
    return b;
  };
  /** Totaux par devise, comptes archivés exclus : on n'additionne jamais deux devises. */
  K.totals = function (S) {
    var out = {};
    S.accounts.filter(function (a) { return !a.archived; }).forEach(function (a) { out[a.currency] = (out[a.currency] || 0) + K.balance(S, a.id); });
    return out;
  };

  /* ----------------------------------------------------------- Périodes */
  K.PERIODS = { today: 'Aujourd’hui', week: 'Cette semaine', month: 'Ce mois', prevmonth: 'Mois précédent', year: 'Cette année', prevyear: 'Année précédente', custom: 'Période personnalisée' };
  /** Retourne {from,to,label} (ISO inclusifs) ; `now` injectable pour les tests. */
  K.range = function (key, now, custom) {
    var y = now.getFullYear(), m = now.getMonth(), d = now.getDate(), I = K.iso, last = function (yy, mm) { return new Date(yy, mm + 1, 0); };
    if (key === 'today') return { from: I(now), to: I(now) };
    if (key === 'week') { var wd = (now.getDay() + 6) % 7, s = new Date(y, m, d - wd), e = new Date(y, m, d - wd + 6); return { from: I(s), to: I(e) }; }
    if (key === 'month') return { from: I(new Date(y, m, 1)), to: I(last(y, m)) };
    if (key === 'prevmonth') return { from: I(new Date(y, m - 1, 1)), to: I(last(y, m - 1)) };
    if (key === 'year') return { from: y + '-01-01', to: y + '-12-31' };
    if (key === 'prevyear') return { from: (y - 1) + '-01-01', to: (y - 1) + '-12-31' };
    if (key === 'custom' && custom && K.parseDate(custom.from) && K.parseDate(custom.to) && custom.from <= custom.to) return { from: custom.from, to: custom.to };
    return null;
  };
  /** Période précédente de même durée (comparaison). */
  K.previous = function (r) {
    var a = K.parseDate(r.from), b = K.parseDate(r.to), days = Math.round((b - a) / 864e5) + 1;
    return { from: K.iso(new Date(a.getFullYear(), a.getMonth(), a.getDate() - days)), to: K.iso(new Date(a.getFullYear(), a.getMonth(), a.getDate() - 1)) };
  };
  K.inRange = function (t, r) { return t.date >= r.from && t.date <= r.to; };

  /* ----------------------------------------------------------- Synthèse (BalanceSummary) */
  K.summary = function (S, r, accountId) {
    var inc = 0, exp = 0, trf = 0, n = 0, del = 0, other = 0;
    S.tx.forEach(function (t) {
      if (t.isDeleted) { del++; return; }
      if (!K.inRange(t, r)) { other++; return; }
      if (accountId && t.accountId !== accountId && t.transferAccountId !== accountId) return;
      n++;
      if (t.type === 'income') inc += t.amountCents; else if (t.type === 'expense') exp += t.amountCents; else trf += t.amountCents;
    });
    return { incomeCents: inc, expensesCents: exp, balanceCents: inc - exp, transferCents: trf, count: n, excludedDeleted: del, excludedOtherPeriod: other };
  };
  K.byCategory = function (S, r) {
    var o = {}; K.live(S).forEach(function (t) { if (t.type === 'expense' && K.inRange(t, r)) o[t.category] = (o[t.category] || 0) + t.amountCents; });
    return o;
  };
  K.byAccount = function (S, r) {
    var o = {}; K.live(S).forEach(function (t) { if (t.type === 'expense' && K.inRange(t, r)) o[t.accountId] = (o[t.accountId] || 0) + t.amountCents; });
    return o;
  };
  K.monthKey = function (s) { return String(s).slice(0, 7); };
  /** Série mensuelle des n derniers mois (revenus, dépenses, épargne = virements vers comptes Épargne). */
  K.monthly = function (S, now, n) {
    var out = [];
    for (var i = n - 1; i >= 0; i--) {
      var dt = new Date(now.getFullYear(), now.getMonth() - i, 1), r = { from: K.iso(dt), to: K.iso(new Date(dt.getFullYear(), dt.getMonth() + 1, 0)) }, sm = K.summary(S, r), sav = 0;
      K.live(S).forEach(function (t) { var dst = t.type === 'transfer' && K.account(S, t.transferAccountId), src = K.account(S, t.accountId); if (t.type === 'transfer' && K.inRange(t, r) && dst && dst.type === 'savings' && src && src.type !== 'savings') sav += t.amountCents; });
      out.push({ key: K.monthKey(r.from), from: r.from, income: sm.incomeCents, expenses: sm.expensesCents, net: sm.balanceCents, saved: sav });
    }
    return out;
  };

  /* ----------------------------------------------------------- Budgets (BudgetUsage) */
  K.budgetStatus = function (spent, budget) {
    if (budget <= 0) return 'unset';
    if (spent >= budget) return 'over';
    return K.pct(spent, budget) >= K.WARN_PERCENT ? 'warning' : 'ok';
  };
  /** Utilisation des budgets mensuels pour une période (un mois) : global + par catégorie. */
  K.budgetUsage = function (S, r) {
    var cats = K.byCategory(S, r), total = Object.keys(cats).reduce(function (s, k) { return s + cats[k]; }, 0);
    var rows = Object.keys(S.budgets.cats).map(function (c) { var b = S.budgets.cats[c], sp = cats[c] || 0; return { id: c, category: c, budgetedCents: b, spentCents: sp, remainingCents: b - sp, percentInt: K.pct(sp, b), status: K.budgetStatus(sp, b) }; });
    var g = S.budgets.globalCents;
    return { global: { budgetedCents: g, spentCents: total, remainingCents: g - total, percentInt: K.pct(total, g), status: K.budgetStatus(total, g) }, rows: rows };
  };

  /* ----------------------------------------------------------- Objectifs (GoalProgress) */
  K.goalProgress = function (g) {
    return { id: g.id, targetCents: g.targetCents, currentCents: g.savedCents, remainingCents: g.targetCents - g.savedCents, percentInt: K.pct(g.savedCents, g.targetCents), isExceeded: g.savedCents > g.targetCents, reached: g.savedCents >= g.targetCents };
  };
  /** Mois restants à rythme constant (moyenne des 3 derniers mois de contributions) ; null si pas de rythme. */
  K.goalEstimate = function (g, now) {
    var gp = K.goalProgress(g); if (gp.reached) return { months: 0, monthlyCents: 0 };
    var from = K.iso(new Date(now.getFullYear(), now.getMonth() - 2, 1)), sum = 0;
    (g.contribs || []).forEach(function (c) { if (c.date >= from && c.cents > 0) sum += c.cents; });
    var avg = Math.floor(sum / 3); if (avg <= 0) return { months: null, monthlyCents: 0 };
    return { months: Math.ceil(gp.remainingCents / avg), monthlyCents: avg };
  };
  K.contribute = function (S, goalId, cents, date, note) {
    var g = S.goals.filter(function (x) { return x.id === goalId; })[0];
    if (!g) return { error: 'Objectif introuvable.' };
    if (!Number.isInteger(cents) || cents <= 0) return { error: 'La contribution doit être supérieure à 0.' };
    if (cents > K.MAX_CENTS) return { error: 'Montant trop élevé.' };
    if (!K.parseDate(date)) return { error: 'Date invalide.' };
    g.savedCents += cents; g.contribs = g.contribs || []; g.contribs.push({ id: K.uid('ct'), date: date, cents: cents, note: note || '' });
    return { ok: true, reached: g.savedCents >= g.targetCents };
  };

  /* ----------------------------------------------------------- Opérations (CRUD, suppression logique) */
  K.addTx = function (S, t) {
    var e = K.validateTx(S, t); if (e) return { errors: e };
    var x = { id: K.uid('tx'), type: t.type, amountCents: t.amountCents, category: t.type === 'transfer' ? 'Virement' : t.category, description: (t.description || '').trim(), date: t.date, accountId: t.accountId, transferAccountId: t.type === 'transfer' ? t.transferAccountId : null, notes: t.notes || '', isDeleted: false, isReconciled: false };
    S.tx.push(x); return { tx: x };
  };
  K.updateTx = function (S, id, patch) {
    var t = S.tx.filter(function (x) { return x.id === id && !x.isDeleted; })[0]; if (!t) return { errors: { id: 'Opération introuvable.' } };
    var n = Object.assign({}, t, patch); if (n.type !== 'transfer') n.transferAccountId = null;
    var e = K.validateTx(S, n); if (e) return { errors: e };
    Object.assign(t, n); return { tx: t };
  };
  K.deleteTx = function (S, id) { var t = S.tx.filter(function (x) { return x.id === id; })[0]; if (!t || t.isDeleted) return false; t.isDeleted = true; return true; };
  K.restoreTx = function (S, id) { var t = S.tx.filter(function (x) { return x.id === id; })[0]; if (!t || !t.isDeleted) return false; t.isDeleted = false; return true; };

  /* ----------------------------------------------------------- Comptes */
  K.addAccount = function (S, a) {
    var e = {};
    if (!String(a.name || '').trim()) e.name = 'Le nom est obligatoire.';
    if (!K.ACCOUNT_TYPES[a.type]) e.type = 'Type de compte non pris en charge.';
    if (K.CURRENCIES.indexOf(a.currency) < 0) e.currency = 'Devise non prise en charge.';
    if (!Number.isInteger(a.initCents) || Math.abs(a.initCents) > K.MAX_CENTS) e.init = 'Solde initial invalide.';
    if (Object.keys(e).length) return { errors: e };
    var x = { id: K.uid('acc'), name: a.name.trim(), type: a.type, currency: a.currency, initCents: a.initCents, archived: false, isPrimary: !S.accounts.length };
    S.accounts.push(x); return { account: x };
  };
  K.archiveAccount = function (S, id, flag) {
    var a = K.account(S, id); if (!a) return false;
    if (flag && S.accounts.filter(function (x) { return !x.archived; }).length <= 1) return false;
    a.archived = !!flag; if (flag && a.isPrimary) { a.isPrimary = false; var n = S.accounts.filter(function (x) { return !x.archived; })[0]; if (n) n.isPrimary = true; } return true;
  };

  /* ----------------------------------------------------------- Budgets */
  K.setBudget = function (S, cat, cents) {
    if (!Number.isInteger(cents) || cents < 0 || cents > K.MAX_CENTS) return { error: 'Montant invalide.' };
    if (cat === '__global') { S.budgets.globalCents = cents; return { ok: true }; }
    if (K.CATEGORIES.indexOf(cat) < 0) return { error: 'Catégorie inconnue.' };
    if (cents === 0) delete S.budgets.cats[cat]; else S.budgets.cats[cat] = cents; return { ok: true };
  };

  /* ----------------------------------------------------------- Recherche et filtres */
  K.norm = function (s) { return String(s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''); };
  K.filterTx = function (S, f) {
    var q = K.norm(f.q || '');
    var list = K.live(S).filter(function (t) {
      if (f.range && !K.inRange(t, f.range)) return false;
      if (f.type && f.type !== 'all' && t.type !== f.type) return false;
      if (f.category && f.category !== 'all' && t.category !== f.category) return false;
      if (f.account && f.account !== 'all' && t.accountId !== f.account && t.transferAccountId !== f.account) return false;
      if (q && K.norm(t.description + ' ' + t.category + ' ' + t.notes).indexOf(q) < 0) return false;
      return true;
    });
    var s = f.sort || 'date-desc';
    list.sort(function (a, b) {
      if (s === 'amount-desc') return b.amountCents - a.amountCents || (a.date < b.date ? 1 : -1);
      if (s === 'amount-asc') return a.amountCents - b.amountCents || (a.date < b.date ? 1 : -1);
      if (s === 'date-asc') return a.date < b.date ? -1 : a.date > b.date ? 1 : 0;
      return a.date < b.date ? 1 : a.date > b.date ? -1 : 0;
    });
    return list;
  };

  /* ----------------------------------------------------------- Alertes (déterministes) */
  K.alerts = function (S, now) {
    var r = K.range('month', now), u = K.budgetUsage(S, r), out = [];
    if (u.global.status === 'over') out.push({ level: 'danger', text: 'Budget global dépassé de ' + (u.global.spentCents - u.global.budgetedCents) + ' centimes.', cents: u.global.spentCents - u.global.budgetedCents, kind: 'budget-global-over' });
    else if (u.global.status === 'warning') out.push({ level: 'warn', text: 'Budget global à ' + u.global.percentInt + ' %.', kind: 'budget-global-warning' });
    u.rows.forEach(function (b) {
      if (b.status === 'over') out.push({ level: 'danger', text: 'Budget « ' + b.category + ' » dépassé.', cents: b.spentCents - b.budgetedCents, kind: 'budget-over', cat: b.category });
      else if (b.status === 'warning') out.push({ level: 'warn', text: 'Budget « ' + b.category + ' » à ' + b.percentInt + ' %.', kind: 'budget-warning', cat: b.category });
    });
    S.goals.forEach(function (g) { var p = K.goalProgress(g); if (p.reached) out.push({ level: 'ok', text: 'Objectif « ' + g.name + ' » atteint.', kind: 'goal-reached' }); });
    S.accounts.forEach(function (a) { if (!a.archived && !K.isDebt(a.type) && K.balance(S, a.id) < 0) out.push({ level: 'danger', text: 'Compte « ' + a.name + ' » à découvert.', kind: 'overdraft' }); });
    return out;
  };

  /* ----------------------------------------------------------- IA KALIX (analyse locale) : calculs déterministes, aucun modèle de langage */
  K.analysis = function (S, now) {
    var r = K.range('month', now), p = K.range('prevmonth', now), a = K.summary(S, r), b = K.summary(S, p), cats = K.byCategory(S, r), prevCats = K.byCategory(S, p);
    var top = Object.keys(cats).sort(function (x, y) { return cats[y] - cats[x]; });
    var rate = a.incomeCents > 0 ? Math.floor((a.incomeCents - a.expensesCents) * 100 / a.incomeCents) : null;
    var moves = Object.keys(cats).map(function (c) { return { cat: c, cur: cats[c], prev: prevCats[c] || 0, diff: cats[c] - (prevCats[c] || 0) }; }).sort(function (x, y) { return y.diff - x.diff; });
    var health = rate == null ? null : rate >= 20 ? 'Solide' : rate >= 10 ? 'Correcte' : rate >= 0 ? 'Fragile' : 'À surveiller';
    return { month: a, previous: b, top: top.slice(0, 3).map(function (c) { return { cat: c, cents: cats[c], percent: K.pct(cats[c], a.expensesCents) }; }), savingsRate: rate, health: health, biggestRise: moves[0] && moves[0].diff > 0 ? moves[0] : null, biggestDrop: moves.length && moves[moves.length - 1].diff < 0 ? moves[moves.length - 1] : null, noData: a.count === 0 };
  };

  /* ----------------------------------------------------------- Banque KALIX (préparation) : import CSV manuel */
  K.parseCsv = function (text) {
    var rows = [], row = [], cur = '', q = false, sep = (text.split('\n')[0].match(/;/g) || []).length >= (text.split('\n')[0].match(/,/g) || []).length ? ';' : ',';
    for (var i = 0; i < text.length; i++) {
      var c = text[i];
      if (q) { if (c === '"') { if (text[i + 1] === '"') { cur += '"'; i++; } else q = false; } else cur += c; }
      else if (c === '"') q = true; else if (c === sep) { row.push(cur); cur = ''; } else if (c === '\n') { row.push(cur.replace(/\r$/, '')); rows.push(row); row = []; cur = ''; } else cur += c;
    }
    if (cur.length || row.length) { row.push(cur.replace(/\r$/, '')); rows.push(row); }
    return rows.filter(function (r) { return r.some(function (x) { return x.trim() !== ''; }); });
  };
  /** Valide chaque ligne selon le mappage {date,label,amount}. Montant signé : négatif = dépense. Dates JJ/MM/AAAA ou AAAA-MM-JJ. */
  K.csvPreview = function (rows, map, hasHeader) {
    var data = hasHeader ? rows.slice(1) : rows, out = [];
    data.forEach(function (r, i) {
      var raw = r[map.date] || '', dt = /^\d{2}\/\d{2}\/\d{4}$/.test(raw.trim()) ? raw.trim().split('/').reverse().join('-') : raw.trim(), amt = K.toCents(String(r[map.amount] || '').replace(/−/g, '-')), e = [];
      if (!K.parseDate(dt)) e.push('date invalide'); if (!isFinite(amt) || amt === 0) e.push('montant invalide ou nul'); if (!String(r[map.label] || '').trim()) e.push('libellé vide');
      out.push({ line: i + (hasHeader ? 2 : 1), date: dt, label: String(r[map.label] || '').trim(), cents: amt, errors: e, ok: !e.length });
    });
    return out;
  };
  /** Importe les lignes valides ; détecte les doublons (même date, libellé, montant, compte). */
  K.csvImport = function (S, preview, accountId, category) {
    var added = 0, dup = 0, skipped = 0, a = K.account(S, accountId);
    if (!a || a.archived) return { error: 'Choisissez un compte actif.' };
    preview.forEach(function (p) {
      if (!p.ok) { skipped++; return; }
      var type = p.cents < 0 ? 'expense' : 'income', amt = Math.abs(p.cents);
      if (K.live(S).some(function (t) { return t.date === p.date && t.amountCents === amt && t.accountId === accountId && t.description === p.label && t.type === type; })) { dup++; return; }
      var res = K.addTx(S, { type: type, amountCents: amt, category: type === 'income' ? 'Salaire' : (category || 'Autres'), description: p.label, date: p.date, accountId: accountId, notes: 'Import CSV (démonstration)' });
      if (res.tx) added++; else skipped++;
    });
    return { added: added, duplicates: dup, skipped: skipped };
  };

  /* ----------------------------------------------------------- Données de démonstration (4 scénarios) */
  K.SCENARIOS = { debutant: 'Débutant', regulier: 'Utilisateur régulier', multi: 'Plusieurs comptes', complet: 'Budgets et objectifs' };
  K.defaults = function () {
    return { pseudo: 'Visiteur', region: 'France', lang: 'fr', tz: 'Europe/Paris', currency: 'EUR', theme: 'system', density: 'standard', dateFormat: 'dd/MM/yyyy', ai: 'standard', notif: { budget: true, goals: true, recurring: false }, lockEnabled: false };
  };
  K.seed = function (scenario, now) {
    var y = now.getFullYear(), m = now.getMonth(), today = K.iso(now);
    var at = function (back, day) { var dt = new Date(y, m - back, 1); return K.iso(new Date(dt.getFullYear(), dt.getMonth(), Math.min(day, new Date(dt.getFullYear(), dt.getMonth() + 1, 0).getDate()))); };
    var S = { v: 2, scenario: scenario, profile: K.defaults(), customCategories: [], accounts: [], tx: [], budgets: { globalCents: 0, cats: {} }, goals: [], docs: [], log: [], read: {} };
    var acc = function (id, name, type, init, primary) { S.accounts.push({ id: id, name: name, type: type, currency: 'EUR', initCents: init, archived: false, isPrimary: !!primary }); };
    var tx = function (type, cents, cat, desc, date, a, b) { if (date <= today) S.tx.push({ id: K.uid('tx'), type: type, amountCents: cents, category: cat, description: desc, date: date, accountId: a, transferAccountId: b || null, notes: '', isDeleted: false, isReconciled: false }); };
    var months = scenario === 'debutant' ? 2 : 6;
    acc('courant', 'Compte courant', 'checking', 85000, true);
    if (scenario !== 'debutant') acc('livret', 'Livret d’épargne', 'savings', 400000);
    if (scenario === 'multi' || scenario === 'complet') { acc('especes', 'Espèces', 'cash', 12000); acc('carte', 'Carte de crédit', 'creditCard', 0); }
    if (scenario === 'multi') acc('commun', 'Compte joint', 'joint', 150000);
    for (var k = 0; k < months; k++) {
      tx('income', 245000, 'Salaire', 'Salaire (exemple)', at(k, 1), 'courant');
      tx('expense', 78000, 'Logement', 'Loyer', at(k, 3), 'courant');
      tx('expense', 8400 + k * 530, 'Alimentation', 'Supermarché', at(k, 6), 'courant');
      tx('expense', 9200 - k * 300, 'Alimentation', 'Supermarché', at(k, 20), 'courant');
      tx('expense', 7500, 'Transport', 'Abonnement transports', at(k, 8), 'courant');
      tx('expense', 3499, 'Abonnements', 'Box internet', at(k, 15), 'courant');
      tx('expense', k % 2 ? 2400 : 5600, 'Loisirs', k % 2 ? 'Cinéma' : 'Restaurant', at(k, 18), 'courant');
      if (scenario !== 'debutant') tx('transfer', 20000, 'Virement', 'Épargne mensuelle', at(k, 25), 'courant', 'livret');
      if (k % 3 === 1) tx('expense', 1890, 'Santé', 'Pharmacie', at(k, 22), 'courant');
      if (scenario === 'multi' || scenario === 'complet') { tx('expense', 2500 + k * 200, 'Alimentation', 'Marché', at(k, 13), 'especes'); tx('expense', 5900, 'Shopping', 'Vêtements', at(k, 11), 'carte'); }
      if (scenario === 'multi') { tx('income', 60000, 'Autres', 'Participation foyer', at(k, 2), 'commun'); tx('expense', 42000, 'Logement', 'Charges du foyer', at(k, 5), 'commun'); }
    }
    tx('expense', 3290, 'Shopping', 'Librairie', at(0, 12), 'courant');
    if (scenario === 'complet') { tx('expense', 26000, 'Loisirs', 'Concert et sortie', at(0, 9), 'courant'); tx('expense', 14000, 'Transport', 'Entretien du véhicule', at(0, 10), 'courant'); }
    if (scenario !== 'debutant') {
      S.budgets.globalCents = 230000; S.budgets.cats = { Alimentation: 42000, Loisirs: 15000, Transport: 9000, Shopping: 6000, Abonnements: 4000 };
      S.goals = [{ id: 'g1', name: 'Fonds d’urgence', category: 'emergency', targetCents: 600000, savedCents: 400000, targetDate: null, contribs: [] }, { id: 'g2', name: 'Voyage d’été', category: 'vacation', targetCents: 150000, savedCents: 45000, targetDate: y + '-' + '07-01', contribs: [] }];
      for (var j = 0; j < 3; j++) { S.goals[1].contribs.push({ id: K.uid('ct'), date: at(j, 26), cents: 15000, note: 'Versement' }); S.goals[0].contribs.push({ id: K.uid('ct'), date: at(j, 26), cents: 20000, note: 'Versement' }); }
      if (scenario === 'complet') S.goals.push({ id: 'g3', name: 'Ordinateur', category: 'technology', targetCents: 90000, savedCents: 90000, targetDate: null, contribs: [{ id: K.uid('ct'), date: at(1, 20), cents: 90000, note: 'Solde' }] });
    } else { S.budgets.globalCents = 200000; S.goals = [{ id: 'g1', name: 'Premier objectif', category: 'other', targetCents: 100000, savedCents: 0, targetDate: null, contribs: [] }]; }
    S.docs = [{ id: 'd1', fileName: 'Facture_energie_exemple.pdf', category: 'Factures', note: 'Document fictif', date: at(1, 28), type: 'PDF', txId: null }, { id: 'd2', fileName: 'Justificatif_domicile_exemple.pdf', category: 'Justificatifs', note: 'Document fictif', date: at(0, 1), type: 'PDF', txId: null }, { id: 'd3', fileName: 'Ticket_pharmacie_exemple.jpg', category: 'Santé', note: 'Aperçu fictif', date: at(1, 22), type: 'Image', txId: null }];
    return S;
  };
  K.log = function (S, msg) { S.log.unshift({ ts: Date.now(), msg: msg }); if (S.log.length > 80) S.log.length = 80; };

  /** Contrôle d'intégrité global : retourne la liste des incohérences (vide si tout est cohérent). */
  K.audit = function (S, now) {
    var bad = [], r = K.range('year', now), all = { from: '0000-01-01', to: '9999-12-31' };
    var sum = K.summary(S, all), tot = K.totals(S), init = {};
    S.accounts.filter(function (a) { return !a.archived; }).forEach(function (a) { init[a.currency] = (init[a.currency] || 0) + a.initCents; });
    var byAcc = {}; S.accounts.filter(function (a) { return !a.archived; }).forEach(function (a) { byAcc[a.currency] = (byAcc[a.currency] || 0) + K.balance(S, a.id); });
    Object.keys(tot).forEach(function (c) { if (tot[c] !== byAcc[c]) bad.push('Total ' + c + ' incohérent'); });
    var ids = {}; S.tx.forEach(function (t) { if (ids[t.id]) bad.push('Identifiant en double ' + t.id); ids[t.id] = 1; if (t.type === 'transfer' && t.accountId === t.transferAccountId) bad.push('Virement vers le même compte'); if (!Number.isInteger(t.amountCents)) bad.push('Montant non entier'); });
    var cat = K.byCategory(S, all), s = 0; Object.keys(cat).forEach(function (c) { s += cat[c]; }); if (s !== sum.expensesCents) bad.push('Somme des catégories ≠ dépenses');
    return bad;
  };

  if (typeof module !== 'undefined' && module.exports) module.exports = K; else G.KALIX_CORE = K;
})(typeof window !== 'undefined' ? window : globalThis);

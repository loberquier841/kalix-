import 'friends_service.dart';
import 'health_rules.dart';
import 'transaction_rule_service.dart';
import '../models/recurring_transaction.dart';
import 'budget_insights.dart';
import '../models/banking/bank_connection.dart';
import '../models/money.dart';
import '../models/period_budget.dart';
import '../models/transaction.dart';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';
import 'crypto_service.dart';
import 'system_bridge.dart';

enum NotificationSeverity {
  info,
  warning,
  critical;

  String get label {
    switch (this) {
      case NotificationSeverity.info:
        return 'Info';
      case NotificationSeverity.warning:
        return 'Vigilance';
      case NotificationSeverity.critical:
        return 'Urgent';
    }
  }
}

/// Familles d'alertes que la personne peut couper individuellement.
enum NotificationKind {
  budgets('Budgets dépassés ou presque'),
  balance('Solde négatif du mois'),
  goals('Objectifs d’épargne'),
  reminders('Prélèvements à venir'),
  unusual('Montants inhabituels'),
  bank('Connexion bancaire'),
  security('Appareils et sécurité');

  const NotificationKind(this.label);

  final String label;
}

/// Trois réglages prêts à l'emploi : quel niveau d'alerte laisser passer.
enum AlertProfile {
  calm('Calme', 'Seulement l’urgent', NotificationSeverity.critical),
  normal('Normal', 'Urgent et vigilance', NotificationSeverity.warning),
  all('Tout voir', 'Y compris les informations', NotificationSeverity.info);

  const AlertProfile(this.label, this.detail, this.minimum);

  final String label;
  final String detail;
  final NotificationSeverity minimum;

  bool shows(NotificationSeverity s) => s.index >= minimum.index;
}

/// Alerte produite par les règles de gestion.
class BudgetNotification {
  final String id;
  final String title;
  final String message;
  final NotificationSeverity severity;

  /// Date de création : sert au tri, les plus récentes en premier.
  final DateTime createdAt;

  /// Page à ouvrir dans la navigation principale.
  final int pageIndex;

  /// Marque si la notification a été lue par l'utilisateur.
  final bool read;

  const BudgetNotification({
    required this.id,
    required this.title,
    required this.message,
    required this.severity,
    required this.createdAt,
    required this.pageIndex,
    this.read = false,
  });

  Map<String, dynamic> toJson() => {
    'id': id,
    'title': title,
    'message': message,
    'severity': severity.name,
    'createdAt': createdAt.toIso8601String(),
    'pageIndex': pageIndex,
    'read': read,
  };

  factory BudgetNotification.fromJson(Map<String, dynamic> json) {
    return BudgetNotification(
      id: json['id'] as String,
      title: json['title'] as String,
      message: json['message'] as String,
      severity: NotificationSeverity.values.firstWhere(
        (s) => s.name == json['severity'],
        orElse: () => NotificationSeverity.info,
      ),
      createdAt: DateTime.parse(json['createdAt'] as String),
      pageIndex: json['pageIndex'] as int? ?? 0,
      read: json['read'] as bool? ?? false,
    );
  }
}

/// Moteur de règles produisant les notifications d'application.
///
/// Chaque notification est calculée à partir de données réelles (transactions,
/// budgets, objectifs) : rien n'est affiché sans motif vérifiable.
class NotificationService {
  static const String _baseKey = 'tena_budget_notifications';

  static String _key(String userId) => '${_baseKey}_$userId';

  static String _mutedKey(String userId) => '${_baseKey}_muted_$userId';

  static Future<Set<NotificationKind>> mutedKinds({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final prefs = await _prefs();
    final names = prefs.getStringList(_mutedKey(userId)) ?? const <String>[];
    return NotificationKind.values.where((k) => names.contains(k.name)).toSet();
  }

  static Future<void> setKindEnabled(NotificationKind kind, bool enabled,
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final muted = await mutedKinds(userId: userId);
    enabled ? muted.remove(kind) : muted.add(kind);
    final prefs = await _prefs();
    await prefs.setStringList(
        _mutedKey(userId), muted.map((k) => k.name).toList());
  }

  static String _profileKey(String userId) => '${_baseKey}_profile_$userId';

  static Future<AlertProfile> profile({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final name = (await _prefs()).getString(_profileKey(userId));
    return AlertProfile.values
        .firstWhere((p) => p.name == name, orElse: () => AlertProfile.all);
  }

  static Future<void> setProfile(AlertProfile profile, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    await (await _prefs()).setString(_profileKey(userId), profile.name);
  }

  static String _dismissedKey(String userId) =>
      '${_baseKey}_dismissed_$userId';

  /// Alertes que la personne a effacées : elles ne sont plus recréées. Leurs
  /// identifiants contiennent un nom de catégorie, ils sont donc chiffrés.
  static Future<Set<String>> dismissedIds({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final raw = (await _prefs()).getString(_dismissedKey(userId));
    if (raw == null) return {};
    try {
      return Set<String>.from(
          jsonDecode(await CryptoService.decrypt(raw)) as List);
    } catch (_) {
      return {};
    }
  }

  static Future<void> _dismiss(Iterable<String> ids,
      {required String userId}) async {
    if (ids.isEmpty) return;
    final all = {...await dismissedIds(userId: userId), ...ids}.toList();
    final kept = all.length > 500 ? all.sublist(all.length - 500) : all;
    await (await _prefs()).setString(
        _dismissedKey(userId), await CryptoService.encrypt(jsonEncode(kept)));
  }

  /// Au-delà de ce nombre, les plus anciennes sont purgées : la liste doit
  /// rester lisible et ne pas croître indéfiniment.
  static const int _maxStored = 50;

  // Index des pages de la navigation (cf. `pages` dans main.dart).
  static const int pageNotifications = 11;
  static const int pageBudget = 1;
  static const int pageTransactions = 2;
  static const int pageGoals = 4;
  static const int pageAssistant = 7;

  static Future<SharedPreferences> _prefs() {
    return SharedPreferences.getInstance();
  }

  static Future<List<BudgetNotification>> getNotifications(
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final prefs = await _prefs();

    final raw = prefs.getStringList(_key(userId)) ?? const <String>[];

    final result = <BudgetNotification>[];
    var foundCleartext = false;

    for (final item in raw) {
      try {
        final encrypted = item.startsWith('tena1:');
        final json = encrypted ? await CryptoService.decrypt(item) : item;
        result.add(
          BudgetNotification.fromJson(
            Map<String, dynamic>.from(jsonDecode(json) as Map),
          ),
        );
        foundCleartext |= !encrypted;
      } catch (_) {
        // Une entrée illisible est ignorée plutôt que de faire échouer toute
        // la lecture des notifications.
      }
    }

    // Alertes enregistrées en clair par une version antérieure.
    if (foundCleartext) await _save(result, userId: userId);

    return result;
  }

  static Future<void> _save(List<BudgetNotification> notifications,
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final prefs = await _prefs();

    await prefs.setStringList(
      _key(userId),
      [
        for (final n in notifications)
          await CryptoService.encrypt(jsonEncode(n.toJson())),
      ],
    );
  }

  /// Ajoute les notifications dont l'identifiant n'existe pas encore.
  ///
  /// L'identifiant stable de la règle sert de garde-fou : sans lui, la même
  /// alerte réapparaîtrait à chaque évaluation et saturerait l'écran.
  static Future<void> pushNew(List<BudgetNotification> incoming,
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    if (incoming.isEmpty) return;

    final existing = await getNotifications(userId: userId);
    final known = {
      ...existing.map((n) => n.id),
      ...await dismissedIds(userId: userId),
    };

    final fresh = incoming.where((n) => !known.contains(n.id)).toList();

    if (fresh.isEmpty) return;

    final merged = [...fresh, ...existing]
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));

    await _save(merged.take(_maxStored).toList(), userId: userId);
    await SystemBridge.notify(fresh.map((n) => n.title));
  }

  /// Vide la liste des notifications.
  static Future<void> markAllRead(
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final prefs = await _prefs();

    await _dismiss(
        (await getNotifications(userId: userId)).map((n) => n.id),
        userId: userId);
    await prefs.remove(_key(userId));
  }

  static Future<void> remove(String id,
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final notifications = await getNotifications(userId: userId);

    await _dismiss([id], userId: userId);
    await _save(notifications.where((n) => n.id != id).toList(),
        userId: userId);
  }

  static String money(double value) {
    return '${value.toStringAsFixed(2).replaceAll('.', ',')} ${Money.symbol}';
  }
}

/// Règles de gestion, exposées séparément pour être testées sans passer par le
/// stockage des notifications.
class NotificationRules {
  /// Évalue les dépassements de budget par catégorie.
  ///
  /// Une catégorie sans budget défini (0) ne produit aucune alerte : on ne peut
  /// pas comparer une dépense à une limite inexistante.
  static List<BudgetNotification> checkBudgets({
    required Map<String, double> spentByCategory,
    required Map<String, double> budgetByCategory,
    required DateTime now,
  }) {
    final notifications = <BudgetNotification>[];
    // Le mois fait partie de l'identifiant : une alerte encore stockée ne doit
    // pas masquer le même dépassement le mois suivant.
    final month = '${now.year}-${now.month}';

    for (final entry in spentByCategory.entries) {
      final budget = budgetByCategory[entry.key] ?? 0;

      if (budget <= 0) continue;

      final ratio = entry.value / budget;

      if (ratio >= 1) {
        notifications.add(
          BudgetNotification(
            id: 'budget_depense_${entry.key}_$month',
            title: 'Budget dépassé : ${entry.key}',
            message:
                'Tu as dépensé ${NotificationService.money(entry.value)} pour '
                'un budget de ${NotificationService.money(budget)}. '
                'Dépense excédentaire : '
                '${NotificationService.money(entry.value - budget)}.',
            severity: NotificationSeverity.critical,
            createdAt: now,
            pageIndex: NotificationService.pageBudget,
          ),
        );
      } else if (ratio >= 0.9) {
        notifications.add(
          BudgetNotification(
            id: 'budget_proche_${entry.key}_$month',
            title: 'Budget bientôt atteint : ${entry.key}',
            message:
                'Tu as utilisé ${(ratio * 100).round()} % du budget '
                '${entry.key} '
                '(${NotificationService.money(entry.value)} / '
                '${NotificationService.money(budget)}).',
            severity: NotificationSeverity.warning,
            createdAt: now,
            pageIndex: NotificationService.pageBudget,
          ),
        );
      }
    }

    return notifications;
  }

  /// Alertes des plafonds hebdomadaires et annuels. La semaine (ou l'année)
  /// fait partie de l'identifiant : une alerte par période.
  static List<BudgetNotification> checkPeriodBudgets({
    required List<PeriodBudget> budgets,
    required List<Transaction> transactions,
    required DateTime now,
  }) {
    final notifications = <BudgetNotification>[];
    for (final budget in budgets) {
      if (budget.amountCents <= 0) continue;
      final spent = budget.spentCents(transactions, now);
      final ratio = spent / budget.amountCents;
      if (ratio < 0.9) continue;
      final weekly = budget.period == BudgetPeriod.weekly;
      final range = budget.customRange;
      final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
      final key = range != null
          ? 'periode'
          : weekly
              ? 'semaine_${monday.year}-${monday.month}-${monday.day}'
              : 'annee_${now.year}';
      final span = range != null
          ? 'de la période'
          : weekly
              ? 'de la semaine'
              : 'de l’année';
      final over = ratio >= 1;
      notifications.add(BudgetNotification(
        id: 'plafond_${over ? 'depasse' : 'proche'}_${budget.category}_$key',
        title: over
            ? 'Plafond $span atteint : ${budget.title}'
            : 'Plafond $span bientôt atteint : ${budget.title}',
        message: 'Tu as dépensé ${NotificationService.money(spent / 100)} '
            'pour un plafond de '
            '${NotificationService.money(budget.amountCents / 100)}.',
        severity:
            over ? NotificationSeverity.critical : NotificationSeverity.warning,
        createdAt: now,
        pageIndex: NotificationService.pageBudget,
      ));
    }
    return notifications;
  }

  /// Alerte sur un solde mensuel négatif.
  ///
  /// Sans revenu déclaré, le solde est mécaniquement négatif et l'alerte
  /// n'aurait aucun sens : la règle est donc muette.
  static List<BudgetNotification> checkNegativeBalance({
    required double income,
    required double expenses,
    required DateTime now,
  }) {
    if (income <= 0 || expenses <= income) return const [];

    return [
      BudgetNotification(
        id: 'solde_negatif_${now.year}-${now.month}',
        title: 'Solde négatif ce mois-ci',
        message:
            'Tes dépenses (${NotificationService.money(expenses)}) dépassent '
            'tes revenus (${NotificationService.money(income)}) de '
            '${NotificationService.money(expenses - income)}.',
        severity: NotificationSeverity.critical,
        createdAt: now,
        pageIndex: NotificationService.pageAssistant,
      ),
    ];
  }

  /// Dépense des deux derniers jours bien au-dessus des habitudes de sa
  /// catégorie (au moins cinq dépenses antérieures pour comparer).
  static List<BudgetNotification> checkUnusualAmounts({
    required List<Transaction> transactions,
    required DateTime now,
    double factor = 3,
  }) {
    final since = now.subtract(const Duration(days: 2));
    final result = <BudgetNotification>[];
    final expenses = [
      for (final t in transactions)
        if (!t.isDeleted && t.type == TransactionType.expense) t
    ];
    for (final t in expenses) {
      if (t.date.isBefore(since) || t.date.isAfter(now)) continue;
      final usual = [
        for (final o in expenses)
          if (o.id != t.id &&
              o.category == t.category &&
              o.date.isBefore(since))
            o.amountCents.abs()
      ]..sort();
      if (usual.length < 5) continue;
      final median = usual[usual.length ~/ 2];
      if (t.amountCents.abs() < median * factor) continue;
      result.add(BudgetNotification(
        id: 'inhabituel_${t.id}',
        title: 'Montant inhabituel : ${t.category}',
        message: '${NotificationService.money(t.amountCents.abs() / 100)} '
            'alors que tu y dépenses souvent autour de '
            '${NotificationService.money(median / 100)}. Est-ce bien toi ?',
        severity: NotificationSeverity.warning,
        createdAt: now,
        pageIndex: NotificationService.pageNotifications,
      ));
    }
    return result;
  }

  /// Prévient avant le dépassement, au rythme actuel.
  static List<BudgetNotification> checkForecast({
    required Map<String, double> spentByCategory,
    required Map<String, double> budgetByCategory,
    required DateTime now,
  }) {
    return [
      for (final e in budgetByCategory.entries)
        if (daysBeforeOverrun(spentByCategory[e.key] ?? 0, e.value, now)
            case final days?)
          BudgetNotification(
            id: 'prevision_${e.key}_${now.year}-${now.month}',
            title: 'Au rythme actuel : ${e.key}',
            message: 'Tu dépasserais ce budget dans $days jour(s).',
            severity: NotificationSeverity.warning,
            createdAt: now,
            pageIndex: NotificationService.pageBudget,
          ),
    ];
  }

  /// Propose de mettre le reste de côté dans les trois derniers jours du
  /// mois. Rien n'est déplacé automatiquement.
  static List<BudgetNotification> checkSurplus({
    required double globalBudget,
    required double expenses,
    required DateTime now,
  }) {
    final last = DateTime(now.year, now.month + 1, 0).day;
    final left = globalBudget - expenses;
    if (globalBudget <= 0 || left < 1 || now.day < last - 2) return const [];
    return [
      BudgetNotification(
        id: 'reste_${now.year}-${now.month}',
        title: 'Il te reste ${NotificationService.money(left)}',
        message: 'Tu peux les mettre de côté : fais un transfert vers ton '
            'épargne si tu le souhaites.',
        severity: NotificationSeverity.info,
        createdAt: now,
        pageIndex: NotificationService.pageBudget,
      ),
    ];
  }

  /// Prélèvements et dépenses récurrentes attendus dans les trois jours.
  static List<BudgetNotification> checkUpcoming({
    required List<RecurringTransaction> rules,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final out = <BudgetNotification>[];
    for (final r in rules) {
      if (!r.isActive || r.isDeleted || r.type != TransactionType.expense) {
        continue;
      }
      final next = r.nextGenerationDate.toLocal();
      final due = DateTime(next.year, next.month, next.day);
      final days = due.difference(today).inHours ~/ 24;
      if (days < 0 || days > 3) continue;
      final when = switch (days) {
        0 => 'aujourd’hui',
        1 => 'demain',
        _ => 'dans $days jours',
      };
      out.add(BudgetNotification(
        id: 'echeance_${r.id}_${due.toIso8601String().substring(0, 10)}',
        title: 'À venir $when : ${r.name}',
        message: '${NotificationService.money(r.amountCents.abs() / 100)} prévus.',
        severity: NotificationSeverity.info,
        createdAt: now,
        pageIndex: NotificationService.pageTransactions,
      ));
    }
    return out;
  }

  /// Abonnement qui augmente ou qui est prélevé deux fois : on compare le mois
  /// en cours aux mois précédents, pour le même libellé.
  static List<BudgetNotification> checkSubscriptions({
    required List<Transaction> transactions,
    required DateTime now,
  }) {
    final byMerchant = <String, List<Transaction>>{};
    for (final t in transactions) {
      if (t.type != TransactionType.expense || t.isDeleted) continue;
      final key = TransactionRuleService.normalizeMerchant(t.description);
      if (key.isEmpty) continue;
      byMerchant.putIfAbsent(key, () => []).add(t);
    }
    final month = now.year * 12 + now.month;
    int monthOf(Transaction t) => t.date.year * 12 + t.date.month;
    final out = <BudgetNotification>[];
    for (final entry in byMerchant.entries) {
      final current =
          entry.value.where((t) => monthOf(t) == month).toList();
      // Un abonnement : exactement un prélèvement pour chacun des trois mois
      // précédents, à montant stable.
      final before = <int>[];
      for (var m = month - 3; m < month; m++) {
        final inMonth = entry.value.where((t) => monthOf(t) == m).toList();
        if (inMonth.length == 1) before.add(inMonth.first.amountCents.abs());
      }
      if (current.isEmpty || before.length < 3) continue;
      before.sort();
      if (before.last - before.first > before.last * 0.05) continue;
      final usual = before[1];
      final latest = current.last.amountCents.abs();
      final name = current.last.description;
      final suffix = '${entry.key}_${now.year}-${now.month}';
      if (current.length > 1) {
        out.add(BudgetNotification(
          id: 'abonnement_double_$suffix',
          title: 'Prélevé ${current.length} fois ce mois-ci : $name',
          message: 'D’habitude une seule fois par mois.',
          severity: NotificationSeverity.warning,
          createdAt: now,
          pageIndex: NotificationService.pageTransactions,
        ));
      } else if (latest > usual * 1.05) {
        out.add(BudgetNotification(
          id: 'abonnement_hausse_$suffix',
          title: 'Prélèvement en hausse : $name',
          message: '${NotificationService.money(latest / 100)} au lieu de '
              '${NotificationService.money(usual / 100)}.',
          severity: NotificationSeverity.warning,
          createdAt: now,
          pageIndex: NotificationService.pageTransactions,
        ));
      }
    }
    return out;
  }

  /// Les prélèvements prévus sous sept jours dépassent l'argent disponible.
  static BudgetNotification? checkLowBalance({
    required int availableCents,
    required List<RecurringTransaction> rules,
    required DateTime now,
  }) {
    final today = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 7);
    var due = 0;
    for (final r in rules) {
      if (!r.isActive || r.isDeleted || r.type != TransactionType.expense) {
        continue;
      }
      final next = r.nextGenerationDate.toLocal();
      if (next.isBefore(today) || next.isAfter(end)) continue;
      due += r.amountCents.abs();
    }
    if (due == 0 || due <= availableCents) return null;
    return BudgetNotification(
      id: 'solde_bas_${end.toIso8601String().substring(0, 10)}',
      title: 'Solde trop bas pour les prochains prélèvements',
      message: '${NotificationService.money(due / 100)} prévus sous 7 jours, '
          '${NotificationService.money(availableCents / 100)} disponibles.',
      severity: NotificationSeverity.warning,
      createdAt: now,
      pageIndex: NotificationService.pageTransactions,
    );
  }

  /// Résumé des sept derniers jours complets, renouvelé chaque lundi.
  static BudgetNotification? checkWeekly({
    required List<Transaction> transactions,
    required DateTime now,
  }) {
    final monday = DateTime(now.year, now.month, now.day - (now.weekday - 1));
    int spent(DateTime from, DateTime to) => transactions
        .where((t) =>
            t.type == TransactionType.expense &&
            !t.isDeleted &&
            !t.date.isBefore(from) &&
            t.date.isBefore(to))
        .fold(0, (sum, t) => sum + t.amountCents.abs());
    DateTime back(int days) =>
        DateTime(monday.year, monday.month, monday.day - days);
    final last = spent(back(7), monday);
    if (last == 0) return null;
    final earlier = spent(back(14), back(7));
    return BudgetNotification(
      id: 'semaine_${monday.year}-${monday.month}-${monday.day}',
      title: 'Ta semaine : ${NotificationService.money(last / 100)} dépensés',
      message: earlier == 0
          ? 'Aucune dépense la semaine d’avant pour comparer.'
          : 'Semaine d’avant : ${NotificationService.money(earlier / 100)}.',
      severity: NotificationSeverity.info,
      createdAt: now,
      pageIndex: NotificationService.pageTransactions,
    );
  }

  /// Accords bancaires qui arrivent à échéance.
  static List<BudgetNotification> checkBankConsents({
    required List<BankConnection> connections,
    required DateTime now,
  }) {
    return [
      for (final c in connections)
        if (c.isConnected && c.renewalDueAt(now))
          BudgetNotification(
            id: 'accord_banque_${c.id}_${c.consentRenewalDate!.toIso8601String().substring(0, 10)}',
            title: 'Accord bancaire à renouveler',
            message: 'Ta banque va redemander ton accord : reconnecte-la '
                'depuis la page Banque.',
            severity: NotificationSeverity.warning,
            createdAt: now,
            pageIndex: NotificationService.pageNotifications,
          ),
    ];
  }

  /// Comptes à découvert au-delà de ce qui est autorisé (une alerte par mois).
  /// Découvert probable avant la fin du mois, au vu des opérations prévues.
  static List<BudgetNotification> checkMonthOutlook({
    required MonthOutlook outlook,
    required DateTime now,
  }) {
    final day = outlook.overdraftOn;
    if (day == null) return const [];
    return [
      BudgetNotification(
        id: 'decouvert_prevu_${now.year}-${now.month}',
        title: 'Découvert probable vers le ${day.day}/${day.month}',
        message: 'D’après tes opérations prévues. Ce n’est qu’une estimation.',
        severity: NotificationSeverity.warning,
        createdAt: now,
        pageIndex: NotificationService.pageTransactions,
      ),
    ];
  }

  /// Agios et frais bancaires récents, expliqués en clair.
  static List<BudgetNotification> checkBankFees({
    required List<Transaction> transactions,
    required DateTime now,
  }) {
    return [
      for (final t in recentBankFees(transactions: transactions, now: now))
        BudgetNotification(
          id: 'frais_${t.id}',
          title: 'Frais bancaires : '
              '${NotificationService.money(t.amountCents.abs() / 100)}',
          message: '« ${t.description} ». Ta banque peut souvent les annuler '
              'si tu le demandes.',
          severity: NotificationSeverity.warning,
          createdAt: now,
          pageIndex: NotificationService.pageTransactions,
        ),
    ];
  }

  /// Remboursements attendus : reçu, ou toujours absent après 30 jours.
  static List<BudgetNotification> checkRefunds({
    required List<Transaction> transactions,
    required DateTime now,
  }) {
    return [
      for (final r in expectedRefunds(transactions: transactions, now: now))
        if (r.state != RefundState.waiting)
          BudgetNotification(
            id: 'remboursement_${r.state.name}_${r.expense.id}',
            title: r.state == RefundState.received
                ? 'Remboursement reçu : ${r.expense.description}'
                : 'Remboursement toujours absent : ${r.expense.description}',
            message: '${NotificationService.money(r.expense.amountCents.abs() / 100)} '
                'attendus depuis le ${r.expense.date.day}/${r.expense.date.month}.',
            severity: r.state == RefundState.received
                ? NotificationSeverity.info
                : NotificationSeverity.warning,
            createdAt: now,
            pageIndex: NotificationService.pageTransactions,
          ),
    ];
  }

  /// Rappel demandé sur des comptes entre amis pas encore soldés.
  static List<BudgetNotification> checkFriends({
    required List<SharedExpense> expenses,
    required DateTime now,
  }) {
    final due = [
      for (final e in expenses)
        if (e.remindOn != null && !e.remindOn!.isAfter(now)) e
    ];
    final transfers = settleUp(expenses);
    if (due.isEmpty || transfers.isEmpty) return const [];
    final t = transfers.first;
    return [
      BudgetNotification(
        id: 'amis_${due.last.id}',
        title: 'Comptes entre amis à régler',
        message: '${t.from} doit ${NotificationService.money(t.cents / 100)} '
            'à ${t.to}'
            '${transfers.length > 1 ? ' (et ${transfers.length - 1} autre)' : ''}.',
        severity: NotificationSeverity.info,
        createdAt: now,
        pageIndex: NotificationService.pageNotifications,
      ),
    ];
  }

  static List<BudgetNotification> checkOverdrafts({
    required List<({String id, String name, int balanceCents, int overdraftCents})>
        accounts,
    required DateTime now,
  }) {
    return [
      for (final a in accounts)
        if (a.balanceCents < -a.overdraftCents)
          BudgetNotification(
            id: 'decouvert_${a.id}_${now.year}-${now.month}',
            title: 'Découvert dépassé : ${a.name}',
            message: 'Solde de '
                '${NotificationService.money(a.balanceCents / 100)} pour un '
                'découvert autorisé de '
                '${NotificationService.money(a.overdraftCents / 100)}.',
            severity: NotificationSeverity.critical,
            createdAt: now,
            pageIndex: NotificationService.pageAssistant,
          ),
    ];
  }

  /// Signale les objectifs atteints ou presque atteints.
  static List<BudgetNotification> checkGoals({
    required List<({String name, double targetEuros, double savedEuros})> goals,
    required DateTime now,
  }) {
    final notifications = <BudgetNotification>[];

    for (final goal in goals) {
      if (goal.targetEuros <= 0) continue;

      final ratio = goal.savedEuros / goal.targetEuros;

      if (ratio >= 1) {
        notifications.add(
          BudgetNotification(
            id: 'objectif_atteint_${goal.name}',
            title: 'Objectif atteint : ${goal.name}',
            message:
                'Tu as épargné les ${NotificationService.money(goal.targetEuros)} '
                'pour « ${goal.name} ».',
            severity: NotificationSeverity.info,
            createdAt: now,
            pageIndex: NotificationService.pageGoals,
          ),
        );
      } else if (ratio >= 0.8) {
        notifications.add(
          BudgetNotification(
            id: 'objectif_proche_${goal.name}',
            title: 'Objectif presque atteint : ${goal.name}',
            message:
                '${(ratio * 100).round()} % de « ${goal.name} » épargnés '
                '(${NotificationService.money(goal.savedEuros)} / '
                '${NotificationService.money(goal.targetEuros)}).',
            severity: NotificationSeverity.warning,
            createdAt: now,
            pageIndex: NotificationService.pageGoals,
          ),
        );
      }
    }

    return notifications;
  }
}

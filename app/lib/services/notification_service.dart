import '../models/money.dart';
import '../models/period_budget.dart';
import '../models/transaction.dart';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';
import 'crypto_service.dart';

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
  goals('Objectifs d’épargne');

  const NotificationKind(this.label);

  final String label;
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
      final monday = DateTime(now.year, now.month, now.day - now.weekday + 1);
      final key = weekly
          ? 'semaine_${monday.year}-${monday.month}-${monday.day}'
          : 'annee_${now.year}';
      final span = weekly ? 'de la semaine' : 'de l’année';
      final over = ratio >= 1;
      notifications.add(BudgetNotification(
        id: 'plafond_${over ? 'depasse' : 'proche'}_${budget.category}_$key',
        title: over
            ? 'Plafond $span atteint : ${budget.category}'
            : 'Plafond $span bientôt atteint : ${budget.category}',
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

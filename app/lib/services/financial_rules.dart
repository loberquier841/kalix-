/// Règles financières partagées TENΛ — projection pure, entiers uniquement.
///
/// Référence exécutable côté Flutter (macOS, Windows, Linux, Android, iOS) des
/// règles validées côté TypeScript dans
/// `packages/core/src/parity/financialRules.ts`. Les deux implémentations sont
/// vérifiées par le même fichier de cas :
/// `packages/core/src/parity/__fixtures__/financial-rules-cases.json`.
///
/// Conventions explicites :
/// - Flutter stocke une **magnitude positive** + un [FinancialTransactionType].
/// - Le Core TypeScript stocke un montant **signé** (dépense < 0, revenu > 0).
/// - Les agrégats travaillent sur des magnitudes + type, ce qui évite toute
///   ambiguïté de signe. [FinancialRules.normalizeCoreTransaction] fait la
///   conversion depuis le stockage signé.
/// - Tous les résultats sont des entiers de centimes. Aucun `double` n'est
///   introduit : les pourcentages sont des entiers tronqués.
/// - Les transactions supprimées (`isDeleted`) sont toujours exclues, y compris
///   des budgets, des catégories et des objectifs.
library;

enum FinancialTransactionType {
  income,
  expense,
  transfer;

  static FinancialTransactionType parse(String? value) {
    switch (value) {
      case 'income':
        return FinancialTransactionType.income;
      case 'transfer':
        return FinancialTransactionType.transfer;
      default:
        return FinancialTransactionType.expense;
    }
  }
}

class FinancialPeriod {
  final int year;
  final int month;

  const FinancialPeriod({required this.year, required this.month});

  factory FinancialPeriod.fromJson(Map<String, dynamic> json) => FinancialPeriod(
        year: (json['year'] as num).toInt(),
        month: (json['month'] as num).toInt(),
      );
}

class NormalizedTransaction {
  final String id;
  final String familyId;
  final int amountCents; // magnitude >= 0
  final FinancialTransactionType type;
  final bool isDeleted;
  final String? categoryId;
  final String? personId;
  final String date; // ISO

  const NormalizedTransaction({
    required this.id,
    required this.familyId,
    required this.amountCents,
    required this.type,
    required this.isDeleted,
    this.categoryId,
    this.personId,
    required this.date,
  });

  factory NormalizedTransaction.fromJson(Map<String, dynamic> json) => NormalizedTransaction(
        id: json['id'].toString(),
        familyId: (json['familyId'] ?? 'local').toString(),
        amountCents: (json['amountCents'] as num).toInt().abs(),
        type: FinancialTransactionType.parse(json['type'] as String?),
        isDeleted: json['isDeleted'] == true,
        categoryId: json['categoryId']?.toString(),
        personId: json['personId']?.toString(),
        date: (json['date'] ?? json['bookingDate'] ?? '').toString(),
      );
}

class NormalizedBudget {
  final String id;
  final String familyId;
  final String type; // annual | monthly
  final int year;
  final int? month;
  final String? categoryId;
  final String? personId;
  final int amountCents;

  const NormalizedBudget({
    required this.id,
    required this.familyId,
    required this.type,
    required this.year,
    this.month,
    this.categoryId,
    this.personId,
    required this.amountCents,
  });

  factory NormalizedBudget.fromJson(Map<String, dynamic> json) => NormalizedBudget(
        id: json['id'].toString(),
        familyId: (json['familyId'] ?? 'local').toString(),
        type: (json['type'] ?? 'monthly').toString(),
        year: (json['year'] as num).toInt(),
        month: (json['month'] as num?)?.toInt(),
        categoryId: json['categoryId']?.toString(),
        personId: json['personId']?.toString(),
        amountCents: (json['amountCents'] as num).toInt(),
      );
}

class NormalizedGoal {
  final String id;
  final String familyId;
  final int targetCents;
  final int currentCents;
  final bool isDeleted;

  const NormalizedGoal({
    required this.id,
    required this.familyId,
    required this.targetCents,
    required this.currentCents,
    required this.isDeleted,
  });

  factory NormalizedGoal.fromJson(Map<String, dynamic> json) => NormalizedGoal(
        id: json['id'].toString(),
        familyId: (json['familyId'] ?? 'local').toString(),
        targetCents: (json['targetCents'] as num).toInt(),
        currentCents: (json['currentCents'] as num).toInt(),
        isDeleted: json['isDeleted'] == true,
      );
}

class BalanceSummary {
  final int incomeCents;
  final int expensesCents;
  final int balanceCents;
  final int transferCents;
  final int transactionCount;
  final int excludedDeletedCount;
  final int excludedOtherPeriodCount;
  final int excludedOtherFamilyCount;

  const BalanceSummary({
    required this.incomeCents,
    required this.expensesCents,
    required this.balanceCents,
    required this.transferCents,
    required this.transactionCount,
    required this.excludedDeletedCount,
    required this.excludedOtherPeriodCount,
    required this.excludedOtherFamilyCount,
  });

  Map<String, dynamic> toJson() => {
        'incomeCents': incomeCents,
        'expensesCents': expensesCents,
        'balanceCents': balanceCents,
        'transferCents': transferCents,
        'transactionCount': transactionCount,
        'excludedDeletedCount': excludedDeletedCount,
        'excludedOtherPeriodCount': excludedOtherPeriodCount,
        'excludedOtherFamilyCount': excludedOtherFamilyCount,
      };
}

class BudgetUsage {
  final String id;
  final int budgetedCents;
  final int spentCents;
  final int remainingCents;
  final int percentInt;
  final String status; // ok | warning | over | unset

  const BudgetUsage({
    required this.id,
    required this.budgetedCents,
    required this.spentCents,
    required this.remainingCents,
    required this.percentInt,
    required this.status,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'budgetedCents': budgetedCents,
        'spentCents': spentCents,
        'remainingCents': remainingCents,
        'percentInt': percentInt,
        'status': status,
      };
}

class GoalProgress {
  final String id;
  final int targetCents;
  final int currentCents;
  final int remainingCents;
  final int percentInt;
  final bool isExceeded;

  const GoalProgress({
    required this.id,
    required this.targetCents,
    required this.currentCents,
    required this.remainingCents,
    required this.percentInt,
    required this.isExceeded,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'targetCents': targetCents,
        'currentCents': currentCents,
        'remainingCents': remainingCents,
        'percentInt': percentInt,
        'isExceeded': isExceeded,
      };
}

class FinancialSnapshot {
  final BalanceSummary balance;
  final Map<String, int> spendingByCategory;
  final Map<String, int> spendingByPerson;
  final List<BudgetUsage> budgetUsage;
  final List<GoalProgress> goalProgress;

  const FinancialSnapshot({
    required this.balance,
    required this.spendingByCategory,
    required this.spendingByPerson,
    required this.budgetUsage,
    required this.goalProgress,
  });
}

class FinancialRules {
  static const String uncategorized = 'Autre';
  static const String noPerson = '__none__';

  static ({int year, int month}) dateParts(String value) {
    final match = RegExp(r'^(\d{4})-(\d{2})').firstMatch(value);
    if (match != null) {
      return (year: int.parse(match.group(1)!), month: int.parse(match.group(2)!));
    }
    final parsed = DateTime.tryParse(value);
    if (parsed == null) return (year: 0, month: 0);
    return (year: parsed.year, month: parsed.month);
  }

  static bool _sameMonth(String value, FinancialPeriod period) {
    final parts = dateParts(value);
    return parts.year == period.year && parts.month == period.month;
  }

  static bool _sameYear(String value, int year) => dateParts(value).year == year;

  /// Convertit une transaction Core (montant signé) vers la forme normalisée.
  static NormalizedTransaction normalizeCoreTransaction(Map<String, dynamic> input) {
    final signed = (input['amountCents'] as num?)?.toInt() ?? 0;
    final explicitType = input['type'] as String?;
    final FinancialTransactionType type;
    if (explicitType == 'transfer') {
      type = FinancialTransactionType.transfer;
    } else if (explicitType == 'income') {
      type = FinancialTransactionType.income;
    } else if (explicitType == 'expense') {
      type = FinancialTransactionType.expense;
    } else if (signed > 0) {
      type = FinancialTransactionType.income;
    } else {
      type = FinancialTransactionType.expense;
    }
    return NormalizedTransaction(
      id: input['id'].toString(),
      familyId: (input['familyId'] ?? 'local').toString(),
      amountCents: signed.abs(),
      type: type,
      isDeleted: input['isDeleted'] == true,
      categoryId: input['categoryId']?.toString(),
      personId: input['personId']?.toString(),
      date: (input['date'] ?? input['bookingDate'] ?? '').toString(),
    );
  }

  /// Convertit une transaction Flutter (magnitude + type) vers la forme normalisée.
  static NormalizedTransaction normalizeFlutterTransaction(Map<String, dynamic> input) {
    return NormalizedTransaction.fromJson(input);
  }

  static BalanceSummary computeBalance({
    required String familyId,
    required FinancialPeriod period,
    required List<NormalizedTransaction> transactions,
  }) {
    var incomeCents = 0;
    var expensesCents = 0;
    var transferCents = 0;
    var transactionCount = 0;
    var excludedDeletedCount = 0;
    var excludedOtherPeriodCount = 0;
    var excludedOtherFamilyCount = 0;

    for (final tx in transactions) {
      if (tx.familyId != familyId) {
        excludedOtherFamilyCount += 1;
        continue;
      }
      if (!_sameMonth(tx.date, period)) {
        excludedOtherPeriodCount += 1;
        continue;
      }
      if (tx.isDeleted) {
        excludedDeletedCount += 1;
        continue;
      }
      transactionCount += 1;
      switch (tx.type) {
        case FinancialTransactionType.income:
          incomeCents += tx.amountCents;
        case FinancialTransactionType.expense:
          expensesCents += tx.amountCents;
        case FinancialTransactionType.transfer:
          transferCents += tx.amountCents;
      }
    }

    return BalanceSummary(
      incomeCents: incomeCents,
      expensesCents: expensesCents,
      balanceCents: incomeCents - expensesCents,
      transferCents: transferCents,
      transactionCount: transactionCount,
      excludedDeletedCount: excludedDeletedCount,
      excludedOtherPeriodCount: excludedOtherPeriodCount,
      excludedOtherFamilyCount: excludedOtherFamilyCount,
    );
  }

  static Map<String, int> computeSpendingByCategory({
    required String familyId,
    required FinancialPeriod period,
    required List<NormalizedTransaction> transactions,
  }) {
    final result = <String, int>{};
    for (final tx in transactions) {
      if (tx.familyId != familyId || tx.isDeleted) continue;
      if (tx.type != FinancialTransactionType.expense) continue;
      if (!_sameMonth(tx.date, period)) continue;
      final key = (tx.categoryId != null && tx.categoryId!.trim().isNotEmpty)
          ? tx.categoryId!
          : uncategorized;
      result[key] = (result[key] ?? 0) + tx.amountCents;
    }
    return result;
  }

  static Map<String, int> computeSpendingByPerson({
    required String familyId,
    required FinancialPeriod period,
    required List<NormalizedTransaction> transactions,
  }) {
    final result = <String, int>{};
    for (final tx in transactions) {
      if (tx.familyId != familyId || tx.isDeleted) continue;
      if (tx.type != FinancialTransactionType.expense) continue;
      if (!_sameMonth(tx.date, period)) continue;
      final key = (tx.personId != null && tx.personId!.trim().isNotEmpty) ? tx.personId! : noPerson;
      result[key] = (result[key] ?? 0) + tx.amountCents;
    }
    return result;
  }

  static String budgetStatus(int spentCents, int budgetedCents) {
    if (budgetedCents <= 0) return 'unset';
    if (spentCents >= budgetedCents) return 'over';
    final percent = (spentCents * 100) ~/ budgetedCents;
    if (percent >= 80) return 'warning';
    return 'ok';
  }

  static List<BudgetUsage> computeBudgetUsage({
    required String familyId,
    required FinancialPeriod period,
    required List<NormalizedTransaction> transactions,
    required List<NormalizedBudget> budgets,
  }) {
    final result = <BudgetUsage>[];
    for (final budget in budgets) {
      if (budget.familyId != familyId) continue;
      final inPeriod = budget.type == 'monthly'
          ? budget.year == period.year && budget.month == period.month
          : budget.year == period.year;
      if (!inPeriod) continue;

      var spentCents = 0;
      for (final tx in transactions) {
        if (tx.familyId != familyId || tx.isDeleted) continue;
        if (tx.type != FinancialTransactionType.expense) continue;
        final inScope = budget.type == 'monthly'
            ? _sameMonth(tx.date, period)
            : _sameYear(tx.date, period.year);
        if (!inScope) continue;
        if (budget.categoryId != null && tx.categoryId != budget.categoryId) continue;
        if (budget.personId != null && tx.personId != budget.personId) continue;
        spentCents += tx.amountCents;
      }

      result.add(BudgetUsage(
        id: budget.id,
        budgetedCents: budget.amountCents,
        spentCents: spentCents,
        remainingCents: budget.amountCents - spentCents,
        percentInt: budget.amountCents > 0 ? (spentCents * 100) ~/ budget.amountCents : 0,
        status: budgetStatus(spentCents, budget.amountCents),
      ));
    }
    return result;
  }

  static List<GoalProgress> computeGoalProgress({
    required String familyId,
    required List<NormalizedGoal> goals,
  }) {
    return goals
        .where((goal) => goal.familyId == familyId && !goal.isDeleted)
        .map((goal) => GoalProgress(
              id: goal.id,
              targetCents: goal.targetCents,
              currentCents: goal.currentCents,
              remainingCents: goal.targetCents - goal.currentCents,
              percentInt: goal.targetCents > 0
                  ? (goal.currentCents * 100) ~/ goal.targetCents
                  : 0,
              isExceeded: goal.currentCents > goal.targetCents,
            ))
        .toList();
  }

  /// Calcule l'instantané complet partagé par toutes les plateformes.
  static FinancialSnapshot computeSnapshot({
    required String familyId,
    required FinancialPeriod period,
    required List<NormalizedTransaction> transactions,
    List<NormalizedBudget> budgets = const [],
    List<NormalizedGoal> goals = const [],
  }) {
    return FinancialSnapshot(
      balance: computeBalance(familyId: familyId, period: period, transactions: transactions),
      spendingByCategory:
          computeSpendingByCategory(familyId: familyId, period: period, transactions: transactions),
      spendingByPerson:
          computeSpendingByPerson(familyId: familyId, period: period, transactions: transactions),
      budgetUsage: computeBudgetUsage(
        familyId: familyId,
        period: period,
        transactions: transactions,
        budgets: budgets,
      ),
      goalProgress: computeGoalProgress(familyId: familyId, goals: goals),
    );
  }
}

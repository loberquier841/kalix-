import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/financial_rules.dart';

/// Vérifie que les règles financières Flutter produisent **exactement** les
/// mêmes résultats entiers que le Core TypeScript pour le même jeu de données.
///
/// Le fichier de cas est partagé par les deux piles :
/// `packages/core/src/parity/__fixtures__/financial-rules-cases.json`.
void main() {
  late Map<String, dynamic> fixture;

  setUpAll(() {
    final file = File('test/fixtures/parity/financial-rules-cases.json');
    expect(file.existsSync(), isTrue, reason: 'Fixture partagée absente: ${file.path}');
    fixture = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
  });

  FinancialSnapshot snapshot() {
    final period = FinancialPeriod.fromJson(fixture['period'] as Map<String, dynamic>);
    final transactions = (fixture['transactions'] as List)
        .map((raw) => NormalizedTransaction.fromJson(raw as Map<String, dynamic>))
        .toList();
    final budgets = (fixture['budgets'] as List)
        .map((raw) => NormalizedBudget.fromJson(raw as Map<String, dynamic>))
        .toList();
    final goals = (fixture['goals'] as List)
        .map((raw) => NormalizedGoal.fromJson(raw as Map<String, dynamic>))
        .toList();
    return FinancialRules.computeSnapshot(
      familyId: fixture['familyId'] as String,
      period: period,
      transactions: transactions,
      budgets: budgets,
      goals: goals,
    );
  }

  test('produit exactement les résultats attendus par la fixture commune', () {
    final expected = fixture['expected'] as Map<String, dynamic>;
    final result = snapshot();

    expect(result.balance.toJson(), {
      'incomeCents': expected['incomeCents'],
      'expensesCents': expected['expensesCents'],
      'balanceCents': expected['balanceCents'],
      'transferCents': expected['transferCents'],
      'transactionCount': expected['transactionCount'],
      'excludedDeletedCount': expected['excludedDeletedCount'],
      'excludedOtherPeriodCount': expected['excludedOtherPeriodCount'],
      'excludedOtherFamilyCount': expected['excludedOtherFamilyCount'],
    });
    expect(result.spendingByCategory, expected['spendingByCategory']);
    expect(result.spendingByPerson, expected['spendingByPerson']);
    expect(result.budgetUsage.map((b) => b.toJson()).toList(), expected['budgetUsage']);
    expect(result.goalProgress.map((g) => g.toJson()).toList(), expected['goalProgress']);
  });

  test('exclut les transactions supprimées des soldes et des budgets', () {
    final result = snapshot();
    expect(result.balance.excludedDeletedCount, 1);
    expect(result.spendingByCategory['food'], 4250); // 9999 supprimé exclu
    expect(
      result.budgetUsage.firstWhere((b) => b.id == 'bud_food').spentCents,
      4250,
    );
  });

  test('normalise Flutter et le Core vers la même représentation', () {
    final flutter = FinancialRules.normalizeFlutterTransaction({
      'id': 'tx_same',
      'familyId': 'family-parity',
      'amountCents': 4250,
      'type': 'expense',
      'isDeleted': false,
      'categoryId': 'food',
      'personId': 'p1',
      'date': '2026-11-02T00:00:00.000Z',
    });
    final core = FinancialRules.normalizeCoreTransaction({
      'id': 'tx_same',
      'familyId': 'family-parity',
      'amountCents': -4250,
      'isDeleted': false,
      'categoryId': 'food',
      'personId': 'p1',
      'date': '2026-11-02T00:00:00.000Z',
    });
    expect(flutter.amountCents, core.amountCents);
    expect(flutter.type, core.type);
    expect(flutter.isDeleted, core.isDeleted);
    expect(flutter.categoryId, core.categoryId);
    expect(flutter.personId, core.personId);
  });
}

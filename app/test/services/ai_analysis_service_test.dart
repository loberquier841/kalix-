import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/ai_analysis_service.dart';

Transaction _tx({
  required String id,
  required double amount,
  required DateTime date,
  TransactionType type = TransactionType.expense,
  String description = 'Test',
  String category = 'Courses',
}) {
  return Transaction(
    id: id,
    amount: amount,
    category: category,
    description: description,
    date: date,
    type: type,
  );
}

void main() {
  group('AiAnalysisService', () {
    test('signale l’absence de données sans inventer de constat', () {
      final analysis = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: const [],
      );

      expect(analysis.hasData, isFalse);
      expect(analysis.insights, isEmpty);
      expect(analysis.recurring, isEmpty);
      expect(analysis.potentialSavingsCents, 0);
    });

    test('calcule le bilan réel du mois demandé', () {
      final analysis = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: [
          _tx(
            id: 'income',
            amount: 2500,
            date: DateTime(2026, 3, 1),
            type: TransactionType.income,
            category: 'Salaire',
          ),
          _tx(id: 'food', amount: 400, date: DateTime(2026, 3, 4)),
          _tx(id: 'rent', amount: 700, date: DateTime(2026, 3, 5)),
          // Avril ne doit pas polluer le mois de mars.
          _tx(id: 'april', amount: 999, date: DateTime(2026, 4, 2)),
        ],
      );

      expect(analysis.report.income, 2500);
      expect(analysis.report.expenses, 1100);
      expect(analysis.report.balance, 1400);
      expect(analysis.hasData, isTrue);
    });

    test('détecte une dépense récurrente sur deux mois distincts', () {
      final analysis = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: [
          _tx(
            id: 'netflix-feb',
            amount: 15.49,
            date: DateTime(2026, 2, 12),
            description: 'NETFLIX',
            category: 'Abonnements',
          ),
          _tx(
            id: 'netflix-mar',
            amount: 15.49,
            date: DateTime(2026, 3, 12),
            description: 'NETFLIX',
            category: 'Abonnements',
          ),
          _tx(
            id: 'one-off',
            amount: 15.49,
            date: DateTime(2026, 3, 13),
            description: 'Achat unique',
            category: 'Loisirs',
          ),
        ],
      );

      expect(analysis.recurring, hasLength(1));
      expect(analysis.recurring.single.label, 'NETFLIX');
      expect(analysis.recurring.single.occurrences, 2);
      // 15,49 € -> 1 549 centimes par mois.
      expect(analysis.recurring.single.monthlyCents, 1549);
      expect(analysis.recurringMonthlyCents, 1549);
    });

    test('propose une économie de 10 % sur le poste principal', () {
      final analysis = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: [
          _tx(
            id: 'travel',
            amount: 800,
            date: DateTime(2026, 3, 1),
            category: 'Voyages',
          ),
          _tx(id: 'food', amount: 200, date: DateTime(2026, 3, 2)),
        ],
      );

      expect(analysis.report.topCategories.first.category, 'Voyages');
      expect(analysis.potentialSavingsCents, 8000);
    });

    test('pénalise un solde négatif et un budget dépassé', () {
      final healthy = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: [
          _tx(
            id: 'income',
            amount: 3000,
            date: DateTime(2026, 3, 1),
            type: TransactionType.income,
            category: 'Salaire',
          ),
          _tx(id: 'expense', amount: 900, date: DateTime(2026, 3, 2)),
        ],
        globalBudget: 2000,
      );

      final fragile = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: [
          _tx(
            id: 'income',
            amount: 1000,
            date: DateTime(2026, 3, 1),
            type: TransactionType.income,
            category: 'Salaire',
          ),
          _tx(id: 'expense', amount: 1500, date: DateTime(2026, 3, 2)),
        ],
        globalBudget: 1000,
      );

      expect(healthy.healthScore, greaterThan(fragile.healthScore));
      expect(fragile.report.balance, lessThan(0));
      expect(fragile.budgetUsage, greaterThan(1));
      expect(fragile.health, isNot(FinancialHealth.solid));
    });

    test('ignore un budget nul ou négatif', () {
      final analysis = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: [
          _tx(id: 'a', amount: 100, date: DateTime(2026, 3, 1)),
        ],
        globalBudget: 0,
      );

      expect(analysis.globalBudget, isNull);
      expect(analysis.budgetUsage, isNull);
      expect(analysis.budgetRemaining, isNull);
    });

    test('un remboursement du mois précédent est compté comme un revenu, pas ignoré', () {
      final analysis = AiAnalysisService.build(
        month: DateTime(2026, 3),
        transactions: [
          _tx(
            id: 'refund_feb',
            amount: 300,
            date: DateTime(2026, 2, 15),
            type: TransactionType.refund,
          ),
          _tx(id: 'mars', amount: 50, date: DateTime(2026, 3, 1)),
        ],
      );

      expect(analysis.report.previousIncome, 300);
    });
  });
}

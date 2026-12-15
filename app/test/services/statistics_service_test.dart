import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/statistics_service.dart';

/// `StatisticsService` n'avait aucun test (signalé dans
/// docs/FUNCTIONAL_CATALOGUE.md, KALIX-F07651–07700) alors qu'il est utilisé
/// par la page Statistiques et, depuis le 2026-12-15, par la carte
/// « Prévisions de fin de mois » du tableau de bord.
void main() {
  group('daysInMonth', () {
    test('années bissextiles : février compte 29 jours', () {
      expect(StatisticsService.daysInMonth(DateTime(2024, 2)), 29);
      expect(StatisticsService.daysInMonth(DateTime(2028, 2)), 29);
    });

    test('années non bissextiles : février compte 28 jours', () {
      expect(StatisticsService.daysInMonth(DateTime(2025, 2)), 28);
      expect(StatisticsService.daysInMonth(DateTime(2100, 2)), 28);
    });

    test('décembre compte 31 jours sans déborder sur janvier suivant', () {
      expect(StatisticsService.daysInMonth(DateTime(2026, 12)), 31);
    });
  });

  group('monthKey / monthFromKey', () {
    test('aller-retour stable autour du changement d\'année (décembre → janvier)', () {
      final december = DateTime(2025, 12);
      final key = StatisticsService.monthKey(december);
      final roundTrip = StatisticsService.monthFromKey(key);
      expect(roundTrip.year, 2025);
      expect(roundTrip.month, 12);
    });

    test('monthLabel affiche bien "12/25" pour décembre 2025, pas "0/26"', () {
      final key = StatisticsService.monthKey(DateTime(2025, 12));
      expect(StatisticsService.monthLabel(key), '12/25');
    });
  });

  group('elapsedDays', () {
    test('mois en cours : jours écoulés = jour du mois (aujourd\'hui inclus)', () {
      final now = DateTime(2026, 6, 15);
      expect(StatisticsService.elapsedDays(DateTime(2026, 6), now: now), 15);
    });

    test('mois passé : tous les jours sont comptés comme écoulés', () {
      final now = DateTime(2026, 6, 15);
      expect(StatisticsService.elapsedDays(DateTime(2026, 5), now: now), 31);
    });

    test('mois futur : aucun jour écoulé', () {
      final now = DateTime(2026, 6, 15);
      expect(StatisticsService.elapsedDays(DateTime(2026, 7), now: now), 0);
    });
  });

  group('projectMonth', () {
    test('mois futur : statut noData, rien n\'est inventé', () {
      final projection = StatisticsService.projectMonth(
        month: DateTime(2026, 7),
        incomeCents: 0,
        expenseCents: 0,
        now: DateTime(2026, 6, 15),
      );
      expect(projection.status, ProjectionStatus.noData);
      expect(projection.elapsedDays, 0);
    });

    test('mois échu : statut realized, montants projetés = montants réalisés', () {
      final projection = StatisticsService.projectMonth(
        month: DateTime(2026, 5),
        incomeCents: 300000,
        expenseCents: 150000,
        now: DateTime(2026, 6, 15),
      );
      expect(projection.status, ProjectionStatus.realized);
      expect(projection.projectedIncomeCents, 300000);
      expect(projection.projectedExpenseCents, 150000);
      expect(projection.balanceCents, 150000);
    });

    test('mois en cours : extrapolation sur la moyenne journalière écoulée', () {
      // 10 jours écoulés sur un mois de 30 (juin) : 150000 centimes de
      // dépenses réalisées projetées sur 30 jours = 450000.
      final projection = StatisticsService.projectMonth(
        month: DateTime(2026, 6),
        incomeCents: 0,
        expenseCents: 150000,
        now: DateTime(2026, 6, 10),
      );
      expect(projection.status, ProjectionStatus.projected);
      expect(projection.elapsedDays, 10);
      expect(projection.totalDays, 30);
      expect(projection.projectedExpenseCents, 450000);
    });

    test('mois en cours sur février bissextile : projection sur 29 jours', () {
      final projection = StatisticsService.projectMonth(
        month: DateTime(2024, 2),
        incomeCents: 0,
        expenseCents: 290000,
        now: DateTime(2024, 2, 10),
      );
      expect(projection.totalDays, 29);
      expect(projection.projectedExpenseCents, 290000 ~/ 10 * 29);
    });
  });

  group('savingsRate', () {
    test('revenus nuls : taux à 0, pas de division par zéro', () {
      expect(StatisticsService.savingsRate(0, 10000), 0);
    });

    test('formule canonique (revenus - dépenses) / revenus', () {
      expect(StatisticsService.savingsRate(100000, 70000), closeTo(0.3, 1e-9));
    });

    test('MonthProjection.savingsRate est cohérent avec StatisticsService.savingsRate', () {
      final projection = StatisticsService.projectMonth(
        month: DateTime(2026, 5),
        incomeCents: 100000,
        expenseCents: 70000,
        now: DateTime(2026, 6, 1),
      );
      expect(
        projection.savingsRate,
        StatisticsService.savingsRate(100000, 70000),
      );
    });
  });
}

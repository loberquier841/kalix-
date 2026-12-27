import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/recurring_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  RecurringTransaction rule(int inDays) => RecurringTransaction(
        id: 'r$inDays',
        name: 'Loyer',
        amountCents: 50000,
        category: 'Logement',
        type: TransactionType.expense,
        frequency: RecurrenceFrequency.monthly,
        startDate: DateTime(2026, 1, 1),
        nextGenerationDate: DateTime(2026, 6, 10 + inDays),
        userId: 'primary',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
      );

  test('seules les échéances des trois prochains jours sont signalées', () {
    final out = NotificationRules.checkUpcoming(
        rules: [rule(-1), rule(0), rule(1), rule(3), rule(4)],
        now: DateTime(2026, 6, 10, 9));
    expect(out.map((n) => n.id.split('_')[1]), ['r0', 'r1', 'r3']);
    expect(out[1].title, 'À venir demain : Loyer');
  });

  test('les trois profils laissent passer des niveaux différents', () async {
    SharedPreferences.setMockInitialValues({});
    int count(AlertProfile p) =>
        NotificationSeverity.values.where(p.shows).length;
    expect([for (final p in AlertProfile.values) count(p)], [1, 2, 3]);
    expect(await NotificationService.profile(userId: 'x'), AlertProfile.all);
    await NotificationService.setProfile(AlertProfile.calm, userId: 'x');
    expect(await NotificationService.profile(userId: 'x'), AlertProfile.calm);
  });

  test('hausse et double prélèvement d’un abonnement sont signalés', () {
    Transaction pay(int month, int cents, {int day = 5, String d = 'Musique'}) =>
        Transaction(
            id: '$d$month$day',
            amountCents: cents,
            category: 'Loisirs',
            description: d,
            date: DateTime(2026, month, day),
            type: TransactionType.expense);
    List<String> ids(List<Transaction> t) => [
          for (final n in NotificationRules.checkSubscriptions(
              transactions: t, now: DateTime(2026, 6, 20)))
            n.id
        ];
    final base = [pay(3, 999), pay(4, 999), pay(5, 999)];
    expect(ids([...base, pay(6, 999)]), isEmpty);
    expect(ids([...base, pay(6, 1299)]).single, contains('hausse'));
    expect(ids([...base, pay(6, 999), pay(6, 999, day: 9)]).single,
        contains('double'));
    // Des courses, à montants variables, ne sont pas un abonnement.
    expect(ids([pay(3, 2000), pay(4, 5000), pay(5, 900), pay(6, 8000)]), isEmpty);
  });

  test('résumé de la semaine écoulée, comparée à la précédente', () {
    Transaction pay(int day, int cents) => Transaction(
        id: 'w$day',
        amountCents: cents,
        category: 'Courses',
        description: 'x',
        date: DateTime(2026, 6, day),
        type: TransactionType.expense);
    final now = DateTime(2026, 6, 17); // mercredi
    final n = NotificationRules.checkWeekly(
        transactions: [pay(2, 1000), pay(9, 2500), pay(16, 9999)], now: now)!;
    expect(n.id, 'semaine_2026-6-15');
    expect(n.title, contains('25'));
    expect(n.message, contains('10'));
    expect(
        NotificationRules.checkWeekly(transactions: [pay(16, 1)], now: now),
        isNull);
  });

  test('solde insuffisant avant les prélèvements de la semaine', () {
    final now = DateTime(2026, 6, 10, 9);
    BudgetNotification? check(int cents) => NotificationRules.checkLowBalance(
        availableCents: cents, rules: [rule(2), rule(30)], now: now);
    expect(check(60000), isNull);
    expect(check(20000)?.id, startsWith('solde_bas_'));
  });
}

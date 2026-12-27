import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/services/notification_service.dart';

void main() {
  final now = DateTime(2026, 12, 27);

  Account term() => Account(
        id: 't',
        name: 'Terme',
        type: AccountType.termDeposit,
        createdAt: now,
        updatedAt: now,
        maturityDate: DateTime(2027, 6, 1),
        lockedUntilMaturity: true,
      );

  test('détails de compte conservés par la synchronisation', () {
    final a = term().copyWith(coHolder: 'Sam', overdraftCents: 50000);
    final b = Account.fromJson(a.toJson());
    expect(b.coHolder, 'Sam');
    expect(b.overdraftCents, 50000);
    expect(b.lockedUntilMaturity, isTrue);
    // Modifier l'échéance ne perd pas les autres détails.
    expect(b.withTermDetails(now, 200).coHolder, 'Sam');
  });

  test('avertissement de retrait anticipé', () {
    expect(term().isLockedAt(now), isTrue);
    expect(term().isLockedAt(DateTime(2027, 7, 1)), isFalse);
  });

  test('alerte seulement au-delà du découvert autorisé', () {
    List<BudgetNotification> check(int balance) =>
        NotificationRules.checkOverdrafts(accounts: [
          (id: 'a', name: 'Courant', balanceCents: balance, overdraftCents: 50000),
        ], now: now);
    expect(check(-30000), isEmpty);
    expect(check(-60000), hasLength(1));
  });
}

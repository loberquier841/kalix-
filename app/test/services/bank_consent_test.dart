import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/banking/bank_connection.dart';
import 'package:kalix/services/notification_service.dart';

void main() {
  BankConnection connection(DateTime consented) => BankConnection(
        id: 'c',
        institutionId: 'i',
        providerId: 'bridge',
        status: BankConnectionStatus.connected,
        settings: {'consentedAt': consented.toIso8601String()},
        createdAt: consented,
        updatedAt: consented,
      );

  test('alerte dans les sept jours avant l’échéance', () {
    final c = connection(DateTime.utc(2026, 1, 1));
    List<BudgetNotification> at(DateTime d) =>
        NotificationRules.checkBankConsents(connections: [c], now: d);
    expect(at(DateTime.utc(2026, 3, 1)), isEmpty);
    expect(at(DateTime.utc(2026, 3, 27)), hasLength(1));
    expect(at(DateTime.utc(2026, 5, 1)), hasLength(1));
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/notification_service.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:kalix/services/unlock_log_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_key_store.dart';

void main() {
  setUp(() {
    useMemoryKeyStore();
    SharedPreferences.setMockInitialValues({});
  });

  test('échec puis succès : journal chiffré, du plus récent au plus ancien',
      () async {
    final t = DateTime(2026, 12, 26, 10);
    await UnlockLogService.record(UnlockMethod.pin, success: false, now: t);
    await UnlockLogService.record(UnlockMethod.biometric,
        success: true, now: t.add(const Duration(seconds: 5)));

    final log = await UnlockLogService.entries();
    expect(log.map((e) => e.success), [true, false]);
    expect(log.first.method, UnlockMethod.biometric);
    final raw = (await SharedPreferences.getInstance())
        .getString('kalix_unlock_log')!;
    expect(raw, isNot(contains('biometric')));
  });

  test('trois échecs rapprochés créent une alerte, pas deux échecs', () async {
    final t = DateTime(2026, 12, 26, 10);
    Future<void> fail(int s) => UnlockLogService.record(UnlockMethod.pin,
        success: false, now: t.add(Duration(seconds: s)));
    await fail(0);
    await fail(20);
    expect(await NotificationService.getNotifications(), isEmpty);
    await fail(40);
    final alerts = await NotificationService.getNotifications();
    expect(alerts.single.title, contains('déverrouillage'));
  });

  test('masquer les montants : par profil, levé par l’œil', () async {
    const text = 'Solde -1 234,56 € et 12k €, 3 comptes';
    expect(PrivacyService.mask(text), text);
    await PrivacyService.instance.setHideAmounts(true);
    expect(PrivacyService.mask(text), 'Solde •••• € et •••• €, 3 comptes');
    PrivacyService.instance.toggleReveal();
    expect(PrivacyService.mask(text), text);
    await PrivacyService.instance.setHideAmounts(false);
  });
}

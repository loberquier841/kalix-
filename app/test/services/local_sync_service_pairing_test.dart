import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kalix/services/local_sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testUser = 'test_user';

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Pairing code management', () {
    test('generate and verify code successfully', () async {
      final service = LocalSyncService.instance;
      final code = await service.generatePairingCode(userId: testUser);
      final verified = await service.verifyPairingCode(code, userId: testUser);
      expect(verified, isTrue);
      // Code should be consumed, second verification fails
      final second = await service.verifyPairingCode(code, userId: testUser);
      expect(second, isFalse);
    });

    test('verification fails with wrong code', () async {
      final service = LocalSyncService.instance;
      final code = await service.generatePairingCode(userId: testUser);
      final wrong = await service.verifyPairingCode('000000', userId: testUser);
      expect(wrong, isFalse);
      // Original code still valid
      final ok = await service.verifyPairingCode(code, userId: testUser);
      expect(ok, isTrue);
    });

    test('code expires after 5 minutes', () async {
      final service = LocalSyncService.instance;
      // Manually set an old code
      final oldTs = DateTime.now().toUtc().millisecondsSinceEpoch - (6 * 60 * 1000);
      final map = {'code': '123456', 'ts': oldTs};
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('kalix_pairing_codes_$testUser', jsonEncode(map));
      final result = await service.verifyPairingCode('123456', userId: testUser);
      expect(result, isFalse);
    });
  });
}

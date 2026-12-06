import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kalix/services/local_sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('LocalSyncService', () {
    final service = LocalSyncService.instance;

    test('appaire un nouvel appareil Mac/Android', () async {
      final now = DateTime.now();
      await service.pairDevice(
        deviceId: 'pixel_7_pro',
        deviceName: 'Pixel 7 Pro de Lois',
        platform: 'android',
        userId: 'test_user',
      );
      final list = await service.getPairedDevices(userId: 'test_user');
      expect(list.length, 1);
      expect(list.first.deviceId.value, 'pixel_7_pro');
      expect(list.first.status, DeviceSyncStatus.paired);
    });

    test('révoque un appareil associé', () async {
      final now = DateTime.now();
      await service.pairDevice(
        deviceId: 'macbook_air',
        deviceName: 'MacBook Air M2',
        platform: 'macos',
        userId: 'test_user',
      );
      await service.revokeDevice(
        deviceId: 'macbook_air',
        userId: 'test_user',
      );
      final list = await service.getPairedDevices(userId: 'test_user');
      expect(list.first.status, DeviceSyncStatus.revoked);
    });

    test('met à jour la dernière synchronisation', () async {
      final now = DateTime.now();
      await service.pairDevice(
        deviceId: 'pixel_7_pro',
        deviceName: 'Pixel 7 Pro de Lois',
        platform: 'android',
        userId: 'test_user',
      );
      await service.updateLastSync(
        deviceId: 'pixel_7_pro',
        userId: 'test_user',
      );
      final list = await service.getPairedDevices(userId: 'test_user');
      expect(list.first.lastSyncAt, isA<DateTime>());
    });
  });
}
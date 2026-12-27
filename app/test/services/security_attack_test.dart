import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/csv_safe.dart';
import 'package:kalix/services/security_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Disk implements SecurityStorageBackend {
  final _values = <String, String>{};
  @override
  Future<String?> read(String key) async => _values[key];
  @override
  Future<void> write(String key, String value) async => _values[key] = value;
  @override
  Future<void> delete(String key) async => _values.remove(key);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('force brute du PIN : l’attente grandit et survit à un redémarrage',
      () async {
    SharedPreferences.setMockInitialValues({});
    final disk = _Disk(); // ce qui reste après un redémarrage
    var security = SecurityService(storageBackend: disk);
    await security.resetFailedPinAttempts();
    final waits = <int>[];
    for (var i = 1; i <= 16; i++) {
      final until = await security.recordFailedPinAttempt();
      waits.add(until == null
          ? 0
          : (until.difference(DateTime.now()).inMilliseconds / 1000).round());
      security = SecurityService(storageBackend: disk); // relancée
    }
    expect(waits.take(4), everyElement(0));
    expect(waits[4], 5);
    expect(waits[9], 300);
    expect(waits[15], 3600);
    expect(await security.getPinLockoutUntil(), isNotNull);
    await security.resetFailedPinAttempts();
  });

  test('un libellé piégé ne devient pas une formule dans un tableur', () {
    for (final hostile in ['=1+1', '+cmd|x', '@SUM(A1)', '-cmd', '\t=1']) {
      expect(csvSafe(hostile), startsWith("'"));
      expect(csvUnsafe(csvSafe(hostile)), hostile);
    }
    for (final normal in ['Loyer', '-12,50', '- remise', "'t", '']) {
      expect(csvSafe(normal), normal);
      expect(csvUnsafe(normal), normal);
    }
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/device_integrity_service.dart';

void main() {
  tearDown(() => DeviceIntegrityService.pathExistsOverride = null);

  test('détecte un indicateur présent, ignore le reste', () {
    DeviceIntegrityService.pathExistsOverride =
        (p) => p == '/data/adb/magisk';
    expect(
        DeviceIntegrityService.hasAnyIndicator(
            DeviceIntegrityService.androidRootIndicators),
        isTrue);
  });

  test('aucun indicateur présent → appareil sain', () {
    DeviceIntegrityService.pathExistsOverride = (_) => false;
    expect(
        DeviceIntegrityService.hasAnyIndicator(
            DeviceIntegrityService.androidRootIndicators),
        isFalse);
    expect(
        DeviceIntegrityService.hasAnyIndicator(
            DeviceIntegrityService.iosJailbreakIndicators),
        isFalse);
  });

  test('isCompromised reste faux sur desktop (plateforme de test)', () {
    DeviceIntegrityService.pathExistsOverride = (_) => true;
    // Les tests tournent sur le bureau : ni Android ni iOS, donc pas d'alerte.
    expect(DeviceIntegrityService.isCompromised(), isFalse);
  });
}

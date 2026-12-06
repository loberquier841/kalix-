import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/security_service.dart';

class _FakeSecurity extends SecurityService {
  String? _pin;
  String? _backup;
  bool _biometrics = false;
  bool _available = false;

  @override
  Future<bool> hasPin() async => _pin != null && _pin!.isNotEmpty;

  @override
  Future<void> setPin(String value) async => _pin = value;

  @override
  Future<bool> verifyPin(String value) async => _pin == value;

  @override
  Future<void> removePin() async {
    _pin = null;
    _biometrics = false;
  }

  @override
  Future<bool> biometricsEnabled() async => _biometrics;

  @override
  Future<void> setBiometricsEnabled(bool enabled) async => _biometrics = enabled;

  @override
  Future<bool> canUseBiometrics() async => _available;

  @override
  Future<String> biometricLabel() async => 'Empreinte digitale';

  @override
  Future<bool> authenticateBiometric() async => _available;

  @override
  Future<bool> hasBackupCode() async => _backup != null && _backup!.isNotEmpty;

  @override
  Future<void> setBackupCode(String code) async => _backup = code.isEmpty ? null : code;

  @override
  Future<bool> verifyBackupCode(String code) async => _backup == code;
}

void main() {
  group('SecurityService migration PIN v1 -> v2', () {
    test('v1 condensat est reconnu par verifyPinHash', () {
      final v1 = SecurityService.hashPin('4821', version: 1);
      expect(v1.startsWith('v1\$'), isTrue);
      expect(SecurityService.verifyPinHash('4821', v1), isTrue);
      expect(SecurityService.verifyPinHash('4822', v1), isFalse);
    });

    test('v2 condensat est reconnu par verifyPinHash', () {
      final v2 = SecurityService.hashPin('4821', version: 2, iterations: 1000);
      expect(v2.startsWith('v2\$'), isTrue);
      expect(SecurityService.verifyPinHash('4821', v2), isTrue);
      expect(SecurityService.verifyPinHash('4822', v2), isFalse);
    });

    test('v2 refuse un mauvais PIN', () {
      final v2 = SecurityService.hashPin('1234', version: 2, iterations: 1000);
      expect(SecurityService.verifyPinHash('4321', v2), isFalse);
    });

    test('v1 et v2 produisent des formats distincts', () {
      final v1 = SecurityService.hashPin('4821', version: 1);
      final v2 = SecurityService.hashPin('4821', version: 2, iterations: 1000);
      expect(v1, isNot(v2));
    });

    test('verifyPinHash refuse un condensat mal formé', () {
      expect(SecurityService.verifyPinHash('4821', ''), isFalse);
      expect(SecurityService.verifyPinHash('4821', 'v1\$sel'), isFalse);
      expect(SecurityService.verifyPinHash('4821', 'v2\$sel\$hash'), isFalse);
      expect(SecurityService.verifyPinHash('4821', 'v3\$sel\$hash'), isFalse);
    });
  });

  group('SecurityService backup code', () {
    test('hasBackupCode false par défaut', () async {
      final svc = _FakeSecurity();
      expect(await svc.hasBackupCode(), isFalse);
    });

    test('setBackupCode puis verifyBackupCode', () async {
      final svc = _FakeSecurity();
      await svc.setBackupCode('ABCDEF');
      expect(await svc.hasBackupCode(), isTrue);
      expect(await svc.verifyBackupCode('ABCDEF'), isTrue);
      expect(await svc.verifyBackupCode('WRONG'), isFalse);
    });

    test('setBackupCode vide retire le code', () async {
      final svc = _FakeSecurity();
      await svc.setBackupCode('ABCDEF');
      expect(await svc.hasBackupCode(), isTrue);
      await svc.setBackupCode('');
      expect(await svc.hasBackupCode(), isFalse);
      expect(await svc.verifyBackupCode('ABCDEF'), isFalse);
    });

    test('verifyBackupCode avec chaîne vide est refusé', () async {
      final svc = _FakeSecurity();
      expect(await svc.verifyBackupCode(''), isFalse);
    });
  });
}
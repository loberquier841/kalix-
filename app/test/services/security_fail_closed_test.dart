import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/security_service.dart';

/// Trousseau factice : mémoire, avec bascule « panne » pour simuler un
/// Keychain/Keystore inaccessible.
class _FakeBackend implements SecurityStorageBackend {
  final Map<String, String> data = {};
  bool failing = false;

  void _check() {
    if (failing) throw StateError('trousseau indisponible');
  }

  @override
  Future<String?> read(String key) async {
    _check();
    return data[key];
  }

  @override
  Future<void> write(String key, String value) async {
    _check();
    data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _check();
    data.remove(key);
  }
}

void main() {
  late _FakeBackend backend;
  late SecurityService service;

  setUp(() {
    backend = _FakeBackend();
    service = SecurityService(storageBackend: backend);
  });

  group('S1 — échec fermé du verrouillage', () {
    test('trousseau en panne : hasPin lève au lieu de renvoyer false', () async {
      backend.failing = true;
      expect(service.hasPin(), throwsA(isA<SecurityStorageException>()));
    });

    test('trousseau en panne : hasLock lève au lieu de renvoyer false', () async {
      backend.failing = true;
      expect(service.hasLock(), throwsA(isA<SecurityStorageException>()));
    });

    test('trousseau en panne : biometricsEnabled lève', () async {
      backend.failing = true;
      expect(
        service.biometricsEnabled(),
        throwsA(isA<SecurityStorageException>()),
      );
    });

    test('trousseau sain sans PIN : pas de verrouillage', () async {
      expect(await service.hasLock(), isFalse);
    });

    test('trousseau sain avec PIN : verrouillage actif', () async {
      await service.setPin('4821');
      expect(await service.hasLock(), isTrue);
      expect(await service.verifyPin('4821'), isTrue);
      expect(await service.verifyPin('0000'), isFalse);
    });

    test('le PIN n’est jamais stocké en clair', () async {
      await service.setPin('4821');
      expect(backend.data.values.any((v) => v.contains('4821')), isFalse);
    });
  });

  group('S5 — code de secours', () {
    test('stocké sous forme de condensat salé, jamais en clair', () async {
      await service.setBackupCode('ABCD-1234');
      final stored = backend.data['tena_backup_code']!;
      expect(stored.contains('ABCD-1234'), isFalse);
      expect(stored.startsWith('v2\$'), isTrue);
      expect(await service.verifyBackupCode('ABCD-1234'), isTrue);
      expect(await service.verifyBackupCode('abcd-1234'), isFalse);
      expect(await service.verifyBackupCode(''), isFalse);
    });

    test('ancien code en clair : accepté puis migré vers un condensat', () async {
      backend.data['tena_backup_code'] = 'ANCIEN-CODE';
      expect(await service.verifyBackupCode('mauvais'), isFalse);
      expect(backend.data['tena_backup_code'], 'ANCIEN-CODE');
      expect(await service.verifyBackupCode('ANCIEN-CODE'), isTrue);
      final stored = backend.data['tena_backup_code']!;
      expect(stored.contains('ANCIEN-CODE'), isFalse);
      expect(stored.startsWith('v2\$'), isTrue);
      expect(await service.verifyBackupCode('ANCIEN-CODE'), isTrue);
    });

    test('trousseau en panne : la vérification lève', () async {
      backend.failing = true;
      expect(
        service.verifyBackupCode('X'),
        throwsA(isA<SecurityStorageException>()),
      );
    });
  });
}

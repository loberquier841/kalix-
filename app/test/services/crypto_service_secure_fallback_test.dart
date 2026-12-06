import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/secure_key_store.dart';
import 'package:kalix/services/crypto_service.dart' as cs;
import 'package:shared_preferences/shared_preferences.dart';

class ThrowingKeyStore implements SecretKeyStore {
  @override
  Future<String?> read() async => throw StateError('Secure store unavailable');

  @override
  Future<void> write(String keyBase64) async => throw StateError('Secure store unavailable');

  @override
  Future<void> delete() async => throw StateError('Secure store unavailable');
}

class InMemoryKeyStore implements SecretKeyStore {
  String? _key;
  @override
  Future<String?> read() async => _key;
  @override
  Future<void> write(String keyBase64) async => _key = keyBase64;
  @override
  Future<void> delete() async => _key = null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CryptoService secure storage fallback handling', () {
    setUp(() async {
      // Reset any cached key before each test.
      CryptoService.debugSetKey(null);
    });

    test('Fallback disabled – primary failure throws', () async {
      // Disable plaintext fallback.
      CryptoService.setPlaintextFallbackAllowed(false);
      CryptoService.useKeyStoreWithFallback(ThrowingKeyStore(), InMemoryKeyStore());

      // Attempt to resolve master key – should propagate the error.
      expect(() async => await CryptoService.encrypt('test'), throwsStateError);
    });

    test('Fallback enabled – fallback used when primary fails', () async {
      CryptoService.setPlaintextFallbackAllowed(true);
      CryptoService.useKeyStoreWithFallback(ThrowingKeyStore(), InMemoryKeyStore());

      // Encryption should succeed using fallback store.
      final encrypted = await CryptoService.encrypt('plain');
      expect(encrypted.startsWith('tena1:'), isTrue);
    });

    test('Primary succeeds – fallback ignored even if enabled', () async {
      final primary = InMemoryKeyStore();
      final fallback = InMemoryKeyStore();
      CryptoService.setPlaintextFallbackAllowed(true);
      CryptoService.useKeyStoreWithFallback(primary, fallback);

      await CryptoService.encrypt('data');
      // Primary should have stored key, fallback should remain null.
      expect(await primary.read(), isNotNull);
      expect(await fallback.read(), isNull);
    });
  });
}

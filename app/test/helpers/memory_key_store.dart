import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/secure_key_store.dart';

/// Trousseau de clés en mémoire pour les tests.
///
/// Depuis la correction de SECURITY.md S2, `CryptoService` n'utilise plus de
/// clé éphémère silencieuse : sans trousseau configuré, il lève
/// `KEYSTORE_NOT_CONFIGURED`. Les tests qui touchent au chiffrement doivent
/// donc installer explicitement ce trousseau.
class MemoryKeyStore implements SecretKeyStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String keyBase64) async {
    value = keyBase64;
  }

  @override
  Future<void> delete() async {
    value = null;
  }
}

/// Installe un trousseau neuf et vide pour le test courant.
void useMemoryKeyStore() => CryptoService.useKeyStore(MemoryKeyStore());

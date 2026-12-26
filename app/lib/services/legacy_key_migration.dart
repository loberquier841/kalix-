import 'package:shared_preferences/shared_preferences.dart';

import 'crypto_service.dart';

/// Reprend la clé maîtresse que les premières versions rangeaient dans les
/// préférences, et la déplace dans le trousseau du système.
///
/// Sans cette reprise, une installation ancienne recevrait une clé neuve et ne
/// pourrait plus lire aucune de ses données. La copie en clair n'est supprimée
/// qu'après relecture de la clé depuis le trousseau ; si le trousseau refuse,
/// l'erreur remonte et la clé n'est ni utilisée ni effacée.
class LegacyKeyMigratingStore implements SecretKeyStore {
  final SecretKeyStore secure;

  LegacyKeyMigratingStore(this.secure);

  @override
  Future<String?> read() async {
    final current = await secure.read();
    if (current != null && current.isNotEmpty) return current;

    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(PreferencesKeyStore.keyName);
    if (legacy == null || legacy.isEmpty) return null;

    await secure.write(legacy);
    if (await secure.read() != legacy) {
      throw const CryptoException('KEY_MIGRATION_FAILED',
          'La clé n’a pas pu être vérifiée dans le trousseau. Rien n’a été modifié.');
    }
    await prefs.remove(PreferencesKeyStore.keyName);
    return legacy;
  }

  @override
  Future<void> write(String keyBase64) => secure.write(keyBase64);

  @override
  Future<void> delete() => secure.delete();
}

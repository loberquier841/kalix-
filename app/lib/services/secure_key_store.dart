import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'crypto_service.dart';
import '../core/platform_info.dart';

/// Source de clé adossée au keystore du système.
///
/// - Android : Keystore (stockage `EncryptedSharedPreferences`)
/// - iOS / macOS : Keychain, avec synchronisation iCloud désactivée pour que la
///   clé ne quitte jamais l'appareil
/// - Windows : DPAPI
/// - Linux : libsecret (Secret Service), requis — pas de fallback silencieux
///
/// Contrairement aux préférences, la clé est protégée par le système et n'est
/// pas lisible par une simple extraction du stockage de l'application.
class SecureStorageKeyStore implements SecretKeyStore {
  static const String _keyName = 'kalix_master_key';
  static const String _legacyKeyName = 'tena_budget_master_key';

  /// Options par défaut de `flutter_secure_storage` :
  /// - Android : Keystore avec enveloppement de clé RSA-OAEP et AES-GCM, qui est
  ///   désormais le comportement par défaut (l'ancien
  ///   `encryptedSharedPreferences` n'existe plus en 11.x) ;
  /// - iOS / macOS : Keychain, avec synchronisation iCloud désactivée pour que
  ///   la clé ne quitte jamais l'appareil ;
  /// - Windows : DPAPI.
  /// - Linux : libsecret (requis — pas de fallback silencieux vers SharedPreferences)
  static const FlutterSecureStorage _storage = FlutterSecureStorage(
    // Trousseau de session macOS : le trousseau « data protection » (défaut)
    // exige une app signée avec une équipe Apple et échoue sinon (-34018).
    mOptions: MacOsOptions(
      usesDataProtectionKeychain: false,
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
      synchronizable: false,
    ),
    lOptions: LinuxOptions.defaultOptions,
  );

  /// Tente de migrer l'ancienne clé vers la nouvelle.
  /// Retourne la clé migrée si succès, null si aucune clé legacy trouvée.
  /// Lance une erreur si la clé legacy existe mais ne peut pas être lue.
  static Future<String?> migrateLegacyKey() async {
    try {
      // Vérifie si la nouvelle clé existe déjà
      final existingNew = await _storage.read(key: _keyName);
      if (existingNew != null) {
        return existingNew;
      }

      // Tente de lire l'ancienne clé
      final legacyKey = await _storage.read(key: _legacyKeyName);
      if (legacyKey == null) {
        return null; // Aucune clé legacy, nouvelle installation
      }

      // Écrit la clé sous le nouveau nom
      await _storage.write(key: _keyName, value: legacyKey);

      // Vérification de l'écriture
      final verified = await _storage.read(key: _keyName);
      if (verified != legacyKey) {
        throw StateError('Échec de vérification de la migration de clé maître');
      }

      // Supprime l'ancienne clé (nettoyage)
      await _storage.delete(key: _legacyKeyName);

      return legacyKey;
    } catch (e) {
      // Sur Linux, l'absence de libsecret est une erreur de configuration
      if (PlatformInfo.isLinux) {
        throw StateError(
          'libsecret indisponible : impossible de migrer la clé maître. '
          'Installez libsecret-1-0 et assurez-vous qu\'un Secret Service '
          '(gnome-keyring, kwallet, etc.) est en cours d\'exécution. '
          'Erreur originale: $e',
        );
      }
      rethrow;
    }
  }

  @override
  Future<String?> read() async {
    try {
      // D'abord, tente la migration si nécessaire
      final migrated = await migrateLegacyKey();
      if (migrated != null) {
        return migrated;
      }
      // Sinon lecture normale (nouvelle installation)
      return await _storage.read(key: _keyName);
    } catch (e) {
      if (PlatformInfo.isLinux) {
        throw StateError(
          'libsecret indisponible : impossible de lire la clé maître. '
          'Installez libsecret-1-0 et assurez-vous qu\'un Secret Service '
          '(gnome-keyring, kwallet, etc.) est en cours d\'exécution. '
          'Erreur originale: $e',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> write(String keyBase64) async {
    try {
      await _storage.write(key: _keyName, value: keyBase64);
    } catch (e) {
      if (PlatformInfo.isLinux) {
        throw StateError(
          'libsecret indisponible : impossible d\'écrire la clé maître. '
          'Installez libsecret-1-0 et assurez-vous qu\'un Secret Service '
          '(gnome-keyring, kwallet, etc.) est en cours d\'exécution. '
          'Erreur originale: $e',
        );
      }
      rethrow;
    }
  }

  @override
  Future<void> delete() async {
    try {
      await _storage.delete(key: _keyName);
      // Nettoie aussi l'ancienne au cas où
      await _storage.delete(key: _legacyKeyName);
    } catch (e) {
      if (PlatformInfo.isLinux) {
        throw StateError(
          'libsecret indisponible : impossible de supprimer la clé maître. '
          'Erreur originale: $e',
        );
      }
      rethrow;
    }
  }
}
import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:cryptography/cryptography.dart' hide Hmac, Sha256;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

import 'app_scope.dart';

/// Exception levée lorsque le stockage sécurisé du système est inaccessible.
///
/// Ne jamais masquer cette erreur par `false` sur une vérification de
/// verrouillage : KALIX doit rester en échec fermé (fail-closed).
class SecurityStorageException implements Exception {
  final String message;
  final Object? cause;

  const SecurityStorageException(this.message, [this.cause]);

  @override
  String toString() => 'SecurityStorageException: $message';
}

/// Abstraction de stockage clé/valeur sécurisé (injectable pour les tests).
abstract class SecurityStorageBackend {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class _FlutterSecureStorageBackend implements SecurityStorageBackend {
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

  const _FlutterSecureStorageBackend();

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// Sécurité d'accès locale : PIN et biométrie.
///
/// Le PIN et le code de secours ne sont jamais stockés en clair : seul un
/// condensat salé est conservé dans le stockage sécurisé du système. La
/// biométrie ne remplace pas le PIN, elle sert de déverrouillage rapide ; sans
/// PIN, elle est désactivée pour qu'un capteur défaillant ne puisse pas
/// enfermer la personne hors de ses données. Aucune donnée n'est envoyée sur
/// un réseau.
class SecurityService {
  static const _pinKey = 'tena_pin';
  static const _biometricsKey = 'tena_biometrics_enabled';
  static const _backupCodeKey = 'tena_backup_code';
  static const _failedAttemptsKey = 'tena_pin_failed_attempts';
  static const _lockoutUntilKey = 'tena_pin_lockout_until';

  final SecurityStorageBackend _storage;
  final LocalAuthentication _auth;
  final String Function() _profileId;

  SecurityService({
    SecurityStorageBackend? storageBackend,
    LocalAuthentication? auth,
    String Function()? profileId,
  })  : _storage = storageBackend ?? const _FlutterSecureStorageBackend(),
        _auth = auth ?? LocalAuthentication(),
        _profileId = profileId ?? (() => AppScope.activeUserId);

  // Le profil principal garde la clé historique : son PIN est aussi le PIN de
  // l'application, demandé aux profils qui n'en ont pas défini un à eux.
  static String _ownPinKey(String userId) =>
      userId == AppScope.defaultUserId ? _pinKey : '${_pinKey}_$userId';

  /// Condensat qui s'applique au profil actif : le sien, sinon celui de l'app.
  Future<(String, String?)> _effectivePin() async {
    final key = _ownPinKey(_profileId());
    final own = await _storage.read(key);
    if (own != null && own.isNotEmpty) return (key, own);
    return (_pinKey, await _storage.read(_pinKey));
  }

  /// Vrai si le profil actif a un PIN distinct de celui de l'application.
  Future<bool> hasSeparateProfilePin() async {
    if (_profileId() == AppScope.defaultUserId) return false;
    final own = await _storage.read(_ownPinKey(_profileId()));
    return own != null && own.isNotEmpty;
  }

  Future<void> removeProfilePin(String userId) async {
    if (userId == AppScope.defaultUserId) return;
    await _storage.delete(_ownPinKey(userId));
  }

  // ---------------------------------------------------------------------------
  // Hachage du PIN (fonctions pures, testables sans plugin).
  // ---------------------------------------------------------------------------

  /// Longueur minimale et maximale acceptée pour un PIN.
  static const int minPinLength = 4;
  static const int maxPinLength = 8;

  static bool isValidPin(String pin) {
    return RegExp(r'^\d{4,8}$').hasMatch(pin);
  }

  /// Mot de passe au choix, à la place du PIN.
  static const int minPasswordLength = 10;
  static const int maxSecretLength = 128;

  static bool isValidPassword(String value) =>
      value.length >= minPasswordLength &&
      value.length <= maxSecretLength &&
      RegExp(r'[a-z]').hasMatch(value) &&
      RegExp(r'[A-Z]').hasMatch(value) &&
      RegExp(r'\d').hasMatch(value);

  /// PIN ou mot de passe acceptable.
  /// Indication seulement : elle ne bloque jamais l'enregistrement.
  static String passwordStrength(String v) {
    var score = 0;
    if (v.length >= 14) score++;
    if (v.length >= 18) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(v)) score++;
    return const ['Correct', 'Bon', 'Fort', 'Très fort'][score];
  }

  static bool isValidSecret(String value) =>
      isValidPin(value) || isValidPassword(value);

  // Argon2id, paramètres minimaux recommandés par l'OWASP (19 Mio, 2 passes).
  static const int _memoryKiB = 19456;
  static const int _passes = 2;

  /// Format v3 : `v3$<Kio>$<passes>$<sel>$<condensat>` pour un PIN,
  /// `v3pw$…` pour un mot de passe (l'écran sait alors quel clavier montrer).
  static Future<String> hashSecret(String secret) async {
    final salt = _randomSalt();
    final digest = await _argon2(secret, salt, _memoryKiB, _passes);
    final tag = isValidPassword(secret) ? 'v3pw' : 'v3';
    return '$tag\$$_memoryKiB\$$_passes\$$salt\$$digest';
  }

  /// Vérifie contre un condensat v3, ou v1/v2 des versions précédentes.
  static Future<bool> verifySecret(String secret, String stored) async {
    final parts = stored.split(r'$');
    if (parts.length != 5 || !parts[0].startsWith('v3')) {
      return verifyPinHash(secret, stored);
    }
    final memory = int.tryParse(parts[1]) ?? 0;
    final passes = int.tryParse(parts[2]) ?? 0;
    // Bornes : un condensat altéré ne doit pas figer l'application.
    if (memory < 8 || memory > 262144 || passes < 1 || passes > 10) {
      return false;
    }
    return _constantTimeEquals(
        await _argon2(secret, parts[3], memory, passes), parts[4]);
  }

  static Future<String> _argon2(
      String secret, String salt, int memory, int passes) async {
    final key = await Argon2id(
      parallelism: 1,
      memory: memory,
      iterations: passes,
      hashLength: 32,
    ).deriveKey(
      secretKey: SecretKey(utf8.encode(secret)),
      nonce: utf8.encode(salt),
    );
    return base64Url.encode(await key.extractBytes());
  }

  /// Hache [pin] avec un sel aléatoire (ou [salt] fourni pour vérification).
  ///
  /// Format v2 : `v2$<itérations>$<sel b64url>$<condensat b64url>` (SHA-256 itératif).
  /// v1 conservé en lecture pour migration progressive des condensats existants.
  static String hashPin(String pin, {String? salt, int iterations = 120000, int version = 2}) {
    final actualSalt = salt ?? _randomSalt();
    if (version == 1) {
      final digest = sha256.convert(utf8.encode('$actualSalt:$pin'));
      return 'v1\$$actualSalt\$${base64Url.encode(digest.bytes)}';
    }
    var bytes = utf8.encode('$actualSalt:$pin');
    var digest = sha256.convert(bytes);
    for (var i = 1; i < iterations; i++) {
      digest = sha256.convert(<int>[...digest.bytes, ...bytes]);
    }
    return 'v2\$$iterations\$$actualSalt\$${base64Url.encode(digest.bytes)}';
  }

  /// Vérifie [pin] contre un condensat stocké (v1/v2). Compatibilité ascendante.
  static bool verifyPinHash(String pin, String stored) {
    final parts = stored.split(r'$');
    if (parts.length == 3 && parts[0] == 'v1') {
      final expected = hashPin(pin, salt: parts[1], version: 1);
      return _constantTimeEquals(expected, stored);
    }
    if (parts.length == 4 && parts[0] == 'v2') {
      final it = int.tryParse(parts[1]) ?? 0;
      if (it <= 0) return false;
      final expected = hashPin(pin, salt: parts[2], iterations: it, version: 2);
      return _constantTimeEquals(expected, stored);
    }
    return false;
  }

  static String _randomSalt() {
    final random = Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64Url.encode(bytes);
  }

  /// Comparaison à durée constante : une comparaison naïve laisserait fuir
  /// le nombre de caractères corrects par le temps de réponse.
  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;

    var difference = 0;

    for (var index = 0; index < a.length; index++) {
      difference |= a.codeUnitAt(index) ^ b.codeUnitAt(index);
    }

    return difference == 0;
  }

  // ---------------------------------------------------------------------------
  // Biométrie.
  // ---------------------------------------------------------------------------

  Future<bool> canUseBiometrics() async {
    try {
      return await _auth.canCheckBiometrics || await _auth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<String> biometricLabel() async {
    try {
      final types = await _auth.getAvailableBiometrics();
      if (types.contains(BiometricType.face)) {
        return 'Face ID / Reconnaissance faciale';
      }
      if (types.contains(BiometricType.fingerprint)) {
        return 'Empreinte digitale';
      }
      if (types.contains(BiometricType.iris)) return 'Iris';
      if (types.contains(BiometricType.strong)) return 'Biométrie forte';
      if (types.contains(BiometricType.weak)) return 'Biométrie';
      return 'Biométrie';
    } catch (_) {
      return 'Biométrie';
    }
  }

  Future<bool> authenticateBiometric() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Déverrouiller KALIX',
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }

  Future<bool> biometricsEnabled() async {
    try {
      // La biométrie appartient à la personne qui possède l'appareil : elle ne
      // doit pas ouvrir un profil protégé par son propre PIN.
      if (await hasSeparateProfilePin()) return false;
      return await _storage.read(_biometricsKey) == 'true';
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de lire l’état de la biométrie.',
        e,
      );
    }
  }

  Future<void> setBiometricsEnabled(bool enabled) async {
    try {
      if (enabled) {
        await _storage.write(_biometricsKey, 'true');
      } else {
        await _storage.delete(_biometricsKey);
      }
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de modifier le réglage biométrique.',
        e,
      );
    }
  }

  // ---------------------------------------------------------------------------
  // PIN.
  // ---------------------------------------------------------------------------

  Future<void> setPin(String pin) async {
    try {
      await _storage.write(_ownPinKey(_profileId()), await hashSecret(pin));
    } catch (e) {
      throw SecurityStorageException(
        'Impossible d’enregistrer le PIN dans le trousseau sécurisé.',
        e,
      );
    }
  }

  Future<bool> verifyPin(String pin) async {
    final String? stored;
    final String key;
    try {
      (key, stored) = await _effectivePin();
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de lire le PIN dans le trousseau sécurisé.',
        e,
      );
    }

    if (stored == null || stored.isEmpty) return false;

    final ok = await verifySecret(pin, stored);
    if (ok && !stored.startsWith('v3')) {
      // Migration vers Argon2id, seulement une fois le code vérifié. Un échec
      // d'écriture laisse l'ancien condensat, toujours valable.
      try {
        await _storage.write(key, await hashSecret(pin));
      } catch (_) {}
    }
    return ok;
  }

  /// Compteur d'échecs du PIN et temporisation, persistés dans le trousseau
  /// sécurisé (et non en mémoire du widget) pour qu'un redémarrage de l'app
  /// ne permette pas de contourner l'attente après plusieurs échecs.
  Future<int> getFailedPinAttempts() async {
    final stored = await _storage.read(_failedAttemptsKey);
    return int.tryParse(stored ?? '') ?? 0;
  }

  Future<DateTime?> getPinLockoutUntil() async {
    final stored = await _storage.read(_lockoutUntilKey);
    if (stored == null) return null;
    return DateTime.tryParse(stored);
  }

  /// Enregistre un échec de PIN et calcule la temporisation éventuelle.
  /// Retourne l'échéance de verrouillage (`null` si aucune n'est requise).
  Future<DateTime?> recordFailedPinAttempt() async {
    final attempts = await getFailedPinAttempts() + 1;
    await _storage.write(_failedAttemptsKey, '$attempts');
    DateTime? lockoutUntil;
    if (attempts >= 5) {
      // Au-delà de dix essais, l'attente devient longue : deviner un code à
      // quatre chiffres prendrait des mois.
      final delaySeconds = attempts >= 15
          ? 3600
          : attempts >= 10
              ? 300
              : attempts >= 8
                  ? 60
                  : (attempts >= 6 ? 15 : 5);
      lockoutUntil = DateTime.now().add(Duration(seconds: delaySeconds));
      await _storage.write(_lockoutUntilKey, lockoutUntil.toIso8601String());
    }
    return lockoutUntil;
  }

  /// Réinitialise le compteur après un déverrouillage réussi.
  Future<void> resetFailedPinAttempts() async {
    await _storage.delete(_failedAttemptsKey);
    await _storage.delete(_lockoutUntilKey);
  }

  Future<bool> hasPin() async {
    try {
      final (_, stored) = await _effectivePin();
      return stored != null && stored.isNotEmpty;
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de vérifier la présence du PIN dans le trousseau sécurisé.',
        e,
      );
    }
  }

  /// Vrai si le profil actif se déverrouille par mot de passe. En cas de
  /// doute, faux : la vérification elle-même reste en échec fermé.
  Future<bool> usesPassword() async {
    try {
      final (_, stored) = await _effectivePin();
      return stored?.startsWith('v3pw') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Retire le PIN et, par cohérence, la biométrie associée. Sur un profil
  /// secondaire, ne retire que son PIN : celui de l'application reste.
  Future<void> removePin() async {
    try {
      if (_profileId() != AppScope.defaultUserId) {
        await _storage.delete(_ownPinKey(_profileId()));
        return;
      }
      await _storage.delete(_pinKey);
      await _storage.delete(_biometricsKey);
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de supprimer le PIN du trousseau sécurisé.',
        e,
      );
    }
  }

  /// Vrai si l'application doit demander un déverrouillage au lancement.
  ///
  /// Lève [SecurityStorageException] si le trousseau système est inaccessible
  /// (comportement fail-closed).
  Future<bool> hasLock() async {
    if (await hasPin()) return true;

    // Une biométrie activée sans PIN ne doit jamais verrouiller l'application.
    return false;
  }

  // ---------------------------------------------------------------------------
  // Code de secours (déverrouillage / sauvegardes).
  // ---------------------------------------------------------------------------

  Future<bool> hasBackupCode() async {
    try {
      final stored = await _storage.read(_backupCodeKey);
      return stored != null && stored.isNotEmpty;
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de vérifier la présence du code de secours.',
        e,
      );
    }
  }

  Future<void> setBackupCode(String code) async {
    final clean = code.trim();

    // Une chaîne vide signifie « plus de code de secours » : la clé est
    // supprimée plutôt que conservée vide, pour ne rien laisser traîner dans
    // le trousseau du système.
    try {
      if (clean.isEmpty) {
        await _storage.delete(_backupCodeKey);
        return;
      }

      // Ne jamais stocker le code de secours en clair (S5).
      await _storage.write(_backupCodeKey, await hashSecret(clean));
    } catch (e) {
      throw SecurityStorageException(
        'Impossible d’enregistrer le code de secours.',
        e,
      );
    }
  }

  Future<bool> verifyBackupCode(String code) async {
    final clean = code.trim();
    if (clean.isEmpty) return false;

    final String? stored;
    try {
      stored = await _storage.read(_backupCodeKey);
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de lire le code de secours.',
        e,
      );
    }

    if (stored == null || stored.isEmpty) return false;

    if (RegExp(r'^v(1|2|3|3pw)\$').hasMatch(stored)) {
      return verifySecret(clean, stored);
    }

    // Compatibilité ascendante avec un ancien code en clair : comparaison à
    // temps constant et migration immédiate vers le condensat salé.
    final ok = _constantTimeEquals(stored, clean);
    if (ok) {
      try {
        await _storage.write(_backupCodeKey, await hashSecret(clean));
      } catch (_) {
        // La vérification a réussi ; la migration sera retentée au prochain
        // usage. Ne pas transformer un succès en échec.
      }
    }
    return ok;
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(_pinKey);
      await _storage.delete(_biometricsKey);
      await _storage.delete(_backupCodeKey);
    } catch (e) {
      throw SecurityStorageException(
        'Impossible de réinitialiser le trousseau sécurisé.',
        e,
      );
    }
  }
}

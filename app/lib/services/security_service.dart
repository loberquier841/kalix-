import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:local_auth/local_auth.dart';

/// Sécurité d'accès locale : PIN et biométrie.
///
/// Le PIN n'est jamais stocké en clair : seul un condensat salé est conservé
/// dans le stockage sécurisé du système. La biométrie ne remplace pas le PIN,
/// elle sert de déverrouillage rapide ; sans PIN, elle est désactivée pour
/// qu'un capteur défaillant ne puisse pas enfermer la personne hors de ses
/// données. Aucune donnée n'est envoyée sur un réseau.
class SecurityService {
  static const _storage = FlutterSecureStorage();
  static const _pinKey = 'tena_pin';
  static const _biometricsKey = 'tena_biometrics_enabled';
  static const _backupCodeKey = 'tena_backup_code';

  final LocalAuthentication _auth = LocalAuthentication();

  // ---------------------------------------------------------------------------
  // Hachage du PIN (fonctions pures, testables sans plugin).
  // ---------------------------------------------------------------------------

  /// Longueur minimale et maximale acceptée pour un PIN.
  static const int minPinLength = 4;
  static const int maxPinLength = 8;

  static bool isValidPin(String pin) {
    return RegExp(r'^\d{4,8}$').hasMatch(pin);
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
      return await _storage.read(key: _biometricsKey) == 'true';
    } catch (_) {
      return false;
    }
  }

  Future<void> setBiometricsEnabled(bool enabled) async {
    try {
      if (enabled) {
        await _storage.write(key: _biometricsKey, value: 'true');
      } else {
        await _storage.delete(key: _biometricsKey);
      }
    } catch (_) {
      // Stockage sécurisé indisponible : la préférence reste désactivée.
    }
  }

  // ---------------------------------------------------------------------------
  // PIN.
  // ---------------------------------------------------------------------------

  Future<void> setPin(String pin) async {
    await _storage.write(key: _pinKey, value: hashPin(pin));
  }

  Future<bool> verifyPin(String pin) async {
    try {
      final stored = await _storage.read(key: _pinKey);

      if (stored == null || stored.isEmpty) return false;

      final ok = verifyPinHash(pin, stored);
      if (ok && stored.startsWith('v1\$')) {
        // Migration progressive vers condensat renforcé.
        await _storage.write(key: _pinKey, value: hashPin(pin));
      }
      return ok;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasPin() async {
    try {
      final stored = await _storage.read(key: _pinKey);
      return stored != null && stored.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Retire le PIN et, par cohérence, la biométrie associée.
  Future<void> removePin() async {
    try {
      await _storage.delete(key: _pinKey);
      await _storage.delete(key: _biometricsKey);
    } catch (_) {
      // Rien à supprimer si le stockage est indisponible.
    }
  }

  /// Vrai si l'application doit demander un déverrouillage au lancement.
  Future<bool> hasLock() async {
    if (await hasPin()) return true;

    // Une biométrie activée sans PIN ne doit jamais verrouiller l'application.
    return false;
  }

  // ---------------------------------------------------------------------------
  // Code de secours (sauvegardes portables).
  // ---------------------------------------------------------------------------

  Future<bool> hasBackupCode() async {
    try {
      final stored = await _storage.read(key: _backupCodeKey);
      return stored != null && stored.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<void> setBackupCode(String code) async {
    final clean = code.trim();

    // Une chaîne vide signifie « plus de code de secours » : la clé est
    // supprimée plutôt que conservée vide, pour ne rien laisser traîner dans
    // le trousseau du système.
    if (clean.isEmpty) {
      await _storage.delete(key: _backupCodeKey);
      return;
    }

    await _storage.write(key: _backupCodeKey, value: clean);
  }

  Future<bool> verifyBackupCode(String code) async {
    try {
      final stored = await _storage.read(key: _backupCodeKey);
      return stored != null && stored == code;
    } catch (_) {
      return false;
    }
  }

  Future<void> clearAll() async {
    try {
      await _storage.delete(key: _pinKey);
      await _storage.delete(key: _biometricsKey);
      await _storage.delete(key: _backupCodeKey);
    } catch (_) {
      // Aucun secret à effacer si le stockage est indisponible.
    }
  }
}

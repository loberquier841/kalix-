import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';

// Exception pour signaler une erreur de chiffrement/déchiffrement
// sans transformer silencieusement les données financières en zéro.
class CryptoException implements Exception {
  final String code;
  final String message;
  const CryptoException(this.code, this.message);
  @override
  String toString() => 'CryptoException($code): $message';
}

/// Source de la clé maîtresse de chiffrement.
///
/// Cette interface isole le chiffrement de tout mécanisme de stockage : la
/// couche SQLite appelle [CryptoService] sans savoir d'où vient la clé. Cela
/// évite que l'ouverture de la base dépende d'un composant Flutter, et permet
/// de brancher un keystore système sans toucher au reste du code.
abstract class SecretKeyStore {
  /// Renvoie la clé au format base64, ou `null` si aucune clé n'existe encore.
  Future<String?> read();

  /// Conserve la clé au format base64.
  Future<void> write(String keyBase64);

  /// Supprime définitivement la clé.
  Future<void> delete();
}

/// Store de fallback qui essaie le store principal, puis le fallback.
///
/// Utile pour migrer depuis PreferencesKeyStore vers SecureStorageKeyStore
/// sans casser les installations existantes.
class _FallbackKeyStore implements SecretKeyStore {
  final SecretKeyStore primary;
  final SecretKeyStore fallback;

  _FallbackKeyStore({required this.primary, required this.fallback});

  @override
  Future<String?> read() async {
    try {
      final value = await primary.read();
      if (value != null) return value;
    } catch (_) {
      // Ignorer l'erreur et essayer le fallback
    }
    return fallback.read();
  }

  @override
  Future<void> write(String keyBase64) async {
    try {
      await primary.write(keyBase64);
    } catch (_) {
      // Primary a échoué : tentative de sauvegarde dans le fallback
      await fallback.write(keyBase64);
    }
  }

  @override
  Future<void> delete() async {
    await primary.delete();
    await fallback.delete();
  }
}

/// Chiffrement des données sensibles au repos.
///
/// Le fichier SQLite est une base en clair : n'importe quelle application
/// pouvant le lire (sauvegarde, déverrouillage de l'appareil, extraction du
/// stockage) donne accès aux montants et aux libellés. Ce service chiffre les
/// champs sensibles (montant, description, note) en AES-GCM avant écriture et
/// les déchiffre à la lecture.
///
/// GCM (et non CBC) car il est authentifié : toute altération du contenu
/// chiffré est détectée au déchiffrement au lieu de produire des données
/// silencieusement corrompues.
class CryptoService {
  static const int _keyLength = 32; // AES-256

  /// Préfixe permettant de distinguer une valeur chiffrée d'une valeur en
  /// clair, donc de migrer les données existantes sans les altérer.
  static const String _marker = 'tena1:';

  static final AesGcm _algorithm = AesGcm.with256bits();

  static final Random _random = Random.secure();

  static SecretKeyStore? _store;

  /// Clé résolue pour la session courante, et la promesse correspondante.
  ///
  /// La clé n'est lue qu'une seule fois : sans cette mémorisation, chaque
  /// ligne relue ou écrite déclencherait un accès au keystore.
  static String? _cachedKeyBase64;
  static Future<String>? _pendingKey;

  /// Source de clé composite qui essaie plusieurs stores dans l'ordre.
  ///
  /// Utile pour migrer depuis PreferencesKeyStore vers SecureStorageKeyStore
  /// sans casser les installations existantes.
  static bool _allowPlaintextFallback = false;

  /// Enable or disable the plaintext fallback (PreferencesKeyStore) for production.
  /// By default it is disabled, ensuring only secure storage is used.
  static void setPlaintextFallbackAllowed(bool allowed) {
    _allowPlaintextFallback = allowed;
  }

  static void useKeyStoreWithFallback(SecretKeyStore primary, SecretKeyStore fallback) {
    if (_allowPlaintextFallback) {
      _store = _FallbackKeyStore(primary: primary, fallback: fallback);
    } else {
      // Fallback disabled – use only the primary (secure) store.
      _store = primary;
    }
    invalidate();
  }

  /// Remplace la source de la clé.
  static void useKeyStore(SecretKeyStore store) {
    _store = store;
    invalidate();
  }

  /// Oublie la clé mémorisée : la prochaine opération la relit depuis la
  /// source configurée.
  static void invalidate() {
    _cachedKeyBase64 = null;
    _pendingKey = null;
  }

  static String _generateKey() {
    final bytes = List<int>.generate(_keyLength, (_) => _random.nextInt(256));

    return base64Encode(bytes);
  }

  /// Clé maîtresse, résolue une seule fois puis réutilisée.
  static Future<String> _masterKey() {
    final cached = _cachedKeyBase64;

    if (cached != null) return Future<String>.value(cached);

    return _pendingKey ??= _resolveKey()
        .then((key) {
          _cachedKeyBase64 = key;
          return key;
        })
        .catchError((Object error, StackTrace stackTrace) {
          _pendingKey = null;
          Error.throwWithStackTrace(error, stackTrace);
        });
  }

  static Future<String> _resolveKey() async {
    final store = _store;

    if (store == null) {
      throw const CryptoException(
        'KEYSTORE_NOT_CONFIGURED',
        'Aucun trousseau de clés sécurisé n’est configuré.',
      );
    }

    final existing = await store.read();

    if (existing != null && existing.isNotEmpty) return existing;

    final created = _generateKey();

    await store.write(created);

    return created;
  }

  static bool _isEncrypted(String value) => value.startsWith(_marker);

  /// En-tête des fichiers chiffrés (justificatifs). Un fichier sans cet en-tête
  /// est un fichier d'avant le chiffrement : il est renvoyé tel quel, pour une
  /// migration progressive et sans perte.
  static const List<int> _fileMagic = [0x4B, 0x58, 0x42, 0x31, 0x00]; // KXB1\0

  static bool isEncryptedBytes(List<int> data) {
    if (data.length < _fileMagic.length) return false;
    for (var i = 0; i < _fileMagic.length; i++) {
      if (data[i] != _fileMagic[i]) return false;
    }
    return true;
  }

  /// Chiffre un contenu binaire (AES-GCM, même clé que la base). Idempotent :
  /// un contenu déjà chiffré est renvoyé inchangé.
  static Future<Uint8List> encryptBytes(List<int> data) async {
    if (isEncryptedBytes(data)) return Uint8List.fromList(data);
    final keyBase64 = await _masterKey();
    final box = await _algorithm.encrypt(
      data,
      secretKey: SecretKey(base64Decode(keyBase64)),
    );
    return Uint8List.fromList([..._fileMagic, ...box.concatenation()]);
  }

  /// Déchiffre un contenu binaire. Un contenu sans en-tête (ancien fichier en
  /// clair) est renvoyé tel quel.
  static Future<Uint8List> decryptBytes(List<int> data) async {
    if (!isEncryptedBytes(data)) return Uint8List.fromList(data);
    final keyBase64 = await _masterKey();
    final payload = data.sublist(_fileMagic.length);
    final box = SecretBox.fromConcatenation(
      payload,
      nonceLength: _algorithm.nonceLength,
      macLength: _algorithm.macAlgorithm.macLength,
    );
    final clear = await _algorithm.decrypt(
      box,
      secretKey: SecretKey(base64Decode(keyBase64)),
    );
    return Uint8List.fromList(clear);
  }

  /// Chiffre une valeur. Les valeurs déjà chiffrées sont renvoyées telles
  /// quelles pour rendre l'opération idempotente.
  static Future<String> encrypt(String plainText) async {
    // Garde d'idempotence : sans elle, une valeur déjà chiffrée (par exemple
    // lors d'une seconde migration) serait chiffrée une seconde fois et ne
    // pourrait plus être relue.
    if (_isEncrypted(plainText)) return plainText;

    final keyBase64 = await _masterKey();

    final secretBox = await _algorithm.encrypt(
      utf8.encode(plainText),
      secretKey: SecretKey(base64Decode(keyBase64)),
    );

    return '$_marker${base64Encode(secretBox.concatenation())}';
  }

  /// Déchiffre une valeur.
  ///
  /// Les données écrites avant la mise en place du chiffrement ne portent pas
  /// le préfixe : elles sont renvoyées en clair, ce qui rend la migration
  /// progressive et sans risque.
  static Future<String> decrypt(String value) async {
    if (!_isEncrypted(value)) return value;

    final keyBase64 = await _masterKey();

    final payload = base64Decode(value.substring(_marker.length));

    final secretBox = SecretBox.fromConcatenation(
      payload,
      nonceLength: _algorithm.nonceLength,
      macLength: _algorithm.macAlgorithm.macLength,
    );

    final clear = await _algorithm.decrypt(
      secretBox,
      secretKey: SecretKey(base64Decode(keyBase64)),
    );

    return utf8.decode(clear);
  }

  /// Chiffre un nombre en le représentant sous forme de texte.
  static Future<String> encryptNumber(double value) {
    return encrypt(value.toString());
  }

  /// Déchiffre un nombre. Une erreur de déchiffrement ne doit pas être
  /// transformée silencieusement en montant égal à zéro, ce qui pourrait
  /// fausser les finances de l'utilisateur.
  ///
  /// Lance [CryptoException] en cas d'échec de déchiffrement ; l'appelant
  /// doit gérer cette erreur plutôt que de laisser la valeur devenir zéro.
  static Future<double> decryptNumber(String value) async {
    if (!_isEncrypted(value)) {
      final parsed = double.tryParse(value);
      if (parsed != null) return parsed;
      // Valeur legacy/corrompue non numérique : lever une erreur explicite
      // plutôt que de retourner 0 silencieusement (risque financier).
      throw CryptoException(
        'DECRYPT_PARSE_FAILED',
        'Montant en clair illisible (migration/corruption)',
      );
    }

    try {
      final cleared = await decrypt(value);
      final result = double.tryParse(cleared);
      if (result != null) return result;
      // Valeur déchiffrée mais pas un nombre valide -> erreur plutôt que zéro
      throw CryptoException('DECRYPT_PARSE_FAILED', 'Valeur déchiffrée non interprétable comme nombre');
    } on CryptoException {
      rethrow;
    } catch (_) {
      // Échec de déchiffrement -> erreur explicite, pas de valeur zéro silencieuse
      throw CryptoException('DECRYPT_FAILED', 'Échec du déchiffrement du montant');
    }
  }

  /// Supprime la clé persistée, rendant les données chiffrées illisibles.
  ///
  /// Réservé à la réinitialisation complète de l'application.
  static Future<void> reset() async {
    final store = _store;

    if (store != null) {
      await store.delete();
    }

    invalidate();
  }

  /// Clé à transmettre à un isolate de calcul du même processus, qui ne
  /// partage pas la mémoire (et n'a pas accès au trousseau).
  static Future<String> keyForWorker() => _masterKey();

  /// Installe dans un isolate de calcul la clé obtenue par [keyForWorker].
  static void useWorkerKey(String keyBase64) {
    _cachedKeyBase64 = keyBase64;
    _pendingKey = Future<String>.value(keyBase64);
  }

  /// Impose une clé connue. Réservé aux tests.
  @visibleForTesting
  static void debugSetKey(String? keyBase64) {
    _cachedKeyBase64 = keyBase64;
    _pendingKey = keyBase64 == null ? null : Future<String>.value(keyBase64);
  }
}

/// Source de clé conservée dans les préférences de l'application.
///
/// `SharedPreferences` n'est protégé par aucun keystore système : sur un
/// appareil déverrouillé, un attaquant capable de lire le stockage lit aussi
/// cette clé. Elle protège donc de l'extraction isolée du fichier SQLite, pas
/// d'une compromission complète du stockage. Voir [SecretKeyStore] pour la
/// remplacer par un keystore matériel.
class PreferencesKeyStore implements SecretKeyStore {
  static const String keyName = 'tena_budget_master_key';

  /// Résout les préférences à la demande plutôt qu'au moment de la
  /// construction : la base peut être ouverte avant que le binding Flutter
  /// ne soit prêt.
  final Future<dynamic> Function() _prefsFactory;

  const PreferencesKeyStore(this._prefsFactory);

  @override
  Future<String?> read() async {
    final prefs = await _prefsFactory();

    return prefs.getString(keyName) as String?;
  }

  @override
  Future<void> write(String keyBase64) async {
    final prefs = await _prefsFactory();

    await prefs.setString(keyName, keyBase64);
  }

  @override
  Future<void> delete() async {
    final prefs = await _prefsFactory();

    await prefs.remove(keyName);
  }
}

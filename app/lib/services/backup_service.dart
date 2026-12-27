/// Sauvegarde et restauration locale TENΛ Budget — 100% offline, local-first.
library;

///
/// Modes (deux, sans serveur) :
/// 1. `local_key` : chiffre avec la clé maître locale ([CryptoService]/keystore).
///    Pratique pour sauvegarde locale automatique/manuelle sur le même appareil.
/// 2. `portable_passphrase` : export chiffré par phrase de passe (dérivation
///    Argon2id via `package:cryptography`, fallback PBKDF2-HMAC-SHA256). Sel +
///    paramètres KDF stockés dans le fichier ; chiffrement authentifié AES-GCM.
///    Aucune clé maître ni phrase de passe dans le fichier. Importable sur un
///    autre appareil SANS l'ancienne clé locale, SI la phrase est connue.
///    Si la phrase est perdue, le déchiffrement est impossible (limite assumée).
///
/// Sécurité/restauration : validation intégrale + SHA-256 avant toute écriture ;
/// prévisualisation ; vérification version/schéma ; sauvegarde de secours locale
/// avant restauration ; aucune suppression/fusion arbitraire ; rapport détaillé.
/// Couverture réelle déclarée (pas d'élément prétendu sauvegardé s'il n'est pas
/// intégré). L'utilisateur choisit la destination (chemin) — appareil/USB/disque.

import 'coin_service.dart';
import '../models/wallet_card.dart';
import 'wallet_service.dart';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:crypto/crypto.dart' as crypto_hash;
import 'package:cryptography/cryptography.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'friends_service.dart';
import 'trips_service.dart';

import 'transaction_rule_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../models/account.dart';
import '../models/backup_models.dart';
import '../models/category.dart';
import '../models/finance_entry.dart';
import '../models/money.dart';
import '../models/period_budget.dart';
import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import '../models/user_profile.dart';
import 'budget_service.dart';
import 'category_service.dart';
import 'crypto_service.dart';
import 'database_service.dart';
import 'goal_service.dart';
import 'document_service.dart';
import 'app_scope.dart';
import 'user_profile_service.dart';
import '../core/platform_info.dart';

/// Aperçu de restauration : ce qui existe déjà et ce qui sera remplacé.
///
/// L'aperçu est calculé avant toute écriture. Les identifiants en collision
/// sont conservés par défaut ; leur remplacement exige une confirmation
/// explicite de la personne.
@immutable
class BackupRestorePreview {
  final BackupSummary summary;
  final Map<String, List<String>> collisions;
  final List<String> replacedSections;

  const BackupRestorePreview({
    required this.summary,
    required this.collisions,
    required this.replacedSections,
  });

  int get collisionCount =>
      collisions.values.fold<int>(0, (sum, ids) => sum + ids.length);

  bool get hasCollisions => collisionCount > 0;
}

class BackupService {
  BackupService._();

  static const String _defaultFileName = 'tena_budget_backup';
  static const String _portablePrefix = 'tena2p:'; // blob portable authentifié

  // KDF portables (sel/params publics dans le fichier, jamais le secret)
  static const int _saltLen = 16;
  static const int _kdfLen = 32;
  static const int _pbkdf2Iterations = 210000; // robuste pour usage interactif
  // Argon2id : paramètres modérés compatibles desktop/mobile (tunable)
  static const int _argonMemoryKiB = 65536; // 64 MiB
  static const int _argonIterations = 3;
  static const int _argonParallelism = 2;

  /// Répertoire par défaut (suggestion locale). L'utilisateur peut choisir ailleurs.
  static Future<String> get defaultDirectory async {
    if (PlatformInfo.isIOS || PlatformInfo.isAndroid) {
      return getDatabasesPath();
    }
    if (PlatformInfo.isLinux) {
      // XDG Documents directory (~/.local/share/kalix/Backups or ~/Documents/Backups)
      final envDocs = Platform.environment['XDG_DOCUMENTS_DIR'];
      final envHome = Platform.environment['HOME'];
      if (envDocs != null && envDocs.isNotEmpty) {
        return path.join(envDocs, 'kalix', 'Backups');
      }
      if (envHome != null && envHome.isNotEmpty) {
        return path.join(envHome, 'Documents', 'kalix', 'Backups');
      }
      return path.join(Platform.environment['HOME'] ?? '', 'kalix_backups');
    }
    // macOS/Windows: Documents/kalix/Backups
    final docsDir = await getApplicationDocumentsDirectory();
    return path.join(docsDir.path, 'kalix', 'Backups');
  }

  // ── Collecte (données réelles uniquement) ─────────────────────────────

  static Future<BackupData> collectData(
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final profile = await _collectProfile(userId: userId);
    final transactions = await _collectTransactions(userId: userId);
    final budgets = await _collectBudgets(userId: userId);
    final goals = await _collectGoals(userId: userId);
    final categories = await _collectCategories(userId: userId);
    final preferences = await _collectPreferences();
    // Listes chiffrées sur l'appareil, remises en clair dans la sauvegarde
    // (comme les opérations) pour pouvoir changer d'appareil.
    final friends = await FriendsService.load(userId: userId);
    if (friends.isNotEmpty) {
      preferences['kalix_friends'] =
          jsonEncode([for (final e in friends) e.toJson()]);
    }
    final trips = await TripsService.load(userId: userId);
    if (trips.isNotEmpty) {
      preferences['kalix_trips'] =
          jsonEncode([for (final t in trips) t.toJson()]);
    }
    final coins = await CoinService.load(userId: userId);
    if (coins.isNotEmpty) {
      preferences['kalix_coins'] =
          jsonEncode([for (final c in coins) c.toJson()]);
    }
    final documents = await DocumentService.exportForBackup(userId: userId);
    final accounts = await _collectAccounts(userId: userId);
    final categoryDetails = await _collectCategoryDetails(userId: userId);
    final recurring = await _collectRecurring(userId: userId);
    final financeEntries = await _collectFinanceEntries(userId: userId);

    final txIds = transactions.map((t) => t['id']).whereType<String>().toList();
    final metadata = <String, dynamic>{
      'relations': {
        'transactionIds': txIds,
        'goalIds': goals.map((g) => g['id']).whereType<String>().toList(),
        'budgetCategories': (budgets['categories'] as Map? ?? {}).keys.toList(),
        'documentIds': documents.map((d) => d['id']).whereType<String>().toList(),
        'accountIds': accounts.map((a) => a['id']).whereType<String>().toList(),
        'categoryIds':
            categoryDetails.map((c) => c['id']).whereType<String>().toList(),
        'recurringIds':
            recurring.map((r) => r['id']).whereType<String>().toList(),
        'financeEntryIds':
            financeEntries.map((e) => e['id']).whereType<String>().toList(),
      },
    };
    final coverage = <String, dynamic>{
      'profile': profile != null,
      'transactions': true,
      'budgets': true,
      'goals': true,
      'categories': categories.isNotEmpty,
      'preferences': preferences.isNotEmpty,
      'documents': true,
      'attachments': true,
      'documentsCount': documents.length,
      'accounts': true,
      'accountsCount': accounts.length,
      'categoryDetails': true,
      'categoryDetailsCount': categoryDetails.length,
      'recurring': true,
      'recurringCount': recurring.length,
      'financeEntries': true,
      'financeEntriesCount': financeEntries.length,
      'declaredAt': DateTime.now().toUtc().toIso8601String(),
    };

    return BackupData(
      profile: profile,
      transactions: transactions,
      budgets: budgets,
      goals: goals,
      categories: categories,
      preferences: preferences,
      metadata: metadata,
      coverage: coverage,
      documents: documents,
      walletCards: [
        for (final card in await WalletService.instance.getCards(userId: userId))
          card.toJson(),
      ],
      accounts: accounts,
      categoryDetails: categoryDetails,
      recurringTransactions: recurring,
      financeEntries: financeEntries,
      categoryRules: [
        for (final rule
            in await DatabaseService.instance.getCategoryRules(userId: userId))
          {
            'keywords': rule.keywords,
            'category': rule.category,
            'priority': rule.priority,
          },
      ],
    );
  }

  static Future<Map<String, dynamic>?> _collectProfile({String? userId}) async {
    userId ??= AppScope.activeUserId;
    try {
      final profile = await UserProfileService.getProfile(userId: userId);
      return profile?.toJson();
    } catch (_) {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> _collectTransactions({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final transactions = await DatabaseService.instance.getTransactions(userId: userId);
    return transactions.map(_transactionToJson).toList();
  }

  static Map<String, dynamic> _transactionToJson(Transaction t) => {
        'id': t.id,
        'amount': t.amount,
        'amountCents': t.amountCents,
        'category': t.category,
        'description': t.description,
        'date': t.date.toIso8601String(),
        'type': t.type.name,
        'notes': t.notes,
        'tags': t.tags,
        'isDeleted': t.isDeleted,
        'accountId': t.accountId,
        'transferAccountId': t.transferAccountId,
        'isReconciled': t.isReconciled,
        if (t.refundOf != null) 'refundOf': t.refundOf,
      };

  static Future<Map<String, dynamic>> _collectBudgets({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final global = await BudgetService.getGlobalBudget(userId: userId);
    final entries = await DatabaseService.instance.getBudgets(userId: userId);
    final categories = <String, dynamic>{};
    final carryOver = <String>[];
    for (final b in entries) {
      if (b.isDeleted) continue;
      if (b.carryOverEnabled && b.category != null) carryOver.add(b.category!);
      if (b.category != null && b.category!.isNotEmpty) {
        // BudgetEntry.amountCents est un entier de centimes.
        categories[b.category!] = b.amountCents;
      }
    }
    return {
      'global': global,
      'categories': categories,
      'carryOver': carryOver,
      'periods': [
        for (final b
            in await DatabaseService.instance.getPeriodBudgets(userId: userId))
          {
            'category': b.category,
            'period': b.period.name,
            'amountCents': b.amountCents,
          },
      ],
      'unit': 'cents',
    };
  }

  static Future<List<Map<String, dynamic>>> _collectGoals({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final goals = await GoalService.getGoals(userId: userId);
    return goals.map((g) => g.toJson()).toList();
  }

  static Future<List<String>> _collectCategories({String? userId}) async {
    userId ??= AppScope.activeUserId;
    try {
      return await CategoryService.getCategories(userId: userId);
    } catch (_) {
      return const [];
    }
  }

  static Future<List<Map<String, dynamic>>> _collectAccounts(
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    try {
      // Les comptes archivés aussi : leurs opérations sont dans la sauvegarde.
      final accounts = await DatabaseService.instance
          .getAccounts(includeArchived: true, userId: userId);
      return accounts.map((a) => a.toJson()).toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<Map<String, dynamic>>> _collectCategoryDetails(
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    try {
      final categories = await DatabaseService.instance
          .getCategories(includeDeleted: true, userId: userId);
      return categories.map((c) => c.toJson()).toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<Map<String, dynamic>>> _collectRecurring(
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    try {
      final rules = await DatabaseService.instance
          .getRecurringTransactions(includeDeleted: true, userId: userId);
      return rules.map((r) => r.toJson()).toList();
    } catch (_) {
      return const [];
    }
  }

  static Future<List<Map<String, dynamic>>> _collectFinanceEntries({
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    try {
      final entries = await DatabaseService.instance
          .getFinanceEntries(userId: userId, includeArchived: true);
      return entries.map((entry) => entry.toJson()).toList();
    } catch (_) {
      return const [];
    }
  }

  /// Préférences locales sûres (liste blanche de clés techniques connues).
  /// N'inclut jamais de secrets/jetons.
  static Future<Map<String, dynamic>> _collectPreferences() async {
    final prefs = await SharedPreferences.getInstance();
    const allowed = <String>{
      'tena_budget_categories',
      'tena_locale',
      'tena_theme',
      'tena_currency',
      'tena_onboarding_done',
      'tena_backup_auto_enabled',
    };
    final out = <String, dynamic>{};
    for (final k in allowed) {
      if (!prefs.containsKey(k)) continue;
      final v = prefs.get(k);
      if (v is String || v is bool || v is int || v is double) {
        out[k] = v;
      } else if (v is List<String>) {
        out[k] = v;
      }
    }
    return out;
  }

  // ── Chiffrement portable (phrase de passe) ────────────────────────────

  static final _rng = Random.secure();
  static List<int> _randomBytes(int n) => List<int>.generate(n, (_) => _rng.nextInt(256));

  /// Bornes sûres pour KDF issus d'un fichier importé (anti DoS / paramètres aberrants).
  static const int _pbkdf2IterMin = 10000;
  static const int _pbkdf2IterMax = 2000000;
  static const int _argonMemMinKiB = 8192; // 8 MiB
  static const int _argonMemMaxKiB = 262144; // 256 MiB
  static const int _argonIterMin = 1;
  static const int _argonIterMax = 10;
  static const int _argonParMin = 1;
  static const int _argonParMax = 8;
  static const int _saltMinLen = 8;
  static const int _saltMaxLen = 64;

  static int _clampInt(num? v, int min, int max, int fallback) {
    if (v == null) return fallback;
    final i = v.toInt();
    if (i < min || i > max) {
      throw const BackupException(
        'BACKUP_KDF_PARAMS_UNSAFE',
        'Paramètres de dérivation hors limites sûres.',
      );
    }
    return i;
  }

  static void _validateKdf(Map<String, dynamic> params, List<int> salt) {
    if (salt.length < _saltMinLen || salt.length > _saltMaxLen) {
      throw const BackupException('BACKUP_KDF_PARAMS_UNSAFE', 'Sel KDF invalide.');
    }
    final algo = params['algorithm'] as String? ?? 'argon2id';
    if (algo == 'pbkdf2_hmac_sha256') {
      _clampInt(params['iterations'] as num?, _pbkdf2IterMin, _pbkdf2IterMax, _pbkdf2Iterations);
      final bits = (params['bits'] as num?)?.toInt() ?? 256;
      if (bits != 128 && bits != 192 && bits != 256) {
        throw const BackupException('BACKUP_KDF_PARAMS_UNSAFE', 'Taille de clé PBKDF2 invalide.');
      }
      return;
    }
    if (algo != 'argon2id' && algo != 'argon2i') {
      throw const BackupException('BACKUP_KDF_PARAMS_UNSAFE', 'Algorithme KDF non supporté.');
    }
    _clampInt(params['memoryKiB'] as num?, _argonMemMinKiB, _argonMemMaxKiB, _argonMemoryKiB);
    _clampInt(params['iterations'] as num?, _argonIterMin, _argonIterMax, _argonIterations);
    _clampInt(params['parallelism'] as num?, _argonParMin, _argonParMax, _argonParallelism);
    final hl = (params['hashLength'] as num?)?.toInt() ?? _kdfLen;
    if (hl != 16 && hl != 32) {
      throw const BackupException('BACKUP_KDF_PARAMS_UNSAFE', 'Longueur de dérivation invalide.');
    }
  }

  static Future<SecretKey> _deriveSecretKey(
      String passphrase, String saltB64, Map<String, dynamic> params) async {
    List<int> salt;
    try {
      salt = base64Decode(saltB64);
    } catch (_) {
      throw const BackupException('BACKUP_KDF_MISSING', 'Sel de dérivation invalide.');
    }
    _validateKdf(params, salt);
    final algo = params['algorithm'] as String? ?? 'argon2id';
    if (algo == 'pbkdf2_hmac_sha256') {
      final iterations = _clampInt(params['iterations'] as num?, _pbkdf2IterMin, _pbkdf2IterMax, _pbkdf2Iterations);
      final bits = (params['bits'] as num?)?.toInt() ?? 256;
      final pbkdf2 = Pbkdf2(macAlgorithm: Hmac.sha256(), iterations: iterations, bits: bits);
      return pbkdf2.deriveKey(secretKey: SecretKey(utf8.encode(passphrase)), nonce: salt);
    }
    final a = Argon2id(
      parallelism: _clampInt(params['parallelism'] as num?, _argonParMin, _argonParMax, _argonParallelism),
      memory: _clampInt(params['memoryKiB'] as num?, _argonMemMinKiB, _argonMemMaxKiB, _argonMemoryKiB),
      iterations: _clampInt(params['iterations'] as num?, _argonIterMin, _argonIterMax, _argonIterations),
      hashLength: (params['hashLength'] as num?)?.toInt() ?? _kdfLen,
    );
    return a.deriveKey(secretKey: SecretKey(utf8.encode(passphrase)), nonce: salt);
  }

  static Map<String, dynamic> _defaultKdfParams({bool preferArgon2 = true}) {
    if (preferArgon2) {
      return {
        'algorithm': 'argon2id',
        'salt': base64Encode(_randomBytes(_saltLen)),
        'memoryKiB': _argonMemoryKiB,
        'iterations': _argonIterations,
        'parallelism': _argonParallelism,
        'hashLength': _kdfLen,
      };
    }
    return {
      'algorithm': 'pbkdf2_hmac_sha256',
      'salt': base64Encode(_randomBytes(_saltLen)),
      'iterations': _pbkdf2Iterations,
      'bits': 256,
      'mac': 'HMAC-SHA256',
    };
  }

  static Future<String> _encryptPortable(String clearJson, String passphrase,
      {Map<String, dynamic>? kdf}) async {
    if (passphrase.isEmpty) {
      throw const BackupException(
          'PASSPHRASE_REQUIRED', 'Une phrase de passe est requise pour l\'export portable.');
    }
    final params = kdf ?? _defaultKdfParams(preferArgon2: true);
    final saltB64 = params['salt'] as String;
    final secretKey = await _deriveSecretKey(passphrase, saltB64, params);
    final algorithm = AesGcm.with256bits();
    final secretBox = await algorithm.encrypt(
      utf8.encode(clearJson),
      secretKey: secretKey,
    );
    final payload = <String, dynamic>{
      'cipher': 'AES-256-GCM',
      'nonce': base64Encode(secretBox.nonce),
      'cipherText': base64Encode(secretBox.cipherText),
      'mac': base64Encode(secretBox.mac.bytes),
    };
    return _portablePrefix + base64Encode(utf8.encode(jsonEncode(payload)));
  }

  static Future<String> _decryptPortable(
      String blob, String passphrase, Map<String, dynamic>? kdf) async {
    if (passphrase.isEmpty) {
      throw const BackupException(
          'PASSPHRASE_REQUIRED', 'La phrase de passe est requise pour cette sauvegarde portable.');
    }
    if (kdf == null) {
      throw const BackupException('BACKUP_KDF_MISSING', 'Paramètres de dérivation absents.');
    }
    final b64 = blob.startsWith(_portablePrefix) ? blob.substring(_portablePrefix.length) : blob;
    Map<String, dynamic> payload;
    try {
      payload = Map<String, dynamic>.from(
          jsonDecode(utf8.decode(base64Decode(b64))) as Map);
    } catch (_) {
      throw const BackupException('BACKUP_ENCRYPTED_DATA_INVALID', 'Données chiffrées portables invalides.');
    }
    final saltB64 = kdf['salt'] as String?;
    if (saltB64 == null) {
      throw const BackupException('BACKUP_KDF_MISSING', 'Sel de dérivation absent.');
    }
    final secretKey = await _deriveSecretKey(passphrase, saltB64, kdf);
    final algorithm = AesGcm.with256bits();
    final secretBox = SecretBox(
      base64Decode(payload['cipherText'] as String),
      nonce: base64Decode(payload['nonce'] as String),
      mac: Mac(base64Decode(payload['mac'] as String)),
    );
    try {
      final clear = await algorithm.decrypt(secretBox, secretKey: secretKey);
      return utf8.decode(clear);
    } on SecretBoxAuthenticationError {
      throw const BackupException(
          'BACKUP_PASSPHRASE_INVALID', 'Phrase de passe incorrecte ou fichier altéré.');
    } catch (_) {
      throw const BackupException(
          'BACKUP_DECRYPTION_FAILED', 'Déchiffrement impossible (phrase incorrecte, fichier altéré ou incompatible).');
    }
  }

  // ── Sérialisation / création ──────────────────────────────────────────

  static String _computeChecksum(String content) =>
      crypto_hash.sha256.convert(utf8.encode(content)).toString();

  /// Empreinte canonique des données seules (rétrocompat v1/v2 existants).
  static String _legacyChecksum(String dataJson) => _computeChecksum(dataJson);

  /// Empreinte des métadonnées + données (nouvelles sauvegardes) : lie
  /// format/version/schéma/mode/chiffrement/KDF publics aux données.
  static String _envelopeChecksum({
    required String format,
    required int version,
    required int schemaVersion,
    required String appVersion,
    required bool encrypted,
    String? encryptionMode,
    Map<String, dynamic>? kdf,
    required String dataJson,
  }) {
    final envelope = <String, dynamic>{
      'format': format,
      'version': version,
      'schemaVersion': schemaVersion,
      'appVersion': appVersion,
      'encrypted': encrypted,
      'encryptionMode': ?encryptionMode,
      'kdf': ?kdf,
      'data': jsonDecode(dataJson),
    };
    return _computeChecksum(jsonEncode(envelope));
  }

  /// Crée un JSON de sauvegarde.
  ///
  /// [encrypt] : active le chiffrement. [encryptionMode] :
  /// - `local_key` (défaut quand encrypt=true sans passphrase) : keystore existant.
  /// - `portable_passphrase` : requiert [passphrase] (export autre appareil).
  static Future<String> createBackupJson({
    bool encrypt = false,
    String encryptionMode = BackupEncryptionMode.localKey,
    String? passphrase,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final data = await collectData(userId: userId);
    final now = DateTime.now().toUtc();
    final dataJson = jsonEncode(data.toJson());

    final bool doEncrypt = encrypt;
    String? mode;
    Map<String, dynamic>? kdf;
    dynamic payloadData = data.toJson();

    if (doEncrypt) {
      if (encryptionMode == BackupEncryptionMode.portablePassphrase) {
        mode = BackupEncryptionMode.portablePassphrase;
        kdf = _defaultKdfParams(preferArgon2: true);
        payloadData = await _encryptPortable(dataJson, passphrase ?? '', kdf: kdf);
      } else {
        mode = BackupEncryptionMode.localKey;
        payloadData = await CryptoService.encrypt(dataJson);
      }
    }

    final checksum = _envelopeChecksum(
      format: backupFormatMarker,
      version: backupFormatVersion,
      schemaVersion: backupSchemaVersion,
      appVersion: '1.0.0+1',
      encrypted: doEncrypt,
      encryptionMode: mode,
      kdf: kdf,
      dataJson: dataJson,
    );

    final file = BackupFile(
      format: backupFormatMarker,
      version: backupFormatVersion,
      createdAt: now,
      appVersion: '1.0.0+1',
      schemaVersion: backupSchemaVersion,
      encrypted: doEncrypt,
      encryptionMode: mode,
      kdf: kdf,
      checksum: checksum,
      data: payloadData,
    );
    // Indentation stable pour lisibilité; le checksum porte sur l'enveloppe canonique.
    return const JsonEncoder.withIndent('  ').convert(file.toJson());
  }

  // ── Validation / prévisualisation ─────────────────────────────────────

  static Future<BackupValidationResult> validateBackupJson(
    String jsonContent, {
    String? passphrase,
  }) async {
    Map<String, dynamic> raw;
    try {
      raw = jsonDecode(jsonContent) as Map<String, dynamic>;
    } on FormatException {
      return BackupValidationResult.invalid('BACKUP_JSON_INVALID');
    } catch (_) {
      return BackupValidationResult.invalid('BACKUP_JSON_INVALID');
    }

    if (raw['format'] != backupFormatMarker) {
      return BackupValidationResult.invalid('BACKUP_FORMAT_UNKNOWN');
    }
    final version = (raw['version'] as num?)?.toInt();
    if (version == null || !supportedBackupFormatVersions.contains(version)) {
      return BackupValidationResult.invalid('BACKUP_VERSION_UNSUPPORTED');
    }
    final schemaVersion = (raw['schemaVersion'] as num?)?.toInt();
    final warnings = <String>[];
    if (schemaVersion == null) {
      return BackupValidationResult.invalid('BACKUP_SCHEMA_MISMATCH');
    }
    if (schemaVersion != backupSchemaVersion) {
      warnings.add(
          'Schéma de sauvegarde $schemaVersion (app $backupSchemaVersion) : restauration best-effort, champs inconnus ignorés.');
    }

    final encrypted = raw['encrypted'] as bool? ?? false;
    final checksum = raw['checksum'] as String?;
    final rawData = raw['data'];
    if (checksum == null || checksum.isEmpty) {
      return BackupValidationResult.invalid('BACKUP_CHECKSUM_MISSING');
    }
    final mode = raw['encryptionMode'] as String? ??
        (encrypted ? BackupEncryptionMode.localKey : null);
    final kdf = raw['kdf'] == null ? null : Map<String, dynamic>.from(raw['kdf'] as Map);

    dynamic dataContent;
    if (encrypted) {
      if (rawData is! String) {
        return BackupValidationResult.invalid('BACKUP_ENCRYPTED_DATA_INVALID');
      }
      try {
        if (mode == BackupEncryptionMode.portablePassphrase) {
          final decrypted = await _decryptPortable(rawData, passphrase ?? '', kdf);
          dataContent = jsonDecode(decrypted) as Map<String, dynamic>;
        } else {
          final decrypted = await CryptoService.decrypt(rawData);
          dataContent = jsonDecode(decrypted) as Map<String, dynamic>;
        }
      } on BackupException catch (e) {
        return BackupValidationResult.invalid(e.code);
      } catch (_) {
        return BackupValidationResult.invalid('BACKUP_DECRYPTION_FAILED');
      }
    } else {
      if (rawData is! Map) return BackupValidationResult.invalid('BACKUP_DATA_INVALID');
      dataContent = rawData;
    }

    final dataJson = jsonEncode(dataContent);
    final expectedEnvelope = _envelopeChecksum(
      format: raw['format'] as String? ?? backupFormatMarker,
      version: version,
      schemaVersion: schemaVersion,
      appVersion: raw['appVersion'] as String? ?? 'inconnu',
      encrypted: encrypted,
      encryptionMode: mode,
      kdf: kdf,
      dataJson: dataJson,
    );
    final expectedLegacy = _legacyChecksum(dataJson);
    if (checksum != expectedEnvelope && checksum != expectedLegacy) {
      return BackupValidationResult.invalid('BACKUP_CHECKSUM_MISMATCH');
    }

    BackupData backupData;
    try {
      backupData = BackupData.fromJson(Map<String, dynamic>.from(dataContent as Map));
    } catch (_) {
      return BackupValidationResult.invalid('BACKUP_DATA_STRUCTURE_INVALID');
    }

    // Couverture déclarée vs réelle (intégrité sémantique prudente)
    final cov = backupData.coverage;
    const knownCoverageKeys = <String>{
      'profile',
      'transactions',
      'budgets',
      'goals',
      'categories',
      'preferences',
      'documents',
      'attachments',
      'documentsCount',
      'accounts',
      'accountsCount',
      'categoryDetails',
      'categoryDetailsCount',
      'recurring',
      'recurringCount',
      'financeEntries',
      'financeEntriesCount',
      'declaredAt',
    };
    final unknownCoverage =
        cov.keys.where((key) => !knownCoverageKeys.contains(key)).toList();
    if (unknownCoverage.isNotEmpty) {
      warnings.add(
          'Couverture : clé(s) inconnue(s) ignorée(s) — ${unknownCoverage.join(', ')}.');
    }
    final declaredAccounts = (cov['accountsCount'] as num?)?.toInt();
    if (declaredAccounts != null &&
        declaredAccounts != backupData.accounts.length) {
      warnings.add(
          'Couverture : $declaredAccounts compte(s) annoncé(s) mais ${backupData.accounts.length} présent(s).');
    }

    final summary = BackupSummary(
      formatVersion: version,
      schemaVersion: schemaVersion,
      createdAt: DateTime.tryParse(raw['createdAt'] as String? ?? '') ?? nowUtc(),
      appVersion: raw['appVersion'] as String? ?? 'inconnu',
      encrypted: encrypted,
      encryptionMode: mode,
      kdf: kdf,
      data: backupData,
      warnings: warnings,
    );
    return BackupValidationResult.valid(summary);
  }

  static DateTime nowUtc() => DateTime.now().toUtc();
  static String _ts() => DateTime.now().toUtc().microsecondsSinceEpoch.toString();

  /// Vérifie qu'une phrase de passe portable est correcte (sans restaurer).
  static Future<BackupValidationResult> verifyPassphrase(
      String jsonContent, String passphrase) async {
    return await validateBackupJson(jsonContent, passphrase: passphrase);
  }

  static Future<BackupValidationResult> validateBackupFile(File file,
      {String? passphrase}) async {
    if (!await file.exists()) {
      return BackupValidationResult.invalid('BACKUP_FILE_NOT_FOUND');
    }
    try {
      final content = await file.readAsString();
      return await validateBackupJson(content, passphrase: passphrase);
    } catch (_) {
      return BackupValidationResult.invalid('BACKUP_JSON_INVALID');
    }
  }

  /// Construit un aperçu lisible sans écrire la moindre donnée.
  ///
  /// Les identifiants déjà présents sont listés pour que la personne sache
  /// exactement ce qui serait conservé (par défaut) ou remplacé (optionnel).
  static Future<BackupRestorePreview> previewRestore(
    File file, {
    String? passphrase,
    String userId = 'primary',
  }) async {
    final validation = await validateBackupFile(file, passphrase: passphrase);
    if (!validation.isValid || validation.summary == null) {
      throw BackupException(
        validation.reason ?? 'BACKUP_VALIDATION_FAILED',
        'Aperçu impossible : sauvegarde invalide.',
      );
    }
    final summary = validation.summary!;
    final db = DatabaseService.instance;

    final existingTransactions = await db.getTransactions(
        includeDeleted: true, userId: userId);
    final existingAccounts =
        await db.getAccounts(includeArchived: true, userId: userId);
    final existingCategories = await db.getCategories(
        includeDeleted: true, userId: userId);
    final existingRecurring = await db.getRecurringTransactions(
        includeDeleted: true, userId: userId);
    final existingGoals =
        await db.getGoals(includeDeleted: true, userId: userId);
    final existingFinance =
        await db.getFinanceEntries(userId: userId, includeArchived: true);

    String idOf(Map<String, dynamic> json) =>
        (json['id'] as String?) ?? '';

    final collisions = <String, List<String>>{
      'transactions': _collidingIds(
        summary.data.transactions.map(idOf),
        existingTransactions.map((item) => item.id),
      ),
      'accounts': _collidingIds(
        summary.data.accounts.map(idOf),
        existingAccounts.map((item) => item.id),
      ),
      'categories': _collidingIds(
        summary.data.categoryDetails.map(idOf),
        existingCategories.map((item) => item.id),
      ),
      'recurring': _collidingIds(
        summary.data.recurringTransactions.map(idOf),
        existingRecurring.map((item) => item.id),
      ),
      'goals': _collidingIds(
        summary.data.goals.map(idOf),
        existingGoals.map((item) => item.id),
      ),
      'financeEntries': _collidingIds(
        summary.data.financeEntries.map(idOf),
        existingFinance.map((item) => item.id),
      ),
    }..removeWhere((_, ids) => ids.isEmpty);

    return BackupRestorePreview(
      summary: summary,
      collisions: collisions,
      replacedSections: <String>[
        if (summary.data.profile != null) 'profil',
        if (summary.data.budgets.isNotEmpty) 'budgets',
        if (summary.data.preferences.isNotEmpty) 'préférences',
        if (summary.data.documents.isNotEmpty) 'documents/justificatifs',
      ],
    );
  }

  static List<String> _collidingIds(
    Iterable<String> backupIds,
    Iterable<String> currentIds,
  ) {
    final current = currentIds.toSet();
    return backupIds
        .where((id) => id.isNotEmpty && current.contains(id))
        .toSet()
        .toList()
      ..sort();
  }

  /// Empreinte métier stable, sans horodatages ni scope utilisateur : deux
  /// enregistrements identiques du point de vue de la personne produisent la
  /// même signature, même si la sauvegarde vient d'un autre profil.
  static String _s(Object? value) => value?.toString() ?? '';

  static Map<String, dynamic> _transactionSignature(Transaction item) => {
        'id': item.id,
        'amountCents': item.amountCents,
        'category': item.category,
        'description': item.description,
        'date': item.date.toIso8601String(),
        'type': item.type.name,
        'notes': item.notes,
        'isDeleted': item.isDeleted,
        'accountId': item.accountId,
        'transferAccountId': item.transferAccountId,
        'isReconciled': item.isReconciled,
      };

  static Map<String, dynamic> _accountSignature(Account item) => {
        'id': item.id,
        'name': item.name,
        'type': item.type.name,
        'currency': item.currency,
        'initialBalanceCents': item.initialBalanceCents,
        'institutionId': item.institutionId,
        'iban': item.iban,
        'accountNumber': item.accountNumber,
        'providerAccountId': item.providerAccountId,
        'isPrimary': item.isPrimary,
        'notes': item.notes,
        'isArchived': item.isArchived,
      };

  static Map<String, dynamic> _categorySignature(Category item) => {
        'id': item.id,
        'name': item.name,
        'color': item.color,
        'iconCodePoint': item.iconCodePoint,
        'iconFontFamily': item.iconFontFamily,
        'iconFontPackage': item.iconFontPackage,
        'isSystem': item.isSystem,
        'isDeleted': item.isDeleted,
      };

  static Map<String, dynamic> _recurringSignature(RecurringTransaction item) => {
        'id': item.id,
        'name': item.name,
        'amountCents': item.amountCents,
        'category': item.category,
        'type': item.type.name,
        'frequency': item.frequency.name,
        'startDate': item.startDate.toIso8601String(),
        'nextGenerationDate': item.nextGenerationDate.toIso8601String(),
        'isActive': item.isActive,
        'isDeleted': item.isDeleted,
      };

  static Map<String, dynamic> _financeSignature(FinanceEntry item) => {
        'id': item.id,
        'kind': item.kind.name,
        'subtype': item.subtype,
        'name': item.name,
        'institution': item.institution,
        'currency': item.currency,
        'amountCents': item.amountCents,
        'initialAmountCents': item.initialAmountCents,
        'notes': item.notes,
        'archived': item.archived,
      };

  static Map<String, dynamic> _goalSignature(GoalEntry item) => {
        'id': item.id,
        'name': item.name,
        'targetCents': item.targetCents,
        'savedCents': item.savedCents,
        'category': item.category,
        'targetDate': item.targetDate,
        'recurringAmountCents': item.recurringAmountCents,
        'recurringStartDate': item.recurringStartDate,
        'milestones': item.milestones,
        'isDeleted': item.isDeleted,
      };

  static Map<String, dynamic> _backupSignature(
    String section,
    Map<String, dynamic> json,
  ) {
    switch (section) {
      case 'transactions':
        return {
          'id': _s(json['id']),
          'amountCents': (json['amountCents'] as num?)?.round() ?? 0,
          'category': _s(json['category']),
          'description': _s(json['description']),
          'date': _s(json['date']),
          'type': _s(json['type']),
          'notes': _s(json['notes']),
          'isDeleted': json['isDeleted'] == true,
          'accountId': _s(json['accountId']),
          'transferAccountId': json['transferAccountId']?.toString(),
          'isReconciled': json['isReconciled'] == true,
        };
      case 'accounts':
        return {
          'id': _s(json['id']),
          'name': _s(json['name']),
          'type': _s(json['type']),
          'currency': _s(json['currency']),
          'initialBalanceCents':
              (json['initialBalanceCents'] as num?)?.round() ?? 0,
          'institutionId': json['institutionId']?.toString(),
          'iban': json['iban']?.toString(),
          'accountNumber': json['accountNumber']?.toString(),
          'providerAccountId': json['providerAccountId']?.toString(),
          'isPrimary': json['isPrimary'] == true,
          'notes': _s(json['notes']),
          'isArchived': json['isArchived'] == true,
        };
      case 'categories':
        return {
          'id': _s(json['id']),
          'name': _s(json['name']),
          'color': _s(json['color']),
          'iconCodePoint': (json['iconCodePoint'] as num?)?.round() ?? 0,
          'iconFontFamily': json['iconFontFamily']?.toString(),
          'iconFontPackage': json['iconFontPackage']?.toString(),
          'isSystem': json['isSystem'] == true,
          'isDeleted': json['isDeleted'] == true,
        };
      case 'recurring':
        return {
          'id': _s(json['id']),
          'name': _s(json['name']),
          'amountCents': (json['amountCents'] as num?)?.round() ?? 0,
          'category': _s(json['category']),
          'type': _s(json['type']),
          'frequency': _s(json['frequency']),
          'startDate': _s(json['startDate']),
          'nextGenerationDate': _s(json['nextGenerationDate']),
          'isActive': json['isActive'] != false,
          'isDeleted': json['isDeleted'] == true,
        };
      case 'goals':
        return {
          'id': _s(json['id']),
          'name': _s(json['name']),
          'targetCents': (json['targetCents'] as num?)?.round() ?? 0,
          'savedCents': (json['savedCents'] as num?)?.round() ?? 0,
          'category': _s(json['category']),
          'targetDate': json['targetDate']?.toString(),
          'recurringAmountCents':
              (json['recurringAmountCents'] as num?)?.round(),
          'recurringStartDate': json['recurringStartDate']?.toString(),
          'milestones': _s(json['milestones']),
          'isDeleted': json['isDeleted'] == true,
        };
      case 'financeEntries':
        return {
          'id': _s(json['id']),
          'kind': _s(json['kind']),
          'subtype': _s(json['subtype']),
          'name': _s(json['name']),
          'institution': json['institution']?.toString(),
          'currency': _s(json['currency']),
          'amountCents': (json['amountCents'] as num?)?.round() ?? 0,
          'initialAmountCents':
              (json['initialAmountCents'] as num?)?.round(),
          'notes': json['notes']?.toString(),
          'archived': json['archived'] == true,
        };
      default:
        return {'id': _s(json['id'])};
    }
  }

  static bool _sameSignature(
    Map<String, dynamic> current,
    Map<String, dynamic> desired,
  ) {
    if (current.keys.length != desired.keys.length) return false;
    for (final entry in desired.entries) {
      if (_s(current[entry.key]) != _s(entry.value)) return false;
    }
    return true;
  }

  // ── Création de fichier (aucun écrasement silencieux) ────────────────

  static Future<File> createBackupFile({
    bool encrypt = false,
    String encryptionMode = BackupEncryptionMode.localKey,
    String? passphrase,
    String? directory,
    String? fileName,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final jsonContent = await createBackupJson(
      encrypt: encrypt,
      encryptionMode: encryptionMode,
      passphrase: passphrase,
      userId: userId,
    );
    final dir = directory ?? await defaultDirectory;
    final name = fileName ?? _defaultFileName;
    final basePath = path.join(dir, '$name$backupFileExtension');
    final file = await _nonOverwritingFile(basePath, dir, name);
    return file.writeAsString(jsonContent);
  }

  static Future<File> _nonOverwritingFile(
      String basePath, String dir, String name) async {
    var candidate = File(basePath);
    if (!await candidate.exists()) return candidate;
    for (var i = 0; i < 1000; i++) {
      candidate = File(path.join(dir, '${name}_${_ts()}$backupFileExtension'));
      if (!await candidate.exists()) return candidate;
    }
    return candidate;
  }

  // ── Restauration sûre ─────────────────────────────────────────────────

  /// API compat (v1) : restaure ou lève [BackupException] si invalide/échec.
  static Future<void> restoreFromFile(File file,
      {String? passphrase, String userId = 'primary'}) async {
    final res = await restoreFromFileDetailed(file,
        passphrase: passphrase, userId: userId);
    if (!res.success) {
      throw BackupException(
        res.errorCode ?? 'RESTORE_FAILED',
        res.errorMessage ?? 'Restauration annulée.',
      );
    }
  }

  /// Restauration détaillée : validation intégrale, sauvegarde de secours
  /// locale AVANT toute écriture, rapport (aucun écrasement silencieux).
  /// [passphrase] requis si sauvegarde portable. Retourne toujours un résultat.
  static Future<BackupRestoreResult> restoreFromFileDetailed(File file,
      {String? passphrase,
      String userId = 'primary',
      bool replaceCollisions = false}) async {
    final String content;
    try {
      if (!await file.exists()) {
        return BackupRestoreResult.failure(
            'BACKUP_FILE_NOT_FOUND', 'Restauration annulée : fichier introuvable.');
      }
      content = await file.readAsString();
    } catch (_) {
      return BackupRestoreResult.failure(
          'BACKUP_JSON_INVALID', 'Restauration annulée : fichier illisible.');
    }
    return restoreFromJsonDetailed(content,
        passphrase: passphrase,
        userId: userId,
        replaceCollisions: replaceCollisions);
  }

  /// Même restauration sûre, à partir du texte JSON (sans fichier : utilisé par
  /// le web et par la sauvegarde du compte KALIX).
  static Future<BackupRestoreResult> restoreFromJsonDetailed(String json,
      {String? passphrase,
      String userId = 'primary',
      bool replaceCollisions = false}) async {
    final result = await validateBackupJson(json, passphrase: passphrase);
    if (!result.isValid || result.summary == null) {
      return BackupRestoreResult.failure(
          result.reason ?? 'BACKUP_VALIDATION_FAILED',
          'Restauration annulée : fichier invalide/non déchiffrable.');
    }
    final summary = result.summary!;
    if (summary.encrypted &&
        summary.encryptionMode == BackupEncryptionMode.portablePassphrase &&
        (passphrase == null || passphrase.isEmpty)) {
      return BackupRestoreResult.failure(
          'PASSPHRASE_REQUIRED', 'Phrase de passe requise pour cette sauvegarde portable.');
    }

    String? safetyPath;
    try {
      safetyPath = await _createPreRestoreSafetyBackup();
    } catch (_) {
      // Best-effort : on continue mais on le signale (pas d'écrasement silencieux).
    }

    final data = summary.data;

    // Protection des données actuelles : par défaut, un identifiant déjà
    // présent est conservé. Le remplacement n'a lieu que sur confirmation
    // explicite (voir BackupsPage).
    final db = DatabaseService.instance;
    final currentTxs =
        await db.getTransactions(includeDeleted: true, userId: userId);
    final currentAccounts =
        await db.getAccounts(includeArchived: true, userId: userId);
    final currentCategories =
        await db.getCategories(includeDeleted: true, userId: userId);
    final currentRecurring =
        await db.getRecurringTransactions(includeDeleted: true, userId: userId);
    final currentGoals =
        await db.getGoals(includeDeleted: true, userId: userId);
    final currentFinance =
        await db.getFinanceEntries(userId: userId, includeArchived: true);

    final signatures = <String, Map<String, Map<String, dynamic>>>{
      'transactions': {
        for (final item in currentTxs) item.id: _transactionSignature(item),
      },
      'accounts': {
        for (final item in currentAccounts) item.id: _accountSignature(item),
      },
      'categories': {
        for (final item in currentCategories) item.id: _categorySignature(item),
      },
      'recurring': {
        for (final item in currentRecurring) item.id: _recurringSignature(item),
      },
      'goals': {
        for (final item in currentGoals) item.id: _goalSignature(item),
      },
      'financeEntries': {
        for (final item in currentFinance) item.id: _financeSignature(item),
      },
    };

    // Un ID déjà présent n'est protégé que si son contenu diffère : rétablir
    // une valeur strictement identique n'écrase aucune donnée utilisateur.
    bool shouldProtect(String section, Map<String, dynamic> json) {
      if (replaceCollisions) return false;
      final id = (json['id'] as String?) ?? '';
      final current = signatures[section]?[id];
      if (current == null) return false;
      final desired = _backupSignature(section, json);
      return !_sameSignature(current, desired);
    }

    String jsonId(Map<String, dynamic> json) => (json['id'] as String?) ?? '';

    var txN = 0, budN = 0, goalN = 0, catN = 0, prefN = 0, docN = 0;
    var accN = 0, catDetailN = 0, recurringN = 0, financeN = 0;
    var profOk = false;
    final warnings = <String>[...summary.warnings];
    final skipped = <String>[];

    if (safetyPath == null) {
      warnings.add('Sauvegarde de secours pré-restauration non créée (chemin indisponible).');
    } else {
      warnings.add('Sauvegarde de secours créée avant restauration : $safetyPath');
    }

    try {
      // Comptes d'abord : les transactions s'y rattachent logiquement.
      for (final accountJson in data.accounts) {
        final id = jsonId(accountJson);
        if (shouldProtect('accounts', accountJson)) {
          skipped.add('account $id: existant conservé (collision d’ID)');
          continue;
        }
        try {
          await _restoreAccount(accountJson, userId: userId);
          accN++;
        } catch (e) {
          skipped.add('account $id: $e');
        }
      }
      // Catégories enrichies (upsert non destructif par ID).
      for (final categoryJson in data.categoryDetails) {
        final id = jsonId(categoryJson);
        if (shouldProtect('categories', categoryJson)) {
          skipped.add('category $id: existante conservée (collision d’ID)');
          continue;
        }
        try {
          await _restoreCategoryDetail(categoryJson, userId: userId);
          catDetailN++;
        } catch (e) {
          skipped.add('category $id: $e');
        }
      }
      // Transactions : upsert par ID via mécanisme existant.
      for (final txJson in data.transactions) {
        final id = jsonId(txJson);
        if (shouldProtect('transactions', txJson)) {
          skipped.add('transaction $id: existante conservée (collision d’ID)');
          continue;
        }
        try {
          await _restoreTransaction(txJson, userId: userId);
          txN++;
        } catch (e) {
          skipped.add('transaction $id: $e');
        }
      }
      // Budgets
      try {
        await _restoreBudgets(data.budgets, userId: userId);
        budN = (data.budgets['categories'] as Map? ?? {}).length +
            (data.budgets['global'] != null ? 1 : 0);
      } catch (e) {
        skipped.add('budgets: $e');
      }
      // Objectifs
      final restorableGoals = data.goals.where((goal) {
        final id = jsonId(goal);
        if (!shouldProtect('goals', goal)) return true;
        skipped.add('goal $id: existant conservé (collision d’ID)');
        return false;
      }).toList();
      try {
        await _restoreGoals(restorableGoals, userId: userId);
        goalN = restorableGoals.length;
      } catch (e) {
        skipped.add('goals: $e');
      }
      // Règles de transactions récurrentes (upsert non destructif par ID).
      for (final ruleJson in data.recurringTransactions) {
        final id = jsonId(ruleJson);
        if (shouldProtect('recurring', ruleJson)) {
          skipped.add('recurring $id: existante conservée (collision d’ID)');
          continue;
        }
        try {
          await _restoreRecurring(ruleJson, userId: userId);
          recurringN++;
        } catch (e) {
          skipped.add('recurring $id: $e');
        }
      }
      // Patrimoine Finance 360 (comptes/actifs/passifs, v15).
      for (final financeJson in data.financeEntries) {
        final id = jsonId(financeJson);
        if (shouldProtect('financeEntries', financeJson)) {
          skipped.add('financeEntry $id: existante conservée (collision d’ID)');
          continue;
        }
        try {
          await _restoreFinanceEntry(financeJson, userId: userId);
          financeN++;
        } catch (e) {
          skipped.add('financeEntry $id: $e');
        }
      }
      // Catégories (fusion non destructive : ajout des absentes)
      if (data.categories.isNotEmpty) {
        try {
          final existingDb = await DatabaseService.instance
              .getCategories(includeDeleted: true, userId: userId);
          final lower =
              existingDb.map((c) => c.name.toLowerCase()).toSet();
          final now = DateTime.now().toUtc();
          for (final c in data.categories) {
            final name = c.trim();
            if (name.isEmpty) continue;
            if (lower.contains(name.toLowerCase())) continue;
            final category = Category(
              id: 'cat_restore_${now.microsecondsSinceEpoch}_${name.hashCode & 0xffff}',
              name: name,
              userId: userId,
              createdAt: now,
              updatedAt: now,
            );
            await DatabaseService.instance
                .insertCategory(category, userId: userId);
            await CategoryService.addCategory(name, userId: userId);
            lower.add(name.toLowerCase());
            catN++;
          }
        } catch (e) {
          skipped.add('categories: $e');
        }
      }
      // Règles de catégorisation apprises : ajout de celles qui manquent.
      if (data.categoryRules.isNotEmpty) {
        try {
          String signature(List<String> keywords, String category) =>
              jsonEncode([keywords, category]);
          final known = {
            for (final rule in await DatabaseService.instance
                .getCategoryRules(userId: userId))
              signature(rule.keywords, rule.category),
          };
          for (final json in data.categoryRules) {
            final keywords = [
              for (final k in json['keywords'] as List? ?? const []) '$k',
            ];
            final category = '${json['category'] ?? ''}';
            if (category.isEmpty || keywords.every((k) => k.trim().isEmpty)) {
              continue;
            }
            if (!known.add(signature(keywords, category))) continue;
            await DatabaseService.instance.insertCategoryRule(
              TransactionRule(
                keywords: keywords,
                category: category,
                priority: (json['priority'] as num?)?.toInt() ?? 100,
                userDefined: true,
              ),
              userId: userId,
            );
          }
        } catch (e) {
          skipped.add('règles de catégorisation: $e');
        }
      }
      // Préférences sûres (liste blanche) — ne restaure que les clés connues.
      if (data.preferences.isNotEmpty) {
        prefN = await _restorePreferences(data.preferences, skipped);
      }
      try {
        await _restoreLists(data.preferences, userId: userId);
      } catch (e) {
        skipped.add('entre amis et voyages: $e');
      }
      // Profil
      if (data.profile != null) {
        try {
          await _restoreProfile(data.profile!, userId: userId);
          profOk = true;
        } catch (e) {
          skipped.add('profile: $e');
        }
      }
      // Cartes du portefeuille : seules les cartes absentes sont ajoutées.
      if (data.walletCards.isNotEmpty) {
        try {
          final known = {
            for (final c
                in await WalletService.instance.getCards(userId: userId))
              c.id
          };
          for (final json in data.walletCards) {
            final card = WalletCard.fromJson(json);
            if (!known.contains(card.id)) {
              await WalletService.instance.saveCard(card, userId: userId);
            }
          }
        } catch (e) {
          skipped.add('cartes: $e');
        }
      }
      // Documents/justificatifs (restauration relations + fichiers quand présents)
      if (data.documents.isNotEmpty) {
        try {
          docN = await DocumentService.importFromBackup(data.documents, userId: userId);
          final missing = data.documents.where((d) => d['contentBase64'] == null).length;
          if (missing > 0) {
            warnings.add('$missing document(s) sans contenu (fichier manquant/corrompu dans la sauvegarde) : métadonnées restaurées.');
          }
        } catch (e) {
          skipped.add('documents: $e');
        }
      }
    } catch (e) {
      return BackupRestoreResult.failure('RESTORE_FAILED', 'Restauration interrompue: $e',
          preRestoreBackupPath: safetyPath, warnings: warnings);
    }

    if (skipped.isNotEmpty) {
      warnings.add('Éléments ignorés (détails): ${skipped.length} — voir rapport.');
    }

    return BackupRestoreResult(
      success: skipped.isEmpty,
      errorCode: skipped.isEmpty ? null : 'RESTORE_PARTIAL',
      errorMessage: skipped.isEmpty ? null : 'Restauration partielle: certains éléments ignorés.',
      preRestoreBackupPath: safetyPath,
      transactionsRestored: txN,
      budgetsRestored: budN,
      goalsRestored: goalN,
      categoriesRestored: catN,
      categoryDetailsRestored: catDetailN,
      accountsRestored: accN,
      recurringRestored: recurringN,
      financeEntriesRestored: financeN,
      profileRestored: profOk,
      preferencesRestored: prefN,
      documentsRestored: docN,
      warnings: warnings,
      skipped: skipped,
    );
  }

  /// Répertoire optionnel pour artefacts de test (sauvegarde de secours).
  @visibleForTesting
  static String? testBackupDirectory;

  static Future<String?> _createPreRestoreSafetyBackup() async {
    final dir = testBackupDirectory ?? await defaultDirectory;
    final json = await createBackupJson(encrypt: true, encryptionMode: BackupEncryptionMode.localKey, userId: AppScope.activeUserId);
    final file = await _nonOverwritingFile(
        path.join(dir, '${_defaultFileName}_pre_restore$backupFileExtension'),
        dir,
        '${_defaultFileName}_pre_restore');
    await file.writeAsString(json);
    return file.path;
  }

  /// Ajoute ce qui manque, sans rien remplacer.
  static Future<void> _restoreLists(Map<String, dynamic> prefsIn,
      {required String userId}) async {
    List<Map<String, dynamic>> read(String key) => [
          if (prefsIn[key] case final String raw)
            for (final j in jsonDecode(raw) as List)
              Map<String, dynamic>.from(j as Map)
        ];

    final friends = read('kalix_friends');
    if (friends.isNotEmpty) {
      final current = await FriendsService.load(userId: userId);
      final ids = {for (final e in current) e.id};
      await FriendsService.save([
        ...current,
        for (final j in friends)
          if (!ids.contains(j['id'])) SharedExpense.fromJson(j)
      ], userId: userId);
    }
    final trips = read('kalix_trips');
    if (trips.isNotEmpty) {
      final current = await TripsService.load(userId: userId);
      final names = {for (final t in current) t.name};
      await TripsService.save([
        ...current,
        for (final j in trips)
          if (!names.contains(j['name'])) Trip.fromJson(j)
      ], userId: userId);
    }
    final coins = read('kalix_coins');
    if (coins.isNotEmpty) {
      final current = await CoinService.load(userId: userId);
      final ids = {for (final c in current) c.id};
      await CoinService.save([
        ...current,
        for (final j in coins)
          if (!ids.contains(j['id'])) Coin.fromJson(j)
      ], userId: userId);
    }
  }

  static Future<int> _restorePreferences(
      Map<String, dynamic> prefsIn, List<String> skipped) async {
    const allowed = <String>{
      'tena_locale',
      'tena_theme',
      'tena_currency',
      'tena_onboarding_done',
      'tena_backup_auto_enabled',
      // 'tena_budget_categories' gérée via CategoryService (fusion sûre)
    };
    final prefs = await SharedPreferences.getInstance();
    var n = 0;
    for (final e in prefsIn.entries) {
      if (!allowed.contains(e.key)) continue;
      try {
        final v = e.value;
        if (v is bool) {
          await prefs.setBool(e.key, v);
        } else if (v is int) {
          await prefs.setInt(e.key, v);
        } else if (v is double) {
          await prefs.setDouble(e.key, v);
        } else if (v is String) {
          await prefs.setString(e.key, v);
        } else {
          continue;
        }
        n++;
      } catch (err) {
        skipped.add('pref ${e.key}: $err');
      }
    }
    return n;
  }

  static Future<void> _restoreAccount(Map<String, dynamic> json,
      {String userId = 'primary'}) async {
    final account = Account.fromJson(json);
    await DatabaseService.instance.insertAccount(account, userId: userId);
  }

  static Future<void> _restoreCategoryDetail(Map<String, dynamic> json,
      {String userId = 'primary'}) async {
    final category = Category.fromJson(json);
    // Le profil de restauration est prioritaire : on rattache la ligne au
    // scope cible sans modifier l'identifiant stable de la catégorie.
    final scoped = Category(
      id: category.id,
      name: category.name,
      color: category.color,
      iconCodePoint: category.iconCodePoint,
      iconFontFamily: category.iconFontFamily,
      iconFontPackage: category.iconFontPackage,
      validationRules: category.validationRules,
      isSystem: category.isSystem,
      isDeleted: category.isDeleted,
      userId: userId,
      createdAt: category.createdAt,
      updatedAt: category.updatedAt,
      parentId: category.parentId,
    );
    await DatabaseService.instance.insertCategory(scoped, userId: userId);
  }

  static Future<void> _restoreRecurring(Map<String, dynamic> json,
      {String userId = 'primary'}) async {
    final rule = RecurringTransaction.fromJson(json);
    final scoped = RecurringTransaction(
      id: rule.id,
      name: rule.name,
      amountCents: rule.amountCents,
      category: rule.category,
      description: rule.description,
      type: rule.type,
      accountId: rule.accountId,
      transferAccountId: rule.transferAccountId,
      frequency: rule.frequency,
      dayOfMonth: rule.dayOfMonth,
      dayOfWeek: rule.dayOfWeek,
      startDate: rule.startDate,
      endDate: rule.endDate,
      lastGeneratedDate: rule.lastGeneratedDate,
      nextGenerationDate: rule.nextGenerationDate,
      isActive: rule.isActive,
      isDeleted: rule.isDeleted,
      userId: userId,
      createdAt: rule.createdAt,
      updatedAt: rule.updatedAt,
    );
    await DatabaseService.instance
        .insertRecurringTransaction(scoped, userId: userId);
  }

  static Future<void> _restoreFinanceEntry(Map<String, dynamic> json,
      {String userId = 'primary'}) async {
    final entry = FinanceEntry.fromJson(json);
    await DatabaseService.instance.insertFinanceEntry(entry, userId: userId);
  }

  static Future<void> _restoreTransaction(Map<String, dynamic> json,
      {String userId = 'primary'}) async {
    final centsRaw = json['amountCents'];
    final transaction = Transaction(
      id: json['id'] as String,
      amountCents: centsRaw is num
          ? centsRaw.round()
          : Money.fromEuros((json['amount'] as num?)?.toDouble() ?? 0).cents,
      category: (json['category'] ?? 'Autre') as String,
      description: (json['description'] ?? '') as String,
      date: DateTime.parse(json['date'] as String),
      type: TransactionType.values.asNameMap()[json['type']] ??
          TransactionType.expense,
      notes: json['notes'] as String? ?? '',
      tags: Transaction.tagsFromJson(json['tags']),
      isDeleted: json['isDeleted'] as bool? ?? false,
      accountId: json['accountId'] as String? ?? 'default',
      transferAccountId: json['transferAccountId'] as String?,
      isReconciled: json['isReconciled'] as bool? ?? false,
      refundOf: json['refundOf'] as String?,
    );
    await DatabaseService.instance.insertTransaction(transaction, userId: userId);
  }

  static Future<void> _restoreBudgets(Map<String, dynamic> json,
      {String userId = 'primary'}) async {
    final global = (json['global'] as num?)?.toDouble();
    if (global != null && global > 0) {
      await BudgetService.setGlobalBudget(global, userId: userId);
    }
    final categories = json['categories'] as Map? ?? {};
    // Compat: ancien format (prefs) = montant devise; format DB exporté (v8+) =
    // centimes avec unit:'cents' via BudgetEntry.amountCents. BudgetService
    // attend un montant (API existante) — conversion défensive.
    final unit = json['unit'] as String?;
    for (final entry in categories.entries) {
      final raw = (entry.value as num?)?.toDouble() ?? 0;
      if (raw <= 0) continue;
      final amount = unit == 'cents' ? raw / 100.0 : raw;
      await BudgetService.setCategoryBudget(entry.key.toString(), amount,
          userId: userId);
    }
    // Plafonds semaine/année : ajout de ceux qui manquent, sans écraser.
    final periods = json['periods'];
    if (periods is List) {
      final existing =
          await DatabaseService.instance.getPeriodBudgets(userId: userId);
      for (final raw in periods.whereType<Map>()) {
        final category = '${raw['category'] ?? ''}';
        final period = BudgetPeriod.values.asNameMap()[raw['period']];
        final cents = (raw['amountCents'] as num?)?.round() ?? 0;
        if (category.isEmpty || period == null || cents <= 0) continue;
        if (existing.any((b) => b.category == category && b.period == period)) {
          continue;
        }
        await DatabaseService.instance
            .setPeriodBudget(category, period, cents, userId: userId);
      }
    }
    // Absent des sauvegardes antérieures : le réglage en place est conservé.
    final carryOver = json['carryOver'];
    if (carryOver is List) {
      for (final key in categories.keys) {
        final category = key.toString();
        if (((categories[key] as num?) ?? 0) <= 0) continue;
        await BudgetService.setCategoryBudgetCarryOver(
            category, carryOver.contains(category),
            userId: userId);
      }
    }
  }

  static Future<void> _restoreGoals(List<Map<String, dynamic>> json,
      {String userId = 'primary'}) async {
    final goals = json.map((e) {
      final targetCents = e['targetCents'] != null
          ? (e['targetCents'] as num).toInt()
          : (((e['target'] as num?) ?? 0.0) * 100).round();
      final savedCents = e['savedCents'] != null
          ? (e['savedCents'] as num).toInt()
          : (((e['saved'] as num?) ?? 0.0) * 100).round();
      return Goal(
        id: e['id'] as String,
        name: e['name'] as String,
        targetCents: targetCents,
        savedCents: savedCents,
        createdAt: DateTime.tryParse(e['createdAt'] as String? ?? '') ?? DateTime.now(),
        updatedAt: DateTime.tryParse(e['updatedAt'] as String? ?? '') ?? DateTime.now(),
      );
    }).toList();
    await GoalService.saveGoals(goals, userId: userId);
  }

  static Future<void> _restoreProfile(Map<String, dynamic> json,
      {String? userId}) async {
    userId ??= AppScope.activeUserId;
    await UserProfileService.saveProfile(UserProfile.fromJson(json),
        userId: userId);
  }

  // ── Utilitaires fichiers (locaux, choix utilisateur) ──────────────────

  static Future<List<File>> listBackupFiles({String? directory}) async {
    final dir = directory ?? await defaultDirectory;
    final directoryObj = Directory(dir);
    if (!await directoryObj.exists()) return [];
    return directoryObj
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith(backupFileExtension))
        .toList()
      ..sort((a, b) => b.statSync().modified.compareTo(a.statSync().modified));
  }

  static Future<void> deleteBackupFile(File file) async {
    if (await file.exists()) await file.delete();
  }
}

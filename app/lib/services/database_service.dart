import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' hide Category;
import 'package:csv/csv.dart';
import 'package:path/path.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
// IMPORTANT : ne pas supprimer cet import (factory mobile). Voir HEAD.
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../models/csv_safe.dart';
import '../models/period_budget.dart';
import '../models/account.dart';
import '../models/banking/bank_card.dart';
import '../models/banking/bank_connection.dart';
import '../models/banking/bank_import.dart';
import '../models/banking/bank_institution.dart';
import '../models/banking/bank_transaction.dart';
import '../models/transaction.dart' as model;
import '../models/date_text.dart';
import '../models/finance_entry.dart';
import '../models/loan_terms.dart';
import '../models/transaction_document.dart';
import '../models/category.dart';
import '../models/recurring_transaction.dart';
import '../models/money.dart';
import 'transaction_rule_service.dart';
import 'crypto_service.dart';
import 'import_service.dart';
import '../core/platform_info.dart';
import 'db_factory.dart';

/// Modèle léger pour un budget de catégorie (lu/écrit via [DatabaseService]).
class BudgetEntry {
  final String id;
  final String? category;

  /// Montant canonique en centimes entiers.
  final int amountCents;

  final bool isDeleted;

  /// Si vrai, le solde non dépensé de ce budget se reporte sur le mois
  /// suivant (KALIX-F07551–07600). Désactivé par défaut : un budget existant
  /// garde son comportement d'origine (montant fixe, pas de report).
  final bool carryOverEnabled;

  const BudgetEntry({
    required this.id,
    this.category,
    required this.amountCents,
    this.isDeleted = false,
    this.carryOverEnabled = false,
  });
}

/// Modèle léger pour un objectif d'épargne (lu/écrit via [DatabaseService]).
class GoalEntry {
  final String id;
  final String name;
  final int targetCents;
  final int savedCents;
  final String category;
  final String? targetDate;
  final int? recurringAmountCents;
  final String? recurringStartDate;
  final String milestones; // JSON array as string
  final String createdAt;
  final String updatedAt;
  final bool isDeleted;

  const GoalEntry({
    required this.id,
    required this.name,
    required this.targetCents,
    required this.savedCents,
    this.category = 'other',
    this.targetDate,
    this.recurringAmountCents,
    this.recurringStartDate,
    this.milestones = '[25,50,75,100]',
    required this.createdAt,
    required this.updatedAt,
    this.isDeleted = false,
  });
}

/// Contexte pour le pipeline d'import (empreintes/IDs existants, scopés userId).
class ImportContext {
  final Set<String> fingerprints;
  final Map<String, String> existingIds; // id -> fingerprint
  final List<ExistingTransactionRef> existingTransactions;
  final Set<String> knownCategories;
  final Set<String> knownAccountIds;

  const ImportContext({
    required this.fingerprints,
    required this.existingIds,
    this.existingTransactions = const [],
    this.knownCategories = const {},
    this.knownAccountIds = const {},
  });
}

/// Résultat du commit d'un plan d'import (LOT 2).
class ImportCommitResult {
  final int imported;
  final int updated;
  final int skipped;
  final List<String> conflicts;

  /// Identifiants des lignes réellement créées (hors mises à jour par ID
  /// canonique) : seules celles-ci peuvent être supprimées sans risque par
  /// une annulation d'import (KALIX-F04401–04450).
  final List<String> insertedIds;

  const ImportCommitResult({
    this.imported = 0,
    this.updated = 0,
    this.skipped = 0,
    this.conflicts = const [],
    this.insertedIds = const [],
  });
}

class DatabaseService {
  static final DatabaseService instance = DatabaseService._internal();

  static Database? _database;

  DatabaseService._internal();

  /// Chemin DB imposé pour les tests (isolation). Null en production.
  @visibleForTesting
  static String? testDatabasePath;

  /// Réinitialise le singleton pour les tests (ferme la base en cache).
  @visibleForTesting
  static void resetForTesting() {
    _database = null;
  }

  /// Ferme la base sans la supprimer : la prochaine lecture la rouvre.
  @visibleForTesting
  static Future<void> closeForTest() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) await db.close();
  }

  /// Ferme et supprime la DB de test si [testDatabasePath] est défini.
  @visibleForTesting
  static Future<void> resetAndDeleteTestDatabase() async {
    final db = _database;
    _database = null;
    if (db != null && db.isOpen) {
      try { await db.close(); } catch (_) {}
    }
    final path = testDatabasePath;
    if (path != null) {
      try { await databaseFactory.deleteDatabase(path); } catch (_) {
        try { await File(path).delete(); } catch (_) {}
      }
    }
  }

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// v1-v9 existants ; v10 montants canoniques en centimes ; v11 patrimoine ;
  /// v12 comptes financiers locaux et rapprochement bancaire ;
  /// v13 catégories enrichies (couleur, icône, validation) + transactions récurrentes ;
  /// v14 module bancaire : opérations de relevé, imports multi-formats,
  /// cartes, établissements et connexions déclaratives (aucun secret stocké).
  static const int _schemaVersion = 26;
  static int _storedSchemaVersion = 0;
  static String? _migrationMessage;

  Future<Database> _initDatabase() async {
    await initDatabaseFactory();
    final path = testDatabasePath ?? await _resolveProductionDatabasePath();
    return openDatabase(
      path,
      version: _schemaVersion,
      onCreate: (db, version) async {
        await _createSchema(db);
        await _migrateToV22(db);
        await _migrateToV23(db);
        await _migrateToV24(db);
        await _ensureDefaultAccount(db);
        await _createIndexes(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _migrateToV2(db);
        if (oldVersion < 3) await _migrateToV3(db);
        if (oldVersion < 4) await _createUserProfileSchema(db);
        if (oldVersion < 5) {
          await _createBudgetsSchema(db);
          await _createGoalsSchema(db);
        }
        if (oldVersion < 6) await _migrateToV6(db);
        if (oldVersion < 7) await _migrateToV7(db);
        if (oldVersion < 8) await _migrateToV8(db);
        if (oldVersion < 9) await _createDocumentsSchema(db);
        if (oldVersion < 10) await _migrateToV10(db);
        if (oldVersion < 11) await _createFinanceEntriesSchema(db);
        if (oldVersion < 12) await _migrateToV12(db);
        if (oldVersion < 13) await _migrateToV13(db);
        // Le schéma bancaire v14 doit être appliqué avant les tables de
        // conversation v15 ; l'ancien saut direct v13 -> v15 l'omettait.
        if (oldVersion < 14) await _migrateToV14(db);
        if (oldVersion < 15) await _migrateToV15(db);
        if (oldVersion < 16) await _migrateToV16(db);
        if (oldVersion < 17) await _migrateToV17(db);
        if (oldVersion < 18) await _migrateToV18(db);
        if (oldVersion < 19) await _migrateToV19(db);
        if (oldVersion < 20) await _migrateToV20(db);
        if (oldVersion < 21) await _migrateToV21(db);
        if (oldVersion < 22) await _migrateToV22(db);
        if (oldVersion < 23) await _migrateToV23(db);
        if (oldVersion < 24) await _migrateToV24(db);
        if (oldVersion < 25) await _migrateToV25(db);
        if (oldVersion < 26) await _migrateToV26(db);

        _storedSchemaVersion = newVersion;
        _checkAndSetMigrationMessage(oldVersion, newVersion);
        await _createIndexes(db);
      },
    );
  }

  Future<String> _resolveProductionDatabasePath() async {
    if (PlatformInfo.isWindows || PlatformInfo.isMacOS || PlatformInfo.isLinux) {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      final newPath = join(dir.path, 'kalix.db');
      // Migration douce depuis l'ancien emplacement sqflite, sans perte.
      // Préserve les fichiers WAL/SHM et vérifie l'intégrité.
      try {
        final legacyPath = join(await getDatabasesPath(), 'tena_budget.db');
        if (!await File(newPath).exists() && await File(legacyPath).exists()) {
          // Copie la base principale
          await File(legacyPath).copy(newPath);
          // Copie les fichiers WAL/SHM s'ils existent (mode WAL actif)
          final legacyWal = '$legacyPath-wal';
          final legacyShm = '$legacyPath-shm';
          final newWal = '$newPath-wal';
          final newShm = '$newPath-shm';
          if (await File(legacyWal).exists()) {
            await File(legacyWal).copy(newWal);
          }
          if (await File(legacyShm).exists()) {
            await File(legacyShm).copy(newShm);
          }
          // Vérification d'intégrité basique après migration
          await _verifyDatabaseIntegrity(newPath);
        }
      } catch (e) {
        // L'ancien fichier peut être absent ou verrouillé : on continue
        // mais on log l'erreur pour diagnostic.
        debugPrint('Migration base tena_budget.db: $e');
      }
      return newPath;
    }
    // Web : nom logique dans IndexedDB (aucun système de fichiers).
    if (PlatformInfo.isWeb) return 'kalix.db';
    final dir = await getDatabasesPath();
    return join(dir, 'kalix.db');
  }

  /// Vérification d'intégrité rapide de la base SQLite après migration.
  Future<void> _verifyDatabaseIntegrity(String path) async {
    try {
      final db = await openDatabase(path, readOnly: true);
      await db.rawQuery('PRAGMA quick_check');
      await db.close();
    } catch (e) {
      debugPrint('Vérification intégrité base échouée: $e');
      // Ne bloque pas le démarrage, mais alerte
    }
  }

  Future<bool> _columnExists(Database db, String table, String column) async {
    final info = await db.rawQuery("PRAGMA table_info('$table')");
    return info.any((row) => row['name'] == column);
  }

  Future<bool> _tableExists(Database db, String table) async {
    final rows = await db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=? LIMIT 1",
      [table],
    );
    return rows.isNotEmpty;
  }

  Future<void> _addColumnIfMissing(Database db, String table, String ddl) async {
    // Une base ancienne peut ne pas encore contenir la table : les migrations
    // de colonnes doivent alors être ignorées, la table étant créée ensuite par
    // `CREATE TABLE IF NOT EXISTS` avec sa structure complète.
    if (!await _tableExists(db, table)) return;
    final col = RegExp(r'ADD COLUMN\s+(\w+)', caseSensitive: false).firstMatch(ddl)?.group(1);
    if (col != null && await _columnExists(db, table, col)) return;
    await db.execute(ddl);
  }

  Future<void> _migrateToV6(Database db) async {
    await _addColumnIfMissing(db, 'transactions', 'ALTER TABLE transactions ADD COLUMN userId TEXT NOT NULL DEFAULT "primary"');
    await _addColumnIfMissing(db, 'budgets', 'ALTER TABLE budgets ADD COLUMN userId TEXT NOT NULL DEFAULT "primary"');
    await _addColumnIfMissing(db, 'goals', 'ALTER TABLE goals ADD COLUMN userId TEXT NOT NULL DEFAULT "primary"');
  }

  Future<void> _migrateToV8(Database db) async {
    if (!await _columnExists(db, 'user_profile', 'userId')) {
      await db.execute('ALTER TABLE user_profile ADD COLUMN userId TEXT NOT NULL DEFAULT "primary"');
    }
  }

  /// v10 : introduit la colonne canonique `amount_cents` (entiers, chiffrés)
  /// sans supprimer ni réécrire l'ancienne colonne `amount`. La migration est
  /// donc additive et réversible : les versions précédentes de l'application
  /// continuent de lire `amount`, et aucune donnée financière n'est perdue.
  Future<void> _migrateToV10(Database db) async {
    await _addColumnIfMissing(db, 'transactions', 'ALTER TABLE transactions ADD COLUMN amount_cents TEXT');
    final rows = await db.query('transactions', columns: ['id', 'amount', 'amount_cents']);
    for (final row in rows) {
      final existing = '${row['amount_cents'] ?? ''}';
      if (existing.isNotEmpty) continue;
      final cents = await _legacyAmountToCents(row['amount']);
      await db.update(
        'transactions',
        {'amount_cents': await CryptoService.encrypt(cents.toString())},
        where: 'id = ?',
        whereArgs: [row['id']],
      );
    }

    // Les budgets stockaient des euros dans la colonne `amount_cents`
    // (nom trompeur). On convertit une seule fois vers de vrais centimes.
    final budgets = await db.query('budgets', columns: ['id', 'userId', 'amount_cents']);
    for (final row in budgets) {
      final raw = '${row['amount_cents'] ?? '0'}';
      final cents = await _legacyAmountToCents(raw);
      await db.update(
        'budgets',
        {'amount_cents': await CryptoService.encrypt(cents.toString())},
        where: 'id = ? AND userId = ?',
        whereArgs: [row['id'], row['userId'] ?? 'primary'],
      );
    }
  }

  /// Convertit une valeur historique en centimes.
  ///
  /// Les bases v3+ contiennent des euros chiffrés (ex. `"12.5"`). Une base
  /// encore plus ancienne contient un REAL en clair. Dans les deux cas la
  /// valeur source est en euros, jamais en centimes.
  Future<int> _legacyAmountToCents(Object? raw) async {
    final text = '${raw ?? '0'}';
    double euros;
    try {
      euros = await CryptoService.decryptNumber(text);
    } catch (_) {
      euros = double.tryParse(text) ?? 0;
    }
    return Money.fromEuros(euros).cents;
  }

  Future<void> _migrateToV7(Database db) async {
    await _addColumnIfMissing(db, 'goals', 'ALTER TABLE goals ADD COLUMN category TEXT NOT NULL DEFAULT "other"');
    await _addColumnIfMissing(db, 'goals', 'ALTER TABLE goals ADD COLUMN target_date TEXT');
    await _addColumnIfMissing(db, 'goals', 'ALTER TABLE goals ADD COLUMN recurring_amount_cents TEXT');
    await _addColumnIfMissing(db, 'goals', 'ALTER TABLE goals ADD COLUMN recurring_start_date TEXT');
    await _addColumnIfMissing(db, 'goals', "ALTER TABLE goals ADD COLUMN milestones TEXT NOT NULL DEFAULT '[25,50,75,100]'");
    const epoch = "'1970-01-01T00:00:00Z'";
    await _addColumnIfMissing(db, 'goals', "ALTER TABLE goals ADD COLUMN created_at TEXT NOT NULL DEFAULT $epoch");
    await _addColumnIfMissing(db, 'goals', "ALTER TABLE goals ADD COLUMN updated_at TEXT NOT NULL DEFAULT $epoch");
  }

  Future<void> _createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        amount REAL NOT NULL,
        amount_cents TEXT,
        category TEXT NOT NULL,
        description TEXT NOT NULL,
        date TEXT NOT NULL,
        type TEXT NOT NULL,
        notes TEXT NOT NULL DEFAULT '',
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        account_id TEXT NOT NULL DEFAULT 'default',
        transfer_account_id TEXT,
        is_reconciled INTEGER NOT NULL DEFAULT 0,
        tags TEXT NOT NULL DEFAULT '',
        refund_of TEXT
      )
    ''');
    await _createUserProfileSchema(db);
    await _createBudgetsSchema(db);
    await _createGoalsSchema(db);
    await _createDocumentsSchema(db);
    await _createFinanceEntriesSchema(db);
    await _createAccountsSchema(db);
    await _createCategoriesSchema(db);
    await _createRecurringTransactionsSchema(db);
    await _createBankSchemas(db);
    // Ensure AI conversation tables exist (new in schema version 15).
    await _createAiConversationSchema(db);
    await _createCategoryRulesSchema(db);
    // Installation neuve : les catégories système doivent exister tout de
    // suite, sans attendre une migration depuis SharedPreferences.
    await _migrateCategoriesFromPrefs(db);
  }

  /// v12 — comptes financiers locaux (contenants réels).
  ///
  /// Le nom et les notes sont chiffrés au repos. Les soldes initiaux sont des
  /// centimes entiers chiffrés. Les identifiants restent en clair car ils sont
  /// techniques (clés étrangères) et ne contiennent aucune donnée personnelle.
  Future<void> _createAccountsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS accounts (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        type TEXT NOT NULL DEFAULT 'checking',
        currency TEXT NOT NULL DEFAULT 'EUR',
        initial_balance_cents TEXT NOT NULL,
        institution_id TEXT,
        iban TEXT,
        account_number TEXT,
        provider_account_id TEXT,
        is_primary INTEGER NOT NULL DEFAULT 0,
        notes TEXT,
        is_archived INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        term_details TEXT
      )
    ''');
  }

  /// v14 — module bancaire local.
  Future<void> _createAiConversationSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_conversations (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        last_activity INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS ai_messages (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        conversation_id TEXT NOT NULL,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        timestamp INTEGER NOT NULL,
        FOREIGN KEY(conversation_id) REFERENCES ai_conversations(id) ON DELETE CASCADE
      )
    ''');
  }

  Future<void> _migrateToV15(Database db) async {
    await _createAiConversationSchema(db);
  }

  Future<void> _migrateToV16(Database db) async {
    await _createCategoryRulesSchema(db);
  }

  /// v17 — report du solde non dépensé d'un budget de catégorie au mois
  /// suivant (KALIX-F07551–07600, désactivé par défaut pour ne pas changer
  /// le comportement d'un budget déjà réglé).
  Future<void> _migrateToV17(Database db) async {
    await _addColumnIfMissing(
        db, 'budgets', 'ALTER TABLE budgets ADD COLUMN carry_over INTEGER NOT NULL DEFAULT 0');
  }

  /// v23 — date de dernière modification des transactions, pour départager
  /// deux appareils synchronisés. Les lignes antérieures restent à NULL.
  Future<void> _migrateToV23(Database db) async {
    await _addColumnIfMissing(
        db, 'transactions', 'ALTER TABLE transactions ADD COLUMN updated_at TEXT');
  }

  /// v24 — suppression réversible et date de modification des plafonds, pour
  /// qu'ils puissent être synchronisés.
  Future<void> _migrateToV24(Database db) async {
    await _addColumnIfMissing(db, 'period_budgets',
        'ALTER TABLE period_budgets ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0');
    await _addColumnIfMissing(db, 'period_budgets',
        'ALTER TABLE period_budgets ADD COLUMN updated_at TEXT');
  }

  static String _nowStamp() => DateTime.now().toUtc().toIso8601String();

  /// Données échangées par la synchronisation entre appareils : comptes,
  /// transactions, catégories, récurrences, budgets, plafonds et objectifs
  /// (suppressions comprises),
  /// avec leur date de modification.
  Future<Map<String, dynamic>> syncSnapshot({String userId = 'primary'}) async {
    final db = await database;
    final rows =
        await db.query('transactions', where: 'userId = ?', whereArgs: [userId]);
    final transactions = <Map<String, dynamic>>[];
    for (final row in rows) {
      final t = await _toTransaction(row);
      transactions.add({
        'id': t.id,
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
        'refundOf': t.refundOf,
        'updatedAt': row['updated_at'],
      });
    }
    final accounts = await getAccounts(includeArchived: true, userId: userId);
    Future<List<Map<String, Object?>>> rowsOf(String table) =>
        db.query(table, where: 'userId = ?', whereArgs: [userId]);
    final budgets = <Map<String, dynamic>>[];
    for (final row in await rowsOf('budgets')) {
      final b = await _budgetFromRow(row);
      budgets.add({
        'id': b.id,
        'category': b.category,
        'amountCents': b.amountCents,
        'carryOver': b.carryOverEnabled,
        'isDeleted': b.isDeleted,
        'updatedAt': row['updated_at'],
      });
    }
    final goals = <Map<String, dynamic>>[];
    for (final row in await rowsOf('goals')) {
      final g = await _goalFromRow(row);
      goals.add({
        'id': g.id,
        'name': g.name,
        'targetCents': g.targetCents,
        'savedCents': g.savedCents,
        'category': g.category,
        'targetDate': g.targetDate,
        'recurringAmountCents': g.recurringAmountCents,
        'recurringStartDate': g.recurringStartDate,
        'milestones': g.milestones,
        'createdAt': g.createdAt,
        'isDeleted': g.isDeleted,
        'updatedAt': g.updatedAt,
      });
    }
    final periods = <Map<String, dynamic>>[];
    for (final row in await rowsOf('period_budgets')) {
      periods.add({
        'id': row['id'],
        'category': await CryptoService.decrypt(row['category'] as String),
        'period': row['period'],
        'amountCents':
            int.parse(await CryptoService.decrypt(row['amount_cents'] as String)),
        'isDeleted': row['is_deleted'] == 1,
        'updatedAt': row['updated_at'],
      });
    }
    return {
      'transactions': transactions,
      'purged': (await _purgedIds(userId)).toList(),
      'accounts': [for (final a in accounts) a.toJson()],
      'budgets': budgets,
      'goals': goals,
      'periodBudgets': periods,
      'categories': [
        for (final c in await getCategories(includeDeleted: true, userId: userId))
          c.toJson(),
      ],
      'recurring': [
        for (final r
            in await getRecurringTransactions(includeDeleted: true, userId: userId))
          r.toJson(),
      ],
    };
  }

  /// Vrai si la version reçue doit remplacer la version locale.
  static bool _incomingWins(Object? incoming, Object? local) {
    final theirs = DateTime.tryParse('${incoming ?? ''}');
    if (theirs == null) return false;
    final mine = DateTime.tryParse('${local ?? ''}');
    return mine == null || theirs.isAfter(mine);
  }

  static bool _isPristineDefault(Account a) =>
      a.id == 'default' &&
      a.name == 'Compte principal' &&
      a.initialBalanceCents == 0 &&
      a.updatedAt.isAtSameMomentAs(a.createdAt);

  /// Fusionne un instantané reçu : ce qui manque est ajouté, ce qui existe
  /// n'est remplacé que par une version strictement plus récente. Tout ou
  /// rien. Renvoie le nombre de lignes modifiées.
  Future<int> applySyncSnapshot(Map<String, dynamic> data,
      {String userId = 'primary'}) async {
    final incomingAccounts = [
      for (final raw in data['accounts'] as List? ?? const [])
        Account.fromJson(Map<String, dynamic>.from(raw as Map)),
    ];
    final knownAccounts = {
      for (final a in await getAccounts(includeArchived: true, userId: userId))
        a.id: a,
    };
    final accountRows = <Map<String, Object?>>[];
    for (final account in incomingAccounts) {
      final known = knownAccounts[account.id];
      if (known != null) {
        // Le compte principal est créé tout seul à l'installation : sa date
        // est celle de l'installation, elle ne doit jamais départager.
        if (_isPristineDefault(account)) continue;
        if (!_isPristineDefault(known) &&
            !account.updatedAt.isAfter(known.updatedAt)) {
          continue;
        }
      }
      accountRows.add(await _accountToRow(account, userId: userId));
    }

    final db = await database;
    final local = {
      for (final row in await db.query('transactions',
          columns: ['id', 'updated_at'], where: 'userId = ?', whereArgs: [userId]))
        row['id'] as String: row['updated_at'] as String?,
    };
    // Une suppression définitive l'emporte : la ligne ne doit pas revenir.
    final purged = await _purgedIds(userId);
    final newlyPurged = {
      for (final id in data['purged'] as List? ?? const []) id as String,
    }.difference(purged);
    purged.addAll(newlyPurged);
    final txRows = <Map<String, Object?>>[];
    for (final raw in data['transactions'] as List? ?? const []) {
      final json = Map<String, dynamic>.from(raw as Map);
      final id = json['id'] as String;
      if (purged.contains(id)) continue;
      final stamp = json['updatedAt'] as String?;
      if (local.containsKey(id)) {
        final mine = local[id];
        if (stamp == null || (mine != null && stamp.compareTo(mine) <= 0)) {
          continue;
        }
      }
      final tx = model.Transaction(
        id: id,
        amountCents: (json['amountCents'] as num).round(),
        category: json['category'] as String,
        description: json['description'] as String,
        date: DateTime.parse(json['date'] as String),
        type: model.TransactionType.values.byName(json['type'] as String),
        notes: json['notes'] as String? ?? '',
        tags: model.Transaction.tagsFromJson(json['tags']),
        isDeleted: json['isDeleted'] as bool? ?? false,
        accountId: json['accountId'] as String? ?? 'default',
        transferAccountId: json['transferAccountId'] as String?,
        isReconciled: json['isReconciled'] as bool? ?? false,
        refundOf: json['refundOf'] as String?,
      );
      txRows.add({...await _toRow(tx, userId: userId), 'updated_at': stamp});
    }

    List<Map<String, dynamic>> incoming(String key) => [
          for (final raw in data[key] as List? ?? const [])
            Map<String, dynamic>.from(raw as Map),
        ];
    Future<Map<String, Object?>> stampsOf(String table) async => {
          for (final row in await db.query(table,
              columns: ['id', 'updated_at'],
              where: 'userId = ?',
              whereArgs: [userId]))
            row['id'] as String: row['updated_at'],
        };

    final budgetRows = <Map<String, Object?>>[];
    final localBudgets = await stampsOf('budgets');
    for (final json in incoming('budgets')) {
      final id = json['id'] as String;
      if (localBudgets.containsKey(id) &&
          !_incomingWins(json['updatedAt'], localBudgets[id])) {
        continue;
      }
      budgetRows.add({
        ...await _budgetToRow(
            BudgetEntry(
              id: id,
              category: json['category'] as String?,
              amountCents: (json['amountCents'] as num).round(),
              isDeleted: json['isDeleted'] as bool? ?? false,
              carryOverEnabled: json['carryOver'] as bool? ?? false,
            ),
            userId: userId),
        'updated_at': json['updatedAt'] as String,
      });
    }

    final goalRows = <Map<String, Object?>>[];
    final localGoals = await stampsOf('goals');
    for (final json in incoming('goals')) {
      final id = json['id'] as String;
      if (localGoals.containsKey(id) &&
          !_incomingWins(json['updatedAt'], localGoals[id])) {
        continue;
      }
      goalRows.add(await _goalToRow(
          GoalEntry(
            id: id,
            name: json['name'] as String,
            targetCents: (json['targetCents'] as num).round(),
            savedCents: (json['savedCents'] as num).round(),
            category: json['category'] as String? ?? 'other',
            targetDate: json['targetDate'] as String?,
            recurringAmountCents: (json['recurringAmountCents'] as num?)?.round(),
            recurringStartDate: json['recurringStartDate'] as String?,
            milestones: json['milestones'] as String? ?? '[25,50,75,100]',
            createdAt: json['createdAt'] as String? ?? '',
            updatedAt: json['updatedAt'] as String? ?? '',
            isDeleted: json['isDeleted'] as bool? ?? false,
          ),
          userId: userId));
    }

    // Deux appareils peuvent avoir créé chacun le plafond d'une même catégorie
    // et période, avec deux identifiants : ils comptent pour un seul.
    final localPeriods = <String, ({String id, Object? stamp})>{};
    for (final row in await db
        .query('period_budgets', where: 'userId = ?', whereArgs: [userId])) {
      final category = await CryptoService.decrypt(row['category'] as String);
      localPeriods['${row['period']}|$category'] =
          (id: row['id'] as String, stamp: row['updated_at']);
    }
    final periodRows = <Map<String, Object?>>[];
    final replacedPeriodIds = <String>[];
    for (final json in incoming('periodBudgets')) {
      final period = BudgetPeriod.values.byName(json['period'] as String);
      final category = json['category'] as String;
      final mine = localPeriods['${period.name}|$category'];
      if (mine != null) {
        if (!_incomingWins(json['updatedAt'], mine.stamp)) continue;
        replacedPeriodIds.add(mine.id);
      }
      periodRows.add({
        'id': json['id'] as String,
        'category': await CryptoService.encrypt(category),
        'period': period.name,
        'amount_cents':
            await CryptoService.encrypt('${(json['amountCents'] as num).round()}'),
        'is_deleted': json['isDeleted'] == true ? 1 : 0,
        'updated_at': json['updatedAt'] as String?,
        'userId': userId,
      });
    }

    // Chaque appareil crée ses catégories de base avec ses propres
    // identifiants : une catégorie de même nom est la même catégorie.
    final localCategories =
        await getCategories(includeDeleted: true, userId: userId);
    final categoryById = {for (final c in localCategories) c.id: c};
    final categoryByName = <String, Category>{};
    for (final c in localCategories) {
      final key = c.name.trim().toLowerCase();
      if (!categoryByName.containsKey(key) || !c.isDeleted) {
        categoryByName[key] = c;
      }
    }
    final incomingCategories = [
      for (final json in incoming('categories')) Category.fromJson(json),
    ];
    // Une fois deux catégories reconnues comme la même, la correspondance est
    // gardée : un renommage ne crée pas de doublon.
    final prefs = await _syncPrefs();
    final aliasKey = 'kalix_category_alias_$userId';
    final alias = <String, String>{
      for (final line in prefs?.getStringList(aliasKey) ?? const <String>[])
        line.split('\n').first: line.split('\n').last,
    };
    final localIdOf = <String, String>{
      for (final c in incomingCategories)
        c.id: (categoryById[c.id] ??
                    categoryById[alias[c.id]] ??
                    categoryByName[c.name.trim().toLowerCase()])
                ?.id ??
            c.id,
    };
    localIdOf.forEach((remote, local) {
      if (remote != local) alias[remote] = local;
    });
    await prefs?.setStringList(
        aliasKey, [for (final e in alias.entries) '${e.key}\n${e.value}']);
    bool pristine(Category c) => c.updatedAt.isAtSameMomentAs(c.createdAt);
    final categoryRows = <Map<String, Object?>>[];
    for (final c in incomingCategories) {
      final mine = categoryById[localIdOf[c.id]];
      if (mine != null) {
        if (pristine(c)) continue;
        if (!pristine(mine) && !c.updatedAt.isAfter(mine.updatedAt)) continue;
      }
      categoryRows.add({
        ...await _categoryToRow(c, userId: userId),
        'id': localIdOf[c.id],
        'parent_id': c.parentId == null ? null : (localIdOf[c.parentId] ?? c.parentId),
      });
    }

    final recurringRows = <Map<String, Object?>>[];
    final localRecurring = {
      for (final r
          in await getRecurringTransactions(includeDeleted: true, userId: userId))
        r.id: r.updatedAt,
    };
    for (final json in incoming('recurring')) {
      final rule = RecurringTransaction.fromJson(json);
      final mine = localRecurring[rule.id];
      if (mine != null && !rule.updatedAt.isAfter(mine)) continue;
      recurringRows.add(await _recurringToRow(rule, userId: userId));
    }

    await _rememberPurged(newlyPurged, userId);
    for (final id in newlyPurged) {
      await db.delete('transactions', where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
    }
    await db.transaction((txn) async {
      for (final (table, rows) in [
        ('categories', categoryRows),
        ('recurring_transactions', recurringRows),
      ]) {
        for (final row in rows) {
          final owner = await txn.query(table,
              columns: ['userId'], where: 'id = ?', whereArgs: [row['id']], limit: 1);
          if (owner.isNotEmpty && owner.first['userId'] != userId) continue;
          await txn.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
      for (final id in replacedPeriodIds) {
        await txn.delete('period_budgets',
            where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
      }
      for (final row in periodRows) {
        final owner = await txn.query('period_budgets',
            columns: ['userId'], where: 'id = ?', whereArgs: [row['id']], limit: 1);
        if (owner.isNotEmpty && owner.first['userId'] != userId) continue;
        await txn.insert('period_budgets', row,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      // Clé primaire (id, userId) : ces lignes ne touchent que ce profil.
      for (final row in budgetRows) {
        await txn.insert('budgets', row,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in goalRows) {
        await txn.insert('goals', row,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in accountRows) {
        final owner = await txn.query('accounts',
            columns: ['userId'], where: 'id = ?', whereArgs: [row['id']], limit: 1);
        if (owner.isNotEmpty && owner.first['userId'] != userId) continue;
        await txn.insert('accounts', row,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
      for (final row in txRows) {
        // Un identifiant déjà utilisé par un autre profil n'est jamais écrasé.
        final owner = await txn.query('transactions',
            columns: ['userId'], where: 'id = ?', whereArgs: [row['id']], limit: 1);
        if (owner.isNotEmpty && owner.first['userId'] != userId) continue;
        await txn.insert('transactions', row,
            conflictAlgorithm: ConflictAlgorithm.replace);
      }
    });
    return accountRows.length +
        txRows.length +
        budgetRows.length +
        goalRows.length +
        periodRows.length +
        categoryRows.length +
        recurringRows.length;
  }

  /// v22 — plafonds de dépenses à la semaine ou à l'année.
  Future<void> _migrateToV22(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS period_budgets (
        id TEXT PRIMARY KEY,
        category TEXT NOT NULL,
        period TEXT NOT NULL,
        amount_cents TEXT NOT NULL,
        userId TEXT NOT NULL DEFAULT 'primary'
      )
    ''');
  }

  Future<List<PeriodBudget>> getPeriodBudgets({String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('period_budgets',
        where: 'userId = ? AND is_deleted = 0',
        whereArgs: [userId],
        orderBy: 'rowid ASC');
    return [
      for (final row in rows)
        PeriodBudget(
          id: row['id'] as String,
          category: await CryptoService.decrypt(row['category'] as String),
          period: BudgetPeriod.values.byName(row['period'] as String),
          amountCents:
              int.parse(await CryptoService.decrypt(row['amount_cents'] as String)),
        ),
    ];
  }

  /// Un seul plafond par catégorie et par période : le précédent est remplacé.
  Future<void> setPeriodBudget(String category, BudgetPeriod period, int amountCents,
      {String userId = 'primary'}) async {
    final existing = (await getPeriodBudgets(userId: userId))
        .where((b) => b.category == category && b.period == period)
        .firstOrNull;
    final db = await database;
    await db.insert(
      'period_budgets',
      {
        'id': existing?.id ?? 'pb_${DateTime.now().microsecondsSinceEpoch}',
        'category': await CryptoService.encrypt(category),
        'period': period.name,
        'amount_cents': await CryptoService.encrypt('$amountCents'),
        'is_deleted': 0,
        'updated_at': _nowStamp(),
        'userId': userId,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deletePeriodBudget(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('period_budgets', {'is_deleted': 1, 'updated_at': _nowStamp()},
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  /// v21 — lien d'un remboursement vers la dépense remboursée.
  Future<void> _migrateToV21(Database db) async {
    await _addColumnIfMissing(
        db, 'transactions', 'ALTER TABLE transactions ADD COLUMN refund_of TEXT');
  }

  /// v20 — échéance et taux d'un compte à terme, chiffrés.
  Future<void> _migrateToV20(Database db) async {
    await _addColumnIfMissing(
        db, 'accounts', 'ALTER TABLE accounts ADD COLUMN term_details TEXT');
  }

  /// v19 — sous-catégories (KALIX-F07751–07800).
  Future<void> _migrateToV19(Database db) async {
    await _createCategoriesSchema(db);
    await _addColumnIfMissing(
        db, 'categories', 'ALTER TABLE categories ADD COLUMN parent_id TEXT');
  }

  /// v18 — étiquettes libres de transaction, en plus de la catégorie
  /// (KALIX-F06401–06450). Colonne chiffrée comme les autres champs texte ;
  /// vide par défaut pour une transaction déjà existante.
  Future<void> _migrateToV18(Database db) async {
    await _addColumnIfMissing(
        db, 'transactions', "ALTER TABLE transactions ADD COLUMN tags TEXT NOT NULL DEFAULT ''");
  }

  /// v16 — règles de catégorisation apprises localement à partir des
  /// corrections manuelles de l'utilisateur (KALIX-F06801–06850). Aucune
  /// donnée n'est envoyée à distance : l'apprentissage reste local.
  Future<void> _createCategoryRulesSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS category_rules (
        id TEXT PRIMARY KEY,
        keywords TEXT NOT NULL,
        category TEXT NOT NULL,
        priority INTEGER NOT NULL DEFAULT 100,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL
      )
    ''');
  }

  // v14 — module bancaire local.

  ///
  /// Tables :
  /// - `bank_institutions` : référentiel des établissements (données publiques) ;
  /// - `bank_cards` : cartes rattachées aux comptes (titulaire et derniers
  ///   chiffres chiffrés au repos, jamais le numéro complet) ;
  /// - `bank_transactions` : opérations de relevé, distinctes des transactions
  ///   budgétaires TENΛ tant qu'elles ne sont pas promues par rapprochement ;
  /// - `bank_imports` : historique des imports avec identifiants des lignes
  ///   créées, pour permettre l'annulation ;
  /// - `bank_connections` : fiches déclaratives de connecteurs. Aucun jeton,
  ///   code secret ou identifiant de banque en ligne n'est stocké.
  Future<void> _createBankSchemas(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_institutions (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        country_code TEXT NOT NULL DEFAULT 'FR',
        bic TEXT,
        provider_id TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_cards (
        id TEXT PRIMARY KEY,
        institution_id TEXT,
        account_id TEXT,
        holder_name TEXT,
        last4 TEXT,
        card_type TEXT NOT NULL DEFAULT 'other',
        expiry_month INTEGER,
        expiry_year INTEGER,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_transactions (
        id TEXT PRIMARY KEY,
        account_id TEXT NOT NULL DEFAULT 'default',
        institution_id TEXT,
        transaction_date TEXT,
        booking_date TEXT,
        amount_cents TEXT,
        currency TEXT NOT NULL DEFAULT 'EUR',
        label TEXT,
        original_label TEXT,
        category TEXT,
        type TEXT NOT NULL DEFAULT 'expense',
        status TEXT NOT NULL DEFAULT 'pending',
        source TEXT NOT NULL DEFAULT 'manual',
        notes TEXT,
        reference TEXT,
        linked_transaction_id TEXT,
        fingerprint TEXT,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_imports (
        id TEXT PRIMARY KEY,
        file_name TEXT NOT NULL,
        format TEXT NOT NULL,
        account_id TEXT NOT NULL DEFAULT 'default',
        institution_id TEXT,
        status TEXT NOT NULL DEFAULT 'previewed',
        total_rows INTEGER NOT NULL DEFAULT 0,
        ready_rows INTEGER NOT NULL DEFAULT 0,
        imported_rows INTEGER NOT NULL DEFAULT 0,
        duplicate_rows INTEGER NOT NULL DEFAULT 0,
        error_rows INTEGER NOT NULL DEFAULT 0,
        skipped_rows INTEGER NOT NULL DEFAULT 0,
        transaction_ids TEXT NOT NULL DEFAULT '[]',
        payload_sha256 TEXT,
        error_message TEXT,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        completed_at TEXT,
        undone_at TEXT
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bank_connections (
        id TEXT PRIMARY KEY,
        institution_id TEXT,
        provider_id TEXT,
        external_account_id TEXT,
        status TEXT NOT NULL DEFAULT 'disconnected',
        settings_json TEXT NOT NULL DEFAULT '{}',
        last_error TEXT,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        last_sync_at TEXT
      )
    ''');
  }

  /// Migration v14 : schéma bancaire + enrichissement des comptes.
  Future<void> _migrateToV14(Database db) async {
    await _createAccountsSchema(db);
    await _ensureDefaultAccount(db);
    await _createBankSchemas(db);
    // Ensure AI conversation tables exist (new in schema version 15).
    await _createAiConversationSchema(db);
    await _addColumnIfMissing(
        db, 'accounts', 'ALTER TABLE accounts ADD COLUMN institution_id TEXT');
    await _addColumnIfMissing(
        db, 'accounts', 'ALTER TABLE accounts ADD COLUMN iban TEXT');
    await _addColumnIfMissing(
        db, 'accounts', 'ALTER TABLE accounts ADD COLUMN account_number TEXT');
    await _addColumnIfMissing(db, 'accounts',
        'ALTER TABLE accounts ADD COLUMN provider_account_id TEXT');
    await _addColumnIfMissing(db, 'accounts',
        'ALTER TABLE accounts ADD COLUMN is_primary INTEGER NOT NULL DEFAULT 0');
  }

  /// v13 — catégories enrichies avec couleur, icône, règles de validation.
  ///
  /// Les champs sensibles (nom, règles) sont chiffrés. La couleur et l'icône
  /// restent en clair pour l'affichage performant dans les listes.
  Future<void> _createCategoriesSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS categories (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color TEXT NOT NULL DEFAULT '#757575',
        icon_code_point INTEGER NOT NULL DEFAULT 0xe3ae,
        icon_font_family TEXT,
        icon_font_package TEXT,
        validation_rules TEXT, -- JSON: {"minAmount": 0, "maxAmount": 1000000, "requiredNote": false, "allowedTypes": ["expense", "income"]}
        is_system INTEGER NOT NULL DEFAULT 0,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        parent_id TEXT
      )
    ''');
  }

  /// v13 — transactions récurrentes et échéances.
  ///
  /// Génère des opérations réelles à partir de règles de récurrence.
  /// Les montants sont en centimes entiers chiffrés.
  Future<void> _createRecurringTransactionsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS recurring_transactions (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        amount_cents TEXT NOT NULL,
        category TEXT NOT NULL,
        description TEXT,
        type TEXT NOT NULL, -- expense, income, transfer
        account_id TEXT NOT NULL DEFAULT 'default',
        transfer_account_id TEXT,
        frequency TEXT NOT NULL, -- daily, weekly, monthly, yearly
        day_of_month INTEGER, -- 1-28, ou 31 pour dernier jour
        day_of_week INTEGER, -- 1-7 (lundi=1) pour weekly
        start_date TEXT NOT NULL,
        end_date TEXT, -- null = illimité
        last_generated_date TEXT,
        next_generation_date TEXT NOT NULL,
        is_active INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
  }

  Future<void> _migrateToV12(Database db) async {
    await _createAccountsSchema(db);
    await _addColumnIfMissing(
        db, 'transactions', 'ALTER TABLE transactions ADD COLUMN account_id TEXT NOT NULL DEFAULT "default"');
    await _addColumnIfMissing(
        db, 'transactions', 'ALTER TABLE transactions ADD COLUMN transfer_account_id TEXT');
    await _addColumnIfMissing(
        db, 'transactions', 'ALTER TABLE transactions ADD COLUMN is_reconciled INTEGER NOT NULL DEFAULT 0');
    await _ensureDefaultAccount(db);
  }

  /// Crée le compte principal implicite utilisé par les transactions
  /// historiques (avant l'arrivée des comptes explicites).
  Future<void> _ensureDefaultAccount(Database db) async {
    final existing = await db.query(
      'accounts',
      columns: ['id'],
      where: 'id = ? AND userId = ?',
      whereArgs: ['default', 'primary'],
      limit: 1,
    );
    if (existing.isNotEmpty) return;
    final now = DateTime.now().toUtc().toIso8601String();
    await db.insert('accounts', {
      'id': 'default',
      'name': await CryptoService.encrypt('Compte principal'),
      'type': 'checking',
      'currency': 'EUR',
      'initial_balance_cents': await CryptoService.encrypt('0'),
      'notes': null,
      'is_archived': 0,
      'userId': 'primary',
      'created_at': now,
      'updated_at': now,
    }, conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// v13 — migration catégories (depuis SharedPreferences) + transactions récurrentes.
  Future<void> _migrateToV13(Database db) async {
    await _createCategoriesSchema(db);
    await _createRecurringTransactionsSchema(db);

    // Migration des catégories depuis SharedPreferences vers SQLite.
    // On lit les catégories par défaut et celles ajoutées par l'utilisateur
    // pour les insérer dans la nouvelle table.
    await _migrateCategoriesFromPrefs(db);
  }

  /// Migre les catégories stockées dans SharedPreferences vers la table SQLite.
  Future<void> _migrateCategoriesFromPrefs(Database db) async {
    // Les catégories par défaut du système
    const defaultCategories = [
      {'id': 'cat_alimentation', 'name': 'Alimentation', 'color': '#FF6B6B', 'icon': 0xe3ae, 'system': 1},
      {'id': 'cat_transport', 'name': 'Transport', 'color': '#4ECDC4', 'icon': 0xe530, 'system': 1},
      {'id': 'cat_logement', 'name': 'Logement', 'color': '#45B7D1', 'icon': 0xe88d, 'system': 1},
      {'id': 'cat_loisirs', 'name': 'Loisirs', 'color': '#FFA07A', 'icon': 0xe346, 'system': 1},
      {'id': 'cat_shopping', 'name': 'Shopping', 'color': '#98D8C8', 'icon': 0xe876, 'system': 1},
      {'id': 'cat_abonnements', 'name': 'Abonnements', 'color': '#F7DC6F', 'icon': 0xe192, 'system': 1},
      {'id': 'cat_sante', 'name': 'Santé', 'color': '#BB8FCE', 'icon': 0xeaa0, 'system': 1},
      {'id': 'cat_education', 'name': 'Éducation', 'color': '#85C1E9', 'icon': 0xe80c, 'system': 1},
      {'id': 'cat_cadeaux', 'name': 'Cadeaux', 'color': '#F8B500', 'icon': 0xe8cc, 'system': 1},
      {'id': 'cat_voyages', 'name': 'Voyages', 'color': '#82E0AA', 'icon': 0xe53d, 'system': 1},
      {'id': 'cat_salaire', 'name': 'Salaire', 'color': '#58D68D', 'icon': 0xe253, 'system': 1},
      {'id': 'cat_autres', 'name': 'Autres', 'color': '#757575', 'icon': 0xe3ae, 'system': 1},
    ];

    final now = DateTime.now().toUtc().toIso8601String();
    for (final cat in defaultCategories) {
      await db.insert('categories', {
        'id': cat['id'],
        'name': await CryptoService.encrypt(cat['name'] as String),
        'color': cat['color'],
        'icon_code_point': cat['icon'],
        'icon_font_family': 'MaterialIcons',
        'icon_font_package': null,
        'validation_rules': null,
        'is_system': cat['system'],
        'is_deleted': 0,
        'userId': 'primary',
        'created_at': now,
        'updated_at': now,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);
    }
  }

  Future<void> _createUserProfileSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS user_profile (
        id TEXT PRIMARY KEY,
        payload TEXT NOT NULL,
        userId TEXT NOT NULL DEFAULT 'primary'
      )
    ''');
  }

  Future<void> _createBudgetsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS budgets (
        id TEXT NOT NULL,
        category TEXT,
        amount_cents TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL,
        userId TEXT NOT NULL DEFAULT 'primary',
        carry_over INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY (id, userId)
      )
    ''');
  }

  Future<void> _createDocumentsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS documents (
        id TEXT PRIMARY KEY,
        transaction_id TEXT NOT NULL,
        file_name TEXT NOT NULL,
        relative_path TEXT NOT NULL,
        mime_type TEXT NOT NULL,
        size_bytes INTEGER NOT NULL DEFAULT 0,
        sha256 TEXT,
        note TEXT,
        category TEXT,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0
      )
    ''');
  }

  /// v11 — patrimoine déclaratif (comptes, actifs, passifs).
  ///
  /// Les libellés, établissements et notes sont chiffrés au repos. Les montants
  /// sont des centimes entiers. Aucune connexion bancaire n'est impliquée :
  /// ces entrées sont saisies manuellement par la personne.
  Future<void> _createFinanceEntriesSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS finance_entries (
        id TEXT PRIMARY KEY,
        kind TEXT NOT NULL,
        subtype TEXT NOT NULL,
        name TEXT NOT NULL,
        institution TEXT,
        currency TEXT NOT NULL DEFAULT 'EUR',
        amount_cents TEXT NOT NULL,
        initial_amount_cents TEXT,
        notes TEXT,
        archived INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        loan_terms TEXT,
        repayments TEXT
      )
    ''');
    await _createHistorySchema(db);
  }

  Future<void> _createHistorySchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS transaction_history (
        seq INTEGER PRIMARY KEY AUTOINCREMENT,
        transaction_id TEXT NOT NULL,
        userId TEXT NOT NULL DEFAULT 'primary',
        changed_at TEXT NOT NULL,
        changes TEXT NOT NULL
      )
    ''');
  }

  /// v26 — remboursements des dettes et créances, historique des opérations.
  Future<void> _migrateToV26(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(finance_entries)');
    if (!columns.any((c) => c['name'] == 'repayments')) {
      await db.execute('ALTER TABLE finance_entries ADD COLUMN repayments TEXT');
    }
    await _createHistorySchema(db);
  }

  /// v25 — paramètres de prêt (chiffrés) sur les entrées de patrimoine.
  Future<void> _migrateToV25(Database db) async {
    final columns = await db.rawQuery('PRAGMA table_info(finance_entries)');
    if (columns.isEmpty) return _createFinanceEntriesSchema(db);
    if (columns.any((c) => c['name'] == 'loan_terms')) return;
    await db.execute('ALTER TABLE finance_entries ADD COLUMN loan_terms TEXT');
  }

  Future<void> _createGoalsSchema(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS goals (
        id TEXT NOT NULL,
        name TEXT NOT NULL,
        target_cents TEXT NOT NULL,
        saved_cents TEXT NOT NULL,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        userId TEXT NOT NULL DEFAULT 'primary',
        category TEXT NOT NULL DEFAULT 'other',
        target_date TEXT,
        recurring_amount_cents TEXT,
        recurring_start_date TEXT,
        milestones TEXT NOT NULL DEFAULT '[25,50,75,100]',
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        PRIMARY KEY (id, userId)
      )
    ''');
  }

  Future<void> _migrateToV2(Database db) async {
    if (!await _columnExists(db, 'transactions', 'notes')) {
      await db.execute("ALTER TABLE transactions ADD COLUMN notes TEXT NOT NULL DEFAULT ''");
    }
    if (!await _columnExists(db, 'transactions', 'is_deleted')) {
      await db.execute('ALTER TABLE transactions ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0');
    }
  }

  Future<void> _migrateToV3(Database db) async {
    if (await _columnExists(db, 'transactions', 'userId')) {
      await db.execute('ALTER TABLE transactions DROP COLUMN userId');
    }
    final rows = await db.query('transactions');
    for (final row in rows) {
      final amountRaw = '${row['amount']}';
      if (amountRaw.startsWith('tena1:')) continue;
      final updated = <String, Object?>{
        'amount': await CryptoService.encryptNumber(double.tryParse(amountRaw) ?? 0),
        'category': await CryptoService.encrypt('${row['category']}'),
        'description': await CryptoService.encrypt('${row['description']}'),
        'date': await CryptoService.encrypt('${row['date']}'),
        'type': await CryptoService.encrypt('${row['type']}'),
        'notes': await CryptoService.encrypt('${row['notes'] ?? ''}'),
      };
      await db.update('transactions', updated, where: 'id = ?', whereArgs: [row['id']]);
    }
  }

  Future<void> _createIndexes(Database db) async {
    Future<bool> hasTable(String name) async {
      final r = await db.rawQuery("SELECT name FROM sqlite_master WHERE type='table' AND name=?", [name]);
      return r.isNotEmpty;
    }
    if (await hasTable('transactions')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_transactions_date ON transactions(date)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_transactions_deleted ON transactions(is_deleted)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_transactions_user ON transactions(userId)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_transactions_account ON transactions(account_id)');
    }
    if (await hasTable('accounts')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_accounts_user ON accounts(userId)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_accounts_archived ON accounts(is_archived)');
    }
    if (await hasTable('budgets')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_budgets_deleted ON budgets(is_deleted)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_budgets_user ON budgets(userId)');
    }
    if (await hasTable('goals')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_goals_deleted ON goals(is_deleted)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_goals_user ON goals(userId)');
    }
    if (await hasTable('documents')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_documents_tx ON documents(transaction_id)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_documents_user ON documents(userId)');
    }
if (await hasTable('finance_entries')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_finance_entries_user ON finance_entries(userId)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_finance_entries_kind ON finance_entries(kind)');
    }
    if (await hasTable('categories')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_categories_user ON categories(userId)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_categories_deleted ON categories(is_deleted)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_categories_system ON categories(is_system)');
    }
    if (await hasTable('recurring_transactions')) {
      await db.execute('CREATE INDEX IF NOT EXISTS idx_recurring_user ON recurring_transactions(userId)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_recurring_active ON recurring_transactions(is_active, is_deleted)');
      await db.execute('CREATE INDEX IF NOT EXISTS idx_recurring_next_gen ON recurring_transactions(next_generation_date)');
    }
  }

  Future<Map<String, Object?>> _toRow(model.Transaction transaction, {String userId = 'primary'}) async {
    return {
      'id': transaction.id,
      // `amount_cents` est la référence canonique (entier chiffré).
      'amount_cents': await CryptoService.encrypt(transaction.amountCents.toString()),
      // `amount` est conservé en euros pour la compatibilité des versions
      // antérieures et des sauvegardes anciennes. Il n'est jamais relu en
      // priorité par cette version.
      'amount': await CryptoService.encryptNumber(transaction.amount),
      'category': await CryptoService.encrypt(transaction.category),
      'description': await CryptoService.encrypt(transaction.description),
      'date': await CryptoService.encrypt(transaction.date.toIso8601String()),
      'type': await CryptoService.encrypt(transaction.type.name),
      'notes': await CryptoService.encrypt(transaction.notes),
      'tags': transaction.tags.isEmpty
          ? ''
          : await CryptoService.encrypt(jsonEncode(transaction.tags)),
      'is_deleted': transaction.isDeleted ? 1 : 0,
      'userId': userId,
      'account_id': transaction.accountId,
      'transfer_account_id': transaction.transferAccountId,
      'is_reconciled': transaction.isReconciled ? 1 : 0,
      'refund_of': transaction.refundOf,
      'updated_at': _nowStamp(),
    };
  }

  Future<int> _amountCentsFromRow(Map<String, Object?> row) async {
    final centsRaw = '${row['amount_cents'] ?? ''}';
    int amountCents;
    if (centsRaw.isNotEmpty && centsRaw != 'null') {
      try {
        // Valeur chiffrée contenant un entier.
        final clear = await CryptoService.decrypt(centsRaw);
        amountCents = int.parse(clear);
      } on CryptoException {
        amountCents = int.tryParse(centsRaw) ??
            await _legacyAmountToCents(row['amount']);
      } catch (_) {
        amountCents = int.tryParse(centsRaw) ??
            await _legacyAmountToCents(row['amount']);
      }
    } else {
      amountCents = await _legacyAmountToCents(row['amount']);
    }
    return amountCents;
  }

  Future<model.Transaction> _toTransaction(Map<String, Object?> row) async {
    final amountCents = await _amountCentsFromRow(row);
    Future<String> dec(Object? v) async {
      final s = (v ?? '').toString();
      try { return await CryptoService.decrypt(s); } catch (_) { return s; }
    }
    return model.Transaction(
      id: row['id'] as String,
      amountCents: amountCents,
      category: await dec(row['category']),
      description: await dec(row['description']),
      notes: await dec(row['notes']),
      tags: model.Transaction.tagsFromJson(await dec(row['tags'])),
      date: DateTime.parse(await dec(row['date'])),
      type: model.TransactionType.values.byName(await dec(row['type'])),
      accountId: (row['account_id'] as String?)?.isNotEmpty == true
          ? row['account_id'] as String
          : 'default',
      transferAccountId: (row['transfer_account_id'] as String?)?.isNotEmpty == true
          ? row['transfer_account_id'] as String
          : null,
      isReconciled: ((row['is_reconciled'] as int?) ?? 0) == 1,
      isDeleted: ((row['is_deleted'] as int?) ?? 0) == 1,
      refundOf: row['refund_of'] as String?,
    );
  }

  /// Efface toutes les lignes d'un profil, dans chaque table qui a un
  /// `userId`. Les conversations IA n'en ont pas : elles sont communes à
  /// l'appareil et ne sont donc pas touchées.
  Future<void> purgeUserData(String userId) async {
    final prefs = await _syncPrefs();
    await prefs?.remove(_purgedKey(userId));
    await prefs?.remove('kalix_category_alias_$userId');
    final db = await database;
    await db.transaction((txn) async {
      final tables = await txn.rawQuery(
          "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%'");
      for (final row in tables) {
        final table = row['name'] as String;
        final columns = await txn.rawQuery('PRAGMA table_info("$table")');
        if (columns.any((c) => c['name'] == 'userId')) {
          await txn.delete(table, where: 'userId = ?', whereArgs: [userId]);
        }
      }
    });
  }

  Future<void> saveUserProfilePayload(String jsonPayload, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('user_profile', {
      'id': userId,
      'payload': await CryptoService.encrypt(jsonPayload),
      'userId': userId,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<String?> getUserProfilePayload({String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('user_profile', where: 'id = ? AND userId = ?', whereArgs: [userId, userId], limit: 1);
    if (rows.isEmpty) {
      final legacy = await db.query('user_profile', where: 'id = ?', whereArgs: [userId], limit: 1);
      if (legacy.isEmpty) return null;
      return CryptoService.decrypt(legacy.single['payload'] as String);
    }
    return CryptoService.decrypt(rows.single['payload'] as String);
  }

  Future<void> insertTransaction(model.Transaction transaction, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('transactions', await _toRow(transaction, userId: userId), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  /// Retourne true si une ligne du [userId] a été mise à jour.
  Future<bool> updateTransaction(model.Transaction transaction, {String userId = 'primary'}) async {
    final db = await database;
    await _recordChanges(transaction, userId: userId);
    final n = await db.update('transactions', await _toRow(transaction, userId: userId),
        where: 'id = ? AND userId = ?', whereArgs: [transaction.id, userId]);
    return n > 0;
  }

  /// Note ce qui change avant d'écraser la ligne (avant / après, chiffré).
  Future<void> _recordChanges(model.Transaction after,
      {required String userId}) async {
    final db = await database;
    final rows = await db.query('transactions',
        where: 'id = ? AND userId = ?', whereArgs: [after.id, userId]);
    if (rows.isEmpty) return;
    final before = await _toTransaction(rows.single);
    String day(DateTime d) => DateText.day(d);
    String money(int c) => Money.fromCents(c).format(group: true);
    final changes = <String>[
      if (before.amountCents != after.amountCents)
        'Montant : ${money(before.amountCents)} → ${money(after.amountCents)}',
      if (before.category != after.category)
        'Catégorie : ${before.category} → ${after.category}',
      if (before.description != after.description)
        'Libellé : ${before.description} → ${after.description}',
      if (day(before.date) != day(after.date))
        'Date : ${day(before.date)} → ${day(after.date)}',
      if (before.accountId != after.accountId) 'Compte modifié',
    ];
    if (changes.isEmpty) return;
    await db.insert('transaction_history', {
      'transaction_id': after.id,
      'userId': userId,
      'changed_at': _nowStamp(),
      'changes': await CryptoService.encrypt(changes.join('\n')),
    });
  }

  /// Le nom d'une catégorie est recopié dans les opérations, budgets,
  /// plafonds, récurrences et règles : un renommage les suit tous.
  Future<void> renameCategoryEverywhere(String from, String to,
      {String userId = 'primary'}) async {
    if (from == to || to.trim().isEmpty) return;
    for (final t
        in await getTransactions(includeDeleted: true, userId: userId)) {
      if (t.category == from) {
        await updateTransaction(t.copyWith(category: to), userId: userId);
      }
    }
    final budget = await getCategoryBudget(from, userId: userId);
    if (budget > 0) {
      // Fusion : le plafond déjà fixé sur la catégorie d'arrivée est gardé.
      if (await getCategoryBudget(to, userId: userId) <= 0) {
        final carry =
            await getCategoryBudgetCarryOverEnabled(from, userId: userId);
        await setCategoryBudget(to, budget, userId: userId);
        await setCategoryBudgetCarryOver(to, carry, userId: userId);
      }
      await deleteCategoryBudget(from, userId: userId);
    }
    final periods = await getPeriodBudgets(userId: userId);
    for (final b in periods) {
      final scope = b.category.split('|');
      if (scope.last != from) continue;
      scope[scope.length - 1] = to;
      final target = scope.join('|');
      if (!periods.any((o) => o.category == target && o.period == b.period)) {
        await setPeriodBudget(target, b.period, b.amountCents, userId: userId);
      }
      await deletePeriodBudget(b.id, userId: userId);
    }
    for (final r
        in await getRecurringTransactions(includeDeleted: true, userId: userId)) {
      if (r.category == from) {
        await updateRecurringTransaction(
            r.copyWith(category: to, updatedAt: DateTime.now()),
            userId: userId);
      }
    }
    for (final rule in await getCategoryRules(userId: userId)) {
      if (rule.category != from) continue;
      await deleteCategoryRuleByContent(rule.keywords, from, userId: userId);
      await insertCategoryRule(
          TransactionRule(
              keywords: rule.keywords,
              category: to,
              priority: rule.priority,
              userDefined: true),
          userId: userId);
    }
  }

  /// Note un changement de catégorie (création, renommage, suppression).
  Future<void> logCategoryChange(String text,
      {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('transaction_history', {
      'transaction_id': '@categories',
      'userId': userId,
      'changed_at': _nowStamp(),
      'changes': await CryptoService.encrypt(text),
    });
  }

  /// Modifications d'une opération, la plus récente d'abord.
  Future<List<({DateTime at, String changes})>> getTransactionHistory(String id,
      {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('transaction_history',
        where: 'transaction_id = ? AND userId = ?',
        whereArgs: [id, userId],
        orderBy: 'seq DESC');
    return [
      for (final r in rows)
        (
          at: DateTime.tryParse('${r['changed_at']}') ?? DateTime.now(),
          changes: await CryptoService.decrypt('${r['changes']}'),
        ),
    ];
  }

  Future<void> deleteTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('transactions', {'is_deleted': 1, 'updated_at': _nowStamp()}, where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<void> restoreTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('transactions', {'is_deleted': 0, 'updated_at': _nowStamp()}, where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  static String _purgedKey(String userId) => 'kalix_purged_tx_$userId';

  /// Null hors de l'application (tests de base sans préférences) : la base
  /// reste utilisable, seule la mémoire de synchronisation manque.
  static Future<SharedPreferences?> _syncPrefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }

  Future<Set<String>> _purgedIds(String userId) async =>
      (await _syncPrefs())?.getStringList(_purgedKey(userId))?.toSet() ?? {};

  Future<void> _rememberPurged(Set<String> ids, String userId) async {
    if (ids.isEmpty) return;
    await (await _syncPrefs())?.setStringList(
        _purgedKey(userId), {...await _purgedIds(userId), ...ids}.toList());
  }

  Future<void> purgeTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.delete('transactions', where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
    await db.delete('transaction_history',
        where: 'transaction_id = ? AND userId = ?', whereArgs: [id, userId]);
    await _rememberPurged({id}, userId);
  }

  Future<List<model.Transaction>> getTransactions({
    bool includeDeleted = false,
    String userId = 'primary',
    String? accountId,
  }) async {
    final db = await database;
    final where = StringBuffer(includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0');
    final args = <Object?>[userId];
    if (accountId != null && accountId.isNotEmpty) {
      where.write(' AND (account_id = ? OR transfer_account_id = ?)');
      args.addAll([accountId, accountId]);
    }
    final rows = await db.query('transactions', where: where.toString(), whereArgs: args);
    final txs = rows.length >= parallelDecodeThreshold && !kIsWeb
        ? await _decodeInParallel(rows)
        : [for (final row in rows) await _toTransaction(row)];
    txs.sort((a, b) => b.date.compareTo(a.date));
    return txs;
  }

  /// En dessous de ce nombre de lignes, démarrer des isolates coûte plus que
  /// le déchiffrement lui-même.
  @visibleForTesting
  static int parallelDecodeThreshold = 2000;

  Future<List<model.Transaction>> _decodeInParallel(
      List<Map<String, Object?>> rows) async {
    final key = await CryptoService.keyForWorker();
    const workers = 4;
    final size = (rows.length / workers).ceil();
    final chunks = await Future.wait([
      for (var start = 0; start < rows.length; start += size)
        compute(_decodeTransactionChunk, (
          key,
          [
            for (final row in rows.skip(start).take(size))
              Map<String, Object?>.of(row),
          ],
        )),
    ]);
    return [for (final chunk in chunks) ...chunk];
  }

  static Future<List<model.Transaction>> _decodeTransactionChunk(
      (String, List<Map<String, Object?>>) input) async {
    final (key, rows) = input;
    CryptoService.useWorkerKey(key);
    return [for (final row in rows) await instance._toTransaction(row)];
  }

  // ── Comptes financiers (v12) ─────────────────────────────────────────────
  Future<Map<String, Object?>> _accountToRow(Account account, {String userId = 'primary'}) async {
    return {
      'id': account.id,
      'name': await CryptoService.encrypt(account.name),
      'type': account.type.name,
      'currency': account.currency,
      'initial_balance_cents': await CryptoService.encrypt(account.initialBalanceCents.toString()),
      'institution_id': account.institutionId,
      'iban': account.iban.isEmpty ? null : await CryptoService.encrypt(account.iban),
      'account_number': account.accountNumber.isEmpty
          ? null
          : await CryptoService.encrypt(account.accountNumber),
      'provider_account_id': account.providerAccountId,
      'is_primary': account.isPrimary ? 1 : 0,
      'notes': await CryptoService.encrypt(account.notes),
      'is_archived': account.isArchived ? 1 : 0,
      'term_details': account.maturityDate == null &&
              account.interestRateBps == null &&
              account.coHolder.isEmpty &&
              account.overdraftCents == 0 &&
              !account.lockedUntilMaturity &&
              account.adjustments.isEmpty &&
              account.parentId.isEmpty
          ? null
          : await CryptoService.encrypt(jsonEncode({
              'maturityDate': account.maturityDate?.toIso8601String(),
              'interestRateBps': account.interestRateBps,
              'coHolder': account.coHolder,
              'overdraftCents': account.overdraftCents,
              'lockedUntilMaturity': account.lockedUntilMaturity,
              'adjustments': [for (final a in account.adjustments) a.toJson()],
              'parentId': account.parentId,
            })),
      'userId': userId,
      'created_at': account.createdAt.toUtc().toIso8601String(),
      'updated_at': account.updatedAt.toUtc().toIso8601String(),
    };
  }

  Future<Account> _accountFromRow(Map<String, Object?> row) async {
    Future<String> dec(Object? v, [String fallback = '']) async {
      final s = '${v ?? fallback}';
      if (s.isEmpty) return fallback;
      try {
        return await CryptoService.decrypt(s);
      } catch (_) {
        return s;
      }
    }

    final rawCents = '${row['initial_balance_cents'] ?? '0'}';
    int initialCents;
    try {
      initialCents = int.parse(await CryptoService.decrypt(rawCents));
    } catch (_) {
      initialCents = int.tryParse(rawCents) ?? await _legacyAmountToCents(rawCents);
    }

    Future<String?> decNullable(Object? v) async {
      final s = '${v ?? ''}';
      if (s.isEmpty) return null;
      try {
        return await CryptoService.decrypt(s);
      } catch (_) {
        return s;
      }
    }

    final created = DateTime.tryParse('${row['created_at'] ?? ''}') ?? DateTime.now();
    final account = Account(
      id: (row['id'] as String?) ?? '',
      name: await dec(row['name'], 'Compte'),
      type: AccountType.fromName(row['type'] as String?),
      currency: (row['currency'] as String?)?.isNotEmpty == true
          ? row['currency'] as String
          : 'EUR',
      initialBalanceCents: initialCents,
      institutionId: (row['institution_id'] as String?)?.isNotEmpty == true
          ? row['institution_id'] as String
          : null,
      iban: await decNullable(row['iban']) ?? '',
      accountNumber: await decNullable(row['account_number']) ?? '',
      providerAccountId: (row['provider_account_id'] as String?)?.isNotEmpty ==
              true
          ? row['provider_account_id'] as String
          : null,
      isPrimary: ((row['is_primary'] as int?) ?? 0) == 1,
      notes: await dec(row['notes']),
      isArchived: ((row['is_archived'] as int?) ?? 0) == 1,
      createdAt: created,
      updatedAt: DateTime.tryParse('${row['updated_at'] ?? ''}') ?? created,
    );
    final termRaw = await decNullable(row['term_details']);
    if (termRaw == null) return account;
    try {
      final term = jsonDecode(termRaw) as Map<String, dynamic>;
      return account
          .withTermDetails(
            DateTime.tryParse('${term['maturityDate'] ?? ''}'),
            (term['interestRateBps'] as num?)?.toInt(),
          )
          .copyWith(
            coHolder: '${term['coHolder'] ?? ''}',
            overdraftCents: (term['overdraftCents'] as num?)?.toInt() ?? 0,
            lockedUntilMaturity: term['lockedUntilMaturity'] == true,
            adjustments: BalanceAdjustment.listFrom(term['adjustments']),
            parentId: '${term['parentId'] ?? ''}',
          );
    } on FormatException {
      return account;
    }
  }

  Future<void> insertAccount(Account account, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('accounts', await _accountToRow(account, userId: userId),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updateAccount(Account account, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'accounts',
      await _accountToRow(account, userId: userId),
      where: 'id = ? AND userId = ?',
      whereArgs: [account.id, userId],
    );
    return count > 0;
  }

  /// Archive un compte : l'historique et les transactions sont conservés.
  Future<bool> archiveAccount(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'accounts',
      {'is_archived': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<bool> restoreAccount(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'accounts',
      {'is_archived': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<Account?> getAccount(String id, {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('accounts',
        where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) return null;
    return _accountFromRow(rows.first);
  }

  Future<List<Account>> getAccounts(
      {bool includeArchived = false, String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query(
      'accounts',
      where: includeArchived ? 'userId = ?' : 'userId = ? AND is_archived = 0',
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
    final out = <Account>[];
    for (final row in rows) {
      out.add(await _accountFromRow(row));
    }
    return out;
  }

  /// Calcule le solde de chaque compte à partir du solde initial et des
  /// mouvements réels. Les virements sont comptés en sortie sur le compte
  /// source et en entrée sur le compte destinataire.
  Future<List<AccountBalance>> getAccountBalances({
    bool includeArchived = false,
    String userId = 'primary',
  }) async {
    final accounts = await getAccounts(includeArchived: includeArchived, userId: userId);
    // Un solde n'a besoin que du montant, du type et des comptes : déchiffrer
    // aussi libellés, notes, dates et étiquettes rendait l'écran des comptes
    // inutilement lent sur une grosse base.
    final db = await database;
    final rows = await db.query(
      'transactions',
      columns: ['amount', 'amount_cents', 'type', 'account_id', 'transfer_account_id'],
      where: 'userId = ? AND is_deleted = 0',
      whereArgs: [userId],
    );
    final byId = {for (final a in accounts) a.id: a};

    final income = <String, int>{};
    final expense = <String, int>{};
    final transferIn = <String, int>{};
    final transferOut = <String, int>{};
    final counts = <String, int>{};

    for (final row in rows) {
      final amount = (await _amountCentsFromRow(row)).abs();
      final rawType = '${row['type'] ?? ''}';
      String typeName;
      try {
        typeName = await CryptoService.decrypt(rawType);
      } catch (_) {
        typeName = rawType;
      }
      final accountId = row['account_id'] as String?;
      final source =
          accountId != null && accountId.isNotEmpty ? accountId : 'default';
      final destination = row['transfer_account_id'] as String?;
      switch (model.TransactionType.values.byName(typeName)) {
        case model.TransactionType.income:
          if (byId.containsKey(source)) {
            income[source] = (income[source] ?? 0) + amount;
            counts[source] = (counts[source] ?? 0) + 1;
          }
          break;
        case model.TransactionType.expense:
          if (byId.containsKey(source)) {
            expense[source] = (expense[source] ?? 0) + amount;
            counts[source] = (counts[source] ?? 0) + 1;
          }
          break;
        case model.TransactionType.transfer:
          if (byId.containsKey(source)) {
            transferOut[source] = (transferOut[source] ?? 0) + amount;
            counts[source] = (counts[source] ?? 0) + 1;
          }
          if (destination != null && byId.containsKey(destination)) {
            transferIn[destination] = (transferIn[destination] ?? 0) + amount;
            counts[destination] = (counts[destination] ?? 0) + 1;
          }
          break;
        case model.TransactionType.refund:
          if (byId.containsKey(source)) {
            income[source] = (income[source] ?? 0) + amount;
            counts[source] = (counts[source] ?? 0) + 1;
          }
          break;
      }
    }

    return accounts.map((account) {
      final id = account.id;
      final balance = account.initialBalanceCents +
          account.adjustmentCents +
          (income[id] ?? 0) -
          (expense[id] ?? 0) +
          (transferIn[id] ?? 0) -
          (transferOut[id] ?? 0);
      return AccountBalance(
        account: account,
        balanceCents: balance,
        incomeCents: income[id] ?? 0,
        expenseCents: expense[id] ?? 0,
        transferInCents: transferIn[id] ?? 0,
        transferOutCents: transferOut[id] ?? 0,
        transactionCount: counts[id] ?? 0,
      );
    }).toList();
  }

  Future<AccountBalance?> getAccountBalance(String accountId,
      {String userId = 'primary'}) async {
    final balances = await getAccountBalances(includeArchived: true, userId: userId);
    if (balances.any((b) => b.account.id == accountId)) {
      return balances.firstWhere((b) => b.account.id == accountId);
    }
    return null;
  }

  Future<bool> setTransactionReconciled(String id, bool reconciled,
      {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'transactions',
      {'is_reconciled': reconciled ? 1 : 0, 'updated_at': _nowStamp()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  /// Solde mensuel d'un compte sur les [months] derniers mois (du plus ancien
  /// au plus récent), reconstruit à partir du solde initial et des flux.
  Future<List<AccountBalancePoint>> getAccountBalanceHistory(
    String accountId, {
    int months = 6,
    String userId = 'primary',
    DateTime? now,
  }) async {
    final account = await getAccount(accountId, userId: userId);
    if (account == null) return const [];
    final txs = await getTransactions(userId: userId, accountId: accountId);
    final current = now ?? DateTime.now();
    final points = <AccountBalancePoint>[];
    var running = account.initialBalanceCents;

    final firstMonth = DateTime(current.year, current.month - (months - 1));
    for (final tx in txs) {
      if (tx.date.isBefore(firstMonth)) {
        final amount = tx.amountCents.abs();
        if ((tx.type == model.TransactionType.income ||
                tx.type == model.TransactionType.refund) &&
            tx.accountId == accountId) {
          running += amount;
        } else if (tx.type == model.TransactionType.expense && tx.accountId == accountId) {
          running -= amount;
        } else if (tx.type == model.TransactionType.transfer) {
          if (tx.accountId == accountId) running -= amount;
          if (tx.transferAccountId == accountId) running += amount;
        }
      }
    }

    for (final a in account.adjustments) {
      if (a.date.isBefore(firstMonth)) running += a.cents;
    }

    for (var i = 0; i < months; i++) {
      final month = DateTime(current.year, current.month - (months - 1) + i);
      final next = DateTime(month.year, month.month + 1);
      for (final a in account.adjustments) {
        if (!a.date.isBefore(month) && a.date.isBefore(next)) running += a.cents;
      }
      for (final tx in txs) {
        if (tx.date.isBefore(month) || !tx.date.isBefore(next)) continue;
        final amount = tx.amountCents.abs();
        // Un remboursement se comptait comme un revenu dans le solde courant
        // (getAccountBalances) mais était ignoré ici : l'historique de solde
        // convergeait vers un montant différent du solde réellement affiché
        // pour tout compte ayant au moins un remboursement.
        if ((tx.type == model.TransactionType.income ||
                tx.type == model.TransactionType.refund) &&
            tx.accountId == accountId) {
          running += amount;
        } else if (tx.type == model.TransactionType.expense && tx.accountId == accountId) {
          running -= amount;
        } else if (tx.type == model.TransactionType.transfer) {
          if (tx.accountId == accountId) running -= amount;
          if (tx.transferAccountId == accountId) running += amount;
        }
      }
      points.add(AccountBalancePoint(month: month, balanceCents: running));
    }
    return points;
  }

  // ── Module bancaire (v14) ─────────────────────────────────────────────────
  //
  // Les champs personnels sont chiffrés au repos (libellés, montants, dates,
  // coordonnées Titulaire/IBAN, identifiants techniques de compte). Les
  // identifiants techniques (clés, `userId`) et les énumérations restent en
  // clair : ce ne sont pas des données personnelles. Aucun secret de banque en
  // ligne n'est accepté par ces tables.

  Future<String> _bankEncrypt(Object? value) async {
    final text = '${value ?? ''}';
    if (text.isEmpty) return '';
    try {
      return await CryptoService.encrypt(text);
    } catch (_) {
      // Chiffrement indisponible : on ne stocke pas de valeur illisible en
      // base ; l'appelant est responsable de l'échec remonté.
      rethrow;
    }
  }

  Future<String?> _bankDecrypt(Object? value) async {
    final text = '${value ?? ''}';
    if (text.isEmpty) return null;
    try {
      return await CryptoService.decrypt(text);
    } catch (_) {
      return text;
    }
  }

  DateTime _parseDate(Object? value, DateTime fallback) =>
      DateTime.tryParse('${value ?? ''}') ?? fallback;

  // ── Établissements ────────────────────────────────────────────────────────
  Future<Map<String, Object?>> _institutionToRow(BankInstitution institution,
      {String userId = 'primary'}) async {
    return {
      'id': institution.id,
      'name': await _bankEncrypt(institution.name),
      'country_code': institution.countryCode,
      'bic': institution.bic,
      'provider_id': institution.providerId,
      'is_deleted': institution.isDeleted ? 1 : 0,
      'userId': userId,
      'created_at': institution.createdAt.toUtc().toIso8601String(),
      'updated_at': institution.updatedAt.toUtc().toIso8601String(),
    };
  }

  Future<BankInstitution> _institutionFromRow(Map<String, Object?> row) async {
    final created = _parseDate(row['created_at'], DateTime.now());
    return BankInstitution(
      id: row['id'] as String,
      name: await _bankDecrypt(row['name']) ?? 'Établissement',
      countryCode: (row['country_code'] as String?)?.isNotEmpty == true
          ? row['country_code'] as String
          : 'FR',
      bic: (row['bic'] as String?)?.isNotEmpty == true
          ? row['bic'] as String
          : null,
      providerId: (row['provider_id'] as String?)?.isNotEmpty == true
          ? row['provider_id'] as String
          : null,
      isDeleted: ((row['is_deleted'] as int?) ?? 0) == 1,
      createdAt: created,
      updatedAt: _parseDate(row['updated_at'], created),
    );
  }

  Future<void> insertBankInstitution(BankInstitution institution,
      {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('bank_institutions',
        await _institutionToRow(institution, userId: userId),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updateBankInstitution(BankInstitution institution,
      {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_institutions',
      await _institutionToRow(institution, userId: userId),
      where: 'id = ? AND userId = ?',
      whereArgs: [institution.id, userId],
    );
    return count > 0;
  }

  Future<bool> deleteBankInstitution(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_institutions',
      {'is_deleted': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<bool> restoreBankInstitution(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_institutions',
      {'is_deleted': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<BankInstitution?> getBankInstitution(String id,
      {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('bank_institutions',
        where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) return null;
    return _institutionFromRow(rows.first);
  }

  Future<List<BankInstitution>> getBankInstitutions(
      {bool includeDeleted = false, String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query(
      'bank_institutions',
      where: includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
    final out = <BankInstitution>[];
    for (final row in rows) {
      out.add(await _institutionFromRow(row));
    }
    return out;
  }

  // ── Cartes bancaires ──────────────────────────────────────────────────────
  Future<Map<String, Object?>> _cardToRow(BankCard card,
      {String userId = 'primary'}) async {
    return {
      'id': card.id,
      'institution_id': card.institutionId,
      'account_id': card.accountId,
      'holder_name': card.holderName.isEmpty
          ? null
          : await _bankEncrypt(card.holderName),
      'last4': card.last4.isEmpty ? null : await _bankEncrypt(card.last4),
      'card_type': card.cardType.name,
      'expiry_month': card.expiryMonth,
      'expiry_year': card.expiryYear,
      'is_active': card.isActive ? 1 : 0,
      'is_deleted': card.isDeleted ? 1 : 0,
      'userId': userId,
      'created_at': card.createdAt.toUtc().toIso8601String(),
      'updated_at': card.updatedAt.toUtc().toIso8601String(),
    };
  }

  Future<BankCard> _cardFromRow(Map<String, Object?> row) async {
    final created = _parseDate(row['created_at'], DateTime.now());
    return BankCard(
      id: row['id'] as String,
      institutionId: (row['institution_id'] as String?)?.isNotEmpty == true
          ? row['institution_id'] as String
          : null,
      accountId: (row['account_id'] as String?)?.isNotEmpty == true
          ? row['account_id'] as String
          : null,
      holderName: await _bankDecrypt(row['holder_name']) ?? '',
      last4: await _bankDecrypt(row['last4']) ?? '',
      cardType: BankCardType.fromName(row['card_type'] as String?),
      expiryMonth: (row['expiry_month'] as num?)?.toInt(),
      expiryYear: (row['expiry_year'] as num?)?.toInt(),
      isActive: ((row['is_active'] as int?) ?? 1) == 1,
      isDeleted: ((row['is_deleted'] as int?) ?? 0) == 1,
      createdAt: created,
      updatedAt: _parseDate(row['updated_at'], created),
    );
  }

  Future<void> insertBankCard(BankCard card, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('bank_cards', await _cardToRow(card, userId: userId),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updateBankCard(BankCard card, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update('bank_cards',
        await _cardToRow(card, userId: userId),
        where: 'id = ? AND userId = ?', whereArgs: [card.id, userId]);
    return count > 0;
  }

  Future<bool> deleteBankCard(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_cards',
      {'is_deleted': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<bool> restoreBankCard(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_cards',
      {'is_deleted': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<List<BankCard>> getBankCards({
    String? institutionId,
    String? accountId,
    bool includeDeleted = false,
    String userId = 'primary',
  }) async {
    final db = await database;
    var where = includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0';
    final args = <Object?>[userId];
    if (institutionId != null && institutionId.isNotEmpty) {
      where += ' AND institution_id = ?';
      args.add(institutionId);
    }
    if (accountId != null && accountId.isNotEmpty) {
      where += ' AND account_id = ?';
      args.add(accountId);
    }
    final rows =
        await db.query('bank_cards', where: where, whereArgs: args);
    final out = <BankCard>[];
    for (final row in rows) {
      out.add(await _cardFromRow(row));
    }
    out.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return out;
  }

  // ── Opérations bancaires ──────────────────────────────────────────────────
  Future<Map<String, Object?>> _bankTxToRow(BankTransaction tx,
      {String userId = 'primary'}) async {
    return {
      'id': tx.id,
      'account_id': tx.accountId,
      'institution_id': tx.institutionId,
      'transaction_date':
          await _bankEncrypt(tx.transactionDate.toUtc().toIso8601String()),
      'booking_date': tx.bookingDate == null
          ? null
          : await _bankEncrypt(tx.bookingDate!.toUtc().toIso8601String()),
      'amount_cents': await _bankEncrypt(tx.amountCents.toString()),
      'currency': tx.currency,
      'label': await _bankEncrypt(tx.label),
      'original_label': (tx.originalLabel == null || tx.originalLabel!.isEmpty)
          ? null
          : await _bankEncrypt(tx.originalLabel),
      'category': await _bankEncrypt(tx.category),
      'type': tx.type.name,
      'status': tx.status.name,
      'source': tx.source.name,
      'notes': await _bankEncrypt(tx.notes),
      'reference': (tx.reference == null || tx.reference!.isEmpty)
          ? null
          : await _bankEncrypt(tx.reference),
      'linked_transaction_id': tx.linkedTransactionId,
      'fingerprint': tx.fingerprint,
      'is_deleted': tx.isDeleted ? 1 : 0,
      'userId': userId,
      'created_at': tx.createdAt.toUtc().toIso8601String(),
      'updated_at': tx.updatedAt.toUtc().toIso8601String(),
    };
  }

  Future<BankTransaction> _bankTxFromRow(Map<String, Object?> row) async {
    final created = _parseDate(row['created_at'], DateTime.now());
    final rawAmount = await _bankDecrypt(row['amount_cents']);
    int amountCents;
    final parsed = int.tryParse(rawAmount ?? '');
    if (parsed != null) {
      amountCents = parsed;
    } else {
      // Repli si une version antérieure a stocké un montant en clair.
      amountCents = int.tryParse('${row['amount_cents'] ?? ''}') ?? 0;
    }
    final txDateRaw = await _bankDecrypt(row['transaction_date']);
    final bookDateRaw = await _bankDecrypt(row['booking_date']);
    return BankTransaction(
      id: row['id'] as String,
      accountId: (row['account_id'] as String?)?.isNotEmpty == true
          ? row['account_id'] as String
          : 'default',
      institutionId: (row['institution_id'] as String?)?.isNotEmpty == true
          ? row['institution_id'] as String
          : null,
      transactionDate: DateTime.tryParse(txDateRaw ?? '') ?? created,
      bookingDate: bookDateRaw == null || bookDateRaw.isEmpty
          ? null
          : DateTime.tryParse(bookDateRaw),
      amountCents: amountCents,
      currency: (row['currency'] as String?)?.isNotEmpty == true
          ? row['currency'] as String
          : 'EUR',
      label: await _bankDecrypt(row['label']) ?? '',
      originalLabel: await _bankDecrypt(row['original_label']),
      category: await _bankDecrypt(row['category']) ?? 'Non classée',
      type: BankTransactionType.fromName(row['type'] as String?),
      status: BankTransactionStatus.fromName(row['status'] as String?),
      source: BankTransactionSource.fromName(row['source'] as String?),
      notes: await _bankDecrypt(row['notes']) ?? '',
      reference: await _bankDecrypt(row['reference']),
      linkedTransactionId:
          (row['linked_transaction_id'] as String?)?.isNotEmpty == true
              ? row['linked_transaction_id'] as String
              : null,
      fingerprint: (row['fingerprint'] as String?) ?? '',
      isDeleted: ((row['is_deleted'] as int?) ?? 0) == 1,
      createdAt: created,
      updatedAt: _parseDate(row['updated_at'], created),
    );
  }

  Future<void> insertBankTransaction(BankTransaction tx,
      {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('bank_transactions',
        await _bankTxToRow(tx, userId: userId),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updateBankTransaction(BankTransaction tx,
      {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_transactions',
      await _bankTxToRow(tx, userId: userId),
      where: 'id = ? AND userId = ?',
      whereArgs: [tx.id, userId],
    );
    return count > 0;
  }

  /// Suppression logique : la ligne reste disponible pour l'historique et
  /// l'annulation d'import.
  Future<bool> deleteBankTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_transactions',
      {'is_deleted': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<bool> restoreBankTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_transactions',
      {'is_deleted': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  /// Suppression définitive des opérations importées depuis un connecteur.
  ///
  /// Réservée à une demande explicite de l'utilisateur (déconnexion avec
  /// effacement). Les opérations saisies manuellement ou importées de fichiers
  /// ne sont jamais touchées.
  Future<int> purgeProviderBankTransactions({
    String? accountId,
    String? institutionId,
    String userId = 'primary',
  }) async {
    final conditions = <String>['userId = ?', "source = 'provider'"];
    final args = <Object?>[userId];
    if (accountId != null) {
      conditions.add('account_id = ?');
      args.add(accountId);
    }
    if (institutionId != null) {
      conditions.add('institution_id = ?');
      args.add(institutionId);
    }
    final db = await database;
    return db.delete(
      'bank_transactions',
      where: conditions.join(' AND '),
      whereArgs: args,
    );
  }

  Future<BankTransaction?> getBankTransaction(String id,
      {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('bank_transactions',
        where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) return null;
    return _bankTxFromRow(rows.first);
  }

  /// Charge les opérations puis filtre/trie en mémoire : les montants et dates
  /// sont chiffrés au repos, exactement comme pour les transactions TENΛ.
  Future<List<BankTransaction>> getBankTransactions({
    String? accountId,
    String? institutionId,
    BankTransactionType? type,
    BankTransactionStatus? status,
    DateTime? startDate,
    DateTime? endDate,
    bool includeDeleted = false,
    String userId = 'primary',
  }) async {
    final db = await database;
    final rows = await db.query(
      'bank_transactions',
      where: includeDeleted
          ? 'userId = ?'
          : 'userId = ? AND is_deleted = 0',
      whereArgs: [userId],
    );
    final out = <BankTransaction>[];
    for (final row in rows) {
      final tx = await _bankTxFromRow(row);
      if (tx.isDeleted && !includeDeleted) continue;
      if (accountId != null &&
          accountId.isNotEmpty &&
          tx.accountId != accountId) {
        continue;
      }
      if (institutionId != null &&
          institutionId.isNotEmpty &&
          tx.institutionId != institutionId) {
        continue;
      }
      if (type != null && tx.type != type) continue;
      if (status != null && tx.status != status) continue;
      if (startDate != null && tx.transactionDate.isBefore(startDate)) continue;
      if (endDate != null &&
          !tx.transactionDate.isBefore(endDate.add(const Duration(days: 1)))) {
        continue;
      }
      out.add(tx);
    }
    out.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
    return out;
  }

  /// Empreintes existantes (empreinte -> identifiant), utilisées pour la
  /// détection de doublons à l'import.
  Future<Map<String, String>> getBankTransactionFingerprints({
    String? accountId,
    String userId = 'primary',
  }) async {
    final txs = await getBankTransactions(
      accountId: accountId,
      includeDeleted: true,
      userId: userId,
    );
    return {
      for (final tx in txs)
        if (tx.fingerprint.isNotEmpty) tx.fingerprint: tx.id,
    };
  }

  // ── Imports ──────────────────────────────────────────────────────────────
  Future<Map<String, Object?>> _importToRow(BankImportRecord record,
      {String userId = 'primary'}) async {
    return {
      'id': record.id,
      'file_name': await _bankEncrypt(record.fileName),
      'format': record.format.name,
      'account_id': record.accountId,
      'institution_id': record.institutionId,
      'status': record.status.name,
      'total_rows': record.totalRows,
      'ready_rows': record.readyRows,
      'imported_rows': record.importedRows,
      'duplicate_rows': record.duplicateRows,
      'error_rows': record.errorRows,
      'skipped_rows': record.skippedRows,
      'transaction_ids': jsonEncode(record.transactionIds),
      'payload_sha256': record.payloadSha256,
      'error_message': record.errorMessage == null
          ? null
          : await _bankEncrypt(record.errorMessage),
      'userId': userId,
      'created_at': record.createdAt.toUtc().toIso8601String(),
      'completed_at': record.completedAt?.toUtc().toIso8601String(),
      'undone_at': record.undoneAt?.toUtc().toIso8601String(),
    };
  }

  Future<BankImportRecord> _importFromRow(Map<String, Object?> row) async {
    final created = _parseDate(row['created_at'], DateTime.now());
    List<String> ids = const [];
    try {
      final raw = jsonDecode('${row['transaction_ids'] ?? '[]'}');
      if (raw is List) ids = raw.map((e) => e.toString()).toList();
    } catch (_) {}
    return BankImportRecord(
      id: row['id'] as String,
      fileName: await _bankDecrypt(row['file_name']) ?? '',
      format: BankImportFormat.fromName(row['format'] as String?),
      accountId: (row['account_id'] as String?)?.isNotEmpty == true
          ? row['account_id'] as String
          : 'default',
      institutionId: (row['institution_id'] as String?)?.isNotEmpty == true
          ? row['institution_id'] as String
          : null,
      status: BankImportStatus.fromName(row['status'] as String?),
      totalRows: (row['total_rows'] as num?)?.toInt() ?? 0,
      readyRows: (row['ready_rows'] as num?)?.toInt() ?? 0,
      importedRows: (row['imported_rows'] as num?)?.toInt() ?? 0,
      duplicateRows: (row['duplicate_rows'] as num?)?.toInt() ?? 0,
      errorRows: (row['error_rows'] as num?)?.toInt() ?? 0,
      skippedRows: (row['skipped_rows'] as num?)?.toInt() ?? 0,
      transactionIds: ids,
      payloadSha256: row['payload_sha256'] as String?,
      errorMessage: await _bankDecrypt(row['error_message']),
      createdAt: created,
      completedAt: row['completed_at'] == null
          ? null
          : DateTime.tryParse(row['completed_at'] as String),
      undoneAt: row['undone_at'] == null
          ? null
          : DateTime.tryParse(row['undone_at'] as String),
    );
  }

  Future<void> insertBankImportRecord(BankImportRecord record,
      {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('bank_imports', await _importToRow(record, userId: userId),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updateBankImportRecord(BankImportRecord record,
      {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_imports',
      await _importToRow(record, userId: userId),
      where: 'id = ? AND userId = ?',
      whereArgs: [record.id, userId],
    );
    return count > 0;
  }

  Future<BankImportRecord?> getBankImportRecord(String id,
      {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('bank_imports',
        where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) return null;
    return _importFromRow(rows.first);
  }

  Future<List<BankImportRecord>> getBankImportRecords({
    String? accountId,
    String userId = 'primary',
  }) async {
    final db = await database;
    final rows = await db.query(
      'bank_imports',
      where: accountId == null || accountId.isEmpty
          ? 'userId = ?'
          : 'userId = ? AND account_id = ?',
      whereArgs:
          accountId == null || accountId.isEmpty ? [userId] : [userId, accountId],
      orderBy: 'created_at DESC',
    );
    final out = <BankImportRecord>[];
    for (final row in rows) {
      out.add(await _importFromRow(row));
    }
    return out;
  }

  /// Annule un import terminé : supprime (suppression douce, comme
  /// [deleteTransaction]) les seules transactions qu'il a créées, jamais une
  /// donnée saisie manuellement ni une mise à jour. Catalogue KALIX-F04401–04450.
  Future<void> undoBankImportRecord(String id, {String userId = 'primary'}) async {
    final record = await getBankImportRecord(id, userId: userId);
    if (record == null || !record.status.canUndo) return;
    for (final txId in record.transactionIds) {
      await deleteTransaction(txId, userId: userId);
    }
    await updateBankImportRecord(
      record.copyWith(
        status: BankImportStatus.undone,
        undoneAt: DateTime.now().toUtc(),
      ),
      userId: userId,
    );
  }

  // ── Règles de catégorisation apprises ─────────────────────────────────────
  /// Ajoute une règle apprise à partir d'une correction manuelle. Les mots-clés
  /// et la catégorie ne sont pas chiffrés : ce sont des fragments génériques
  /// de libellés bancaires, pas des montants ni des données d'identification.
  Future<void> insertCategoryRule(TransactionRule rule,
      {String userId = 'primary'}) async {
    final db = await database;
    await db.insert(
      'category_rules',
      {
        'id': 'rule_${DateTime.now().microsecondsSinceEpoch}',
        'keywords': jsonEncode(rule.keywords),
        'category': rule.category,
        'priority': rule.priority,
        'is_deleted': 0,
        'userId': userId,
        'created_at': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Charge les règles apprises, actives et non supprimées, triées des plus
  /// récentes aux plus anciennes. Fusionnées avec [TransactionRuleService.defaultRules]
  /// par l'appelant.
  Future<List<TransactionRule>> getCategoryRules({String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query(
      'category_rules',
      where: 'userId = ? AND is_deleted = 0',
      whereArgs: [userId],
      orderBy: 'created_at DESC',
    );
    return rows.map((row) {
      final keywords = (jsonDecode(row['keywords'] as String) as List)
          .map((k) => '$k')
          .toList();
      return TransactionRule(
        keywords: keywords,
        category: row['category'] as String,
        priority: (row['priority'] as num?)?.toInt() ?? 100,
        userDefined: true,
      );
    }).toList();
  }

  /// Supprime (suppression douce) une règle apprise identifiée par ses
  /// mots-clés et sa catégorie — les lignes n'exposent pas d'identifiant côté
  /// UI de gestion des règles.
  Future<void> deleteCategoryRuleByContent(List<String> keywords, String category,
      {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('category_rules',
        where: 'userId = ? AND category = ? AND is_deleted = 0',
        whereArgs: [userId, category]);
    for (final row in rows) {
      final rowKeywords = (jsonDecode(row['keywords'] as String) as List)
          .map((k) => '$k')
          .toList();
      if (rowKeywords.join('|') == keywords.join('|')) {
        await db.update('category_rules', {'is_deleted': 1},
            where: 'id = ?', whereArgs: [row['id']]);
      }
    }
  }

  /// Construit un [TransactionRuleService] incluant les règles système et les
  /// règles apprises localement, triées par priorité (apprises d'abord).
  Future<TransactionRuleService> buildRuleService({String userId = 'primary'}) async {
    final learned = await getCategoryRules(userId: userId);
    return TransactionRuleService(
      rules: [...learned, ...TransactionRuleService.defaultRules],
    );
  }

  // ── Connexions déclaratives ───────────────────────────────────────────────
  Future<Map<String, Object?>> _connectionToRow(BankConnection connection,
      {String userId = 'primary'}) async {
    return {
      'id': connection.id,
      'institution_id': connection.institutionId,
      'provider_id': connection.providerId,
      'external_account_id': connection.externalAccountId.isEmpty
          ? null
          : await _bankEncrypt(connection.externalAccountId),
      'status': connection.status.name,
      'settings_json':
          connection.settings.isEmpty ? '{}' : jsonEncode(connection.settings),
      'last_error': connection.lastError == null
          ? null
          : await _bankEncrypt(connection.lastError),
      'userId': userId,
      'created_at': connection.createdAt.toUtc().toIso8601String(),
      'updated_at': connection.updatedAt.toUtc().toIso8601String(),
      'last_sync_at': connection.lastSyncAt?.toUtc().toIso8601String(),
    };
  }

  Future<BankConnection> _connectionFromRow(Map<String, Object?> row) async {
    final created = _parseDate(row['created_at'], DateTime.now());
    Map<String, dynamic> settings = const {};
    try {
      final raw = jsonDecode('${row['settings_json'] ?? '{}'}');
      if (raw is Map) settings = Map<String, dynamic>.from(raw);
    } catch (_) {}
    return BankConnection(
      id: row['id'] as String,
      institutionId: (row['institution_id'] as String?) ?? '',
      providerId: (row['provider_id'] as String?) ?? '',
      externalAccountId: await _bankDecrypt(row['external_account_id']) ?? '',
      status: BankConnectionStatus.fromName(row['status'] as String?),
      settings: settings,
      lastError: await _bankDecrypt(row['last_error']),
      createdAt: created,
      updatedAt: _parseDate(row['updated_at'], created),
      lastSyncAt: row['last_sync_at'] == null
          ? null
          : DateTime.tryParse(row['last_sync_at'] as String),
    );
  }

  Future<void> insertBankConnection(BankConnection connection,
      {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('bank_connections',
        await _connectionToRow(connection, userId: userId),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updateBankConnection(BankConnection connection,
      {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'bank_connections',
      await _connectionToRow(connection, userId: userId),
      where: 'id = ? AND userId = ?',
      whereArgs: [connection.id, userId],
    );
    return count > 0;
  }

  Future<bool> deleteBankConnection(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.delete('bank_connections',
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
    return count > 0;
  }

  Future<List<BankConnection>> getBankConnections(
      {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('bank_connections',
        where: 'userId = ?', whereArgs: [userId], orderBy: 'created_at ASC');
    final out = <BankConnection>[];
    for (final row in rows) {
      out.add(await _connectionFromRow(row));
    }
    return out;
  }

  // ── Budgets ──────────────────────────────────────────────────────────────
  Future<Map<String, Object?>> _budgetToRow(BudgetEntry b, {String userId = 'primary'}) async => {
    'id': b.id,
    'category': b.category,
    'amount_cents': await CryptoService.encrypt(b.amountCents.toString()),
    'is_deleted': b.isDeleted ? 1 : 0,
    'updated_at': DateTime.now().toUtc().toIso8601String(),
    'userId': userId,
    'carry_over': b.carryOverEnabled ? 1 : 0,
  };

  Future<BudgetEntry> _budgetFromRow(Map<String, Object?> r) async {
    final raw = '${r['amount_cents']}';
    int cents;
    try {
      final clear = await CryptoService.decrypt(raw);
      cents = int.parse(clear);
    } on CryptoException {
      cents = await _legacyAmountToCents(raw);
    } catch (_) {
      cents = int.tryParse(raw) ?? await _legacyAmountToCents(raw);
    }
    return BudgetEntry(
      id: (r['id'] as String?) ?? '',
      category: r['category'] as String?,
      amountCents: cents,
      isDeleted: ((r['is_deleted'] as int?) ?? 0) == 1,
      carryOverEnabled: ((r['carry_over'] as int?) ?? 0) == 1,
    );
  }

  Future<void> insertBudget(BudgetEntry budget, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('budgets', await _budgetToRow(budget, userId: userId), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateBudget(BudgetEntry budget, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('budgets', await _budgetToRow(budget, userId: userId),
        where: 'id = ? AND userId = ?', whereArgs: [budget.id, userId]);
  }

  Future<void> deleteBudget(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('budgets', {'is_deleted': 1, 'updated_at': _nowStamp()}, where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<List<BudgetEntry>> getBudgets({bool includeDeleted = false, String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('budgets',
        where: includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0', whereArgs: [userId]);
    final out = <BudgetEntry>[];
    for (final r in rows) { out.add(await _budgetFromRow(r)); }
    return out;
  }

  Future<double> getGlobalBudget({String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('budgets',
        where: 'userId = ? AND id = ? AND is_deleted = 0', whereArgs: [userId, 'global'], limit: 1);
    if (rows.isEmpty) return 0;
    return (await _budgetFromRow(rows.first)).amountCents / 100.0;
  }

  Future<void> setGlobalBudget(double amount, {String userId = 'primary'}) async {
    await insertBudget(
        BudgetEntry(id: 'global', category: null, amountCents: Money.fromEuros(amount).cents),
        userId: userId);
  }

  Future<double> getCategoryBudget(String category, {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('budgets',
        where: 'userId = ? AND id = ? AND is_deleted = 0', whereArgs: [userId, category], limit: 1);
    if (rows.isEmpty) return 0;
    return (await _budgetFromRow(rows.first)).amountCents / 100.0;
  }

  Future<bool> getCategoryBudgetCarryOverEnabled(String category, {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('budgets',
        where: 'userId = ? AND id = ? AND is_deleted = 0', whereArgs: [userId, category], limit: 1);
    if (rows.isEmpty) return false;
    return (await _budgetFromRow(rows.first)).carryOverEnabled;
  }

  Future<void> setCategoryBudget(String category, double amount, {String userId = 'primary'}) async {
    // Conserve le réglage de report existant : régler un nouveau montant ne
    // doit pas désactiver silencieusement le report déjà choisi pour cette
    // catégorie.
    final carryOver = await getCategoryBudgetCarryOverEnabled(category, userId: userId);
    await insertBudget(
        BudgetEntry(
            id: category,
            category: category,
            amountCents: Money.fromEuros(amount).cents,
            carryOverEnabled: carryOver),
        userId: userId);
  }

  Future<void> setCategoryBudgetCarryOver(String category, bool enabled, {String userId = 'primary'}) async {
    final amount = await getCategoryBudget(category, userId: userId);
    await insertBudget(
        BudgetEntry(
            id: category,
            category: category,
            amountCents: Money.fromEuros(amount).cents,
            carryOverEnabled: enabled),
        userId: userId);
  }

  /// Budget effectif d'une catégorie pour [month] : le montant réglé, plus le
  /// solde non dépensé du **seul mois précédent** si le report est activé
  /// (KALIX-F07551–07600) — un report sur un seul mois, comme décrit dans le
  /// catalogue fonctionnel, pas une reconstitution sur plusieurs mois : le
  /// solde non dépensé de janvier n'est pas reporté sur mars s'il n'a pas été
  /// dépensé en février non plus. Un dépassement du mois précédent n'est
  /// jamais répercuté (le report ne descend jamais sous le montant réglé).
  Future<double> getEffectiveCategoryBudget(String category, DateTime month, {String userId = 'primary'}) async {
    final base = await getCategoryBudget(category, userId: userId);
    if (base <= 0) return base;
    final carryOverEnabled = await getCategoryBudgetCarryOverEnabled(category, userId: userId);
    if (!carryOverEnabled) return base;

    final transactions = await getTransactions(userId: userId);
    final spent = <int, double>{};
    for (final t in transactions) {
      if (t.type != model.TransactionType.expense || t.category != category) {
        continue;
      }
      final m = t.date.year * 12 + t.date.month - 1;
      spent[m] = (spent[m] ?? 0) + t.amount;
    }

    // Report en chaîne : ce qui reste d'un mois passe au suivant, depuis la
    // première dépense de la catégorie (douze mois au plus).
    final target = month.year * 12 + month.month - 1;
    var from = target - 1;
    for (final m in spent.keys) {
      if (m < from && m >= target - 12) from = m;
    }
    var carried = 0.0;
    for (var m = from; m < target; m++) {
      final left = base + carried - (spent[m] ?? 0);
      carried = left > 0 ? left : 0;
    }
    return base + carried;
  }

  Future<void> deleteCategoryBudget(String category, {String userId = 'primary'}) async {
    await deleteBudget(category, userId: userId);
  }

  // ── Goals ────────────────────────────────────────────────────────────────
  Future<Map<String, Object?>> _goalToRow(GoalEntry g, {String userId = 'primary'}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    return {
      'id': g.id,
      'name': await CryptoService.encrypt(g.name),
      'target_cents': await CryptoService.encryptNumber(g.targetCents.toDouble()),
      'saved_cents': await CryptoService.encryptNumber(g.savedCents.toDouble()),
      'is_deleted': g.isDeleted ? 1 : 0,
      'userId': userId,
      'category': g.category,
      'target_date': g.targetDate,
      'recurring_amount_cents': g.recurringAmountCents == null ? null : await CryptoService.encryptNumber(g.recurringAmountCents!.toDouble()),
      'recurring_start_date': g.recurringStartDate,
      'milestones': g.milestones,
      'created_at': g.createdAt.isEmpty ? now : g.createdAt,
      'updated_at': g.updatedAt.isEmpty ? now : g.updatedAt,
    };
  }

  Future<GoalEntry> _goalFromRow(Map<String, Object?> r) async {
    Future<double> dn(Object? v) async { final s='${v ?? '0'}'; try { return await CryptoService.decryptNumber(s); } catch (_) { return double.tryParse(s) ?? 0; } }
    Future<String> ds(Object? v) async { final s=(v??'').toString(); try { return await CryptoService.decrypt(s); } catch (_) { return s; } }
    return GoalEntry(
      id: (r['id'] as String?) ?? '',
      name: await ds(r['name']),
      targetCents: (await dn(r['target_cents'])).round(),
      savedCents: (await dn(r['saved_cents'])).round(),
      isDeleted: ((r['is_deleted'] as int?) ?? 0) == 1,
      category: (r['category'] as String?) ?? 'other',
      targetDate: r['target_date'] as String?,
      recurringAmountCents: r['recurring_amount_cents'] == null ? null : (await dn(r['recurring_amount_cents'])).round(),
      recurringStartDate: r['recurring_start_date'] as String?,
      milestones: (r['milestones'] as String?) ?? '[25,50,75,100]',
      createdAt: (r['created_at'] as String?) ?? '',
      updatedAt: (r['updated_at'] as String?) ?? '',
    );
  }

  Future<void> insertGoal(GoalEntry goal, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('goals', await _goalToRow(goal, userId: userId), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateGoal(GoalEntry goal, {String userId = 'primary'}) async {
    await insertGoal(goal, userId: userId);
  }

  Future<void> deleteGoal(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('goals', {'is_deleted': 1, 'updated_at': _nowStamp()}, where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<void> purgeGoal(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.delete('goals', where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<List<GoalEntry>> getGoals({bool includeDeleted = false, String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('goals',
        where: includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0', whereArgs: [userId], orderBy: 'updated_at DESC');
    final out = <GoalEntry>[];
    for (final r in rows) { out.add(await _goalFromRow(r)); }
    return out;
  }

  // ── Documents (LOT 8) — métadonnées chiffrées, scopées userId ───────────
  Future<Map<String, Object?>> _documentToRow(TransactionDocument d, {String userId = 'primary'}) async => {
    'id': d.id,
    'transaction_id': d.transactionId,
    'file_name': await CryptoService.encrypt(d.fileName),
    'relative_path': await CryptoService.encrypt(d.relativePath),
    'mime_type': d.mimeType,
    'size_bytes': d.sizeBytes,
    'sha256': d.sha256 == null ? null : await CryptoService.encrypt(d.sha256!),
    'note': d.note == null ? null : await CryptoService.encrypt(d.note!),
    'category': d.category == null ? null : await CryptoService.encrypt(d.category!),
    'userId': userId,
    'created_at': d.createdAt,
    'updated_at': d.updatedAt,
    'is_deleted': d.isDeleted ? 1 : 0,
  };

  Future<TransactionDocument> _documentFromRow(Map<String, Object?> r) async {
    Future<String?> decOpt(Object? v) async { if (v == null) return null; try { return await CryptoService.decrypt('$v'); } catch (_) { return '$v'; } }
    Future<String> dec(Object? v, [String fb = '']) async { try { return await CryptoService.decrypt('${v ?? fb}'); } catch (_) { return '${v ?? fb}'; } }
    return TransactionDocument(
      id: (r['id'] as String?) ?? '',
      transactionId: (r['transaction_id'] as String?) ?? '',
      fileName: await dec(r['file_name'], 'document'),
      relativePath: await dec(r['relative_path']),
      mimeType: (r['mime_type'] as String?) ?? 'application/octet-stream',
      sizeBytes: (r['size_bytes'] as num?)?.toInt() ?? 0,
      sha256: await decOpt(r['sha256']),
      note: await decOpt(r['note']),
      category: await decOpt(r['category']),
      createdAt: (r['created_at'] as String?) ?? '',
      updatedAt: (r['updated_at'] as String?) ?? '',
      isDeleted: ((r['is_deleted'] as int?) ?? 0) == 1,
    );
  }

  Future<void> insertDocument(TransactionDocument doc, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('documents', await _documentToRow(doc, userId: userId), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateDocument(TransactionDocument doc, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('documents', await _documentToRow(doc, userId: userId),
        where: 'id = ? AND userId = ?', whereArgs: [doc.id, userId]);
  }

  Future<void> upsertDocument(TransactionDocument doc, {String userId = 'primary'}) async {
    await insertDocument(doc, userId: userId);
  }

  Future<TransactionDocument?> getDocumentById(String id, {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('documents', where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) return null;
    return _documentFromRow(rows.first);
  }

  Future<List<TransactionDocument>> getDocumentsForTransaction(String transactionId,
      {String userId = 'primary', bool includeDeleted = false}) async {
    final db = await database;
    final where = includeDeleted
        ? 'transaction_id = ? AND userId = ?'
        : 'transaction_id = ? AND userId = ? AND is_deleted = 0';
    final rows = await db.query('documents', where: where, whereArgs: [transactionId, userId], orderBy: 'created_at DESC');
    final out = <TransactionDocument>[];
    for (final r in rows) { out.add(await _documentFromRow(r)); }
    return out;
  }

  Future<List<TransactionDocument>> getAllDocuments({String userId = 'primary', bool includeDeleted = true}) async {
    final db = await database;
    final where = includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0';
    final rows = await db.query('documents', where: where, whereArgs: [userId], orderBy: 'created_at DESC');
    final out = <TransactionDocument>[];
    for (final r in rows) { out.add(await _documentFromRow(r)); }
    return out;
  }

  Future<void> deleteDocument(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('documents', {'is_deleted': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<void> restoreDocument(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('documents', {'is_deleted': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  // ── Categories (LOT 9.2) — catégories enrichies SQLite ──────────────────
  Future<Map<String, Object?>> _categoryToRow(Category category, {String userId = 'primary'}) async {
    return {
      'id': category.id,
      'name': await CryptoService.encrypt(category.name),
      'color': category.color,
      'icon_code_point': category.iconCodePoint,
      'icon_font_family': category.iconFontFamily,
      'icon_font_package': category.iconFontPackage,
      'validation_rules': category.validationRules == null ? null : await CryptoService.encrypt(jsonEncode(category.validationRules!.toJson())),
      'is_system': category.isSystem ? 1 : 0,
      'is_deleted': category.isDeleted ? 1 : 0,
      'parent_id': category.parentId,
      'userId': userId,
      'created_at': category.createdAt.toIso8601String(),
      'updated_at': category.updatedAt.toIso8601String(),
    };
  }

  Future<Category> _categoryFromRow(Map<String, Object?> r) async {
    Future<String> dec(Object? v, [String fb = '']) async {
      try { return await CryptoService.decrypt('${v ?? fb}'); } catch (_) { return '${v ?? fb}'; }
    }
    Future<String?> decOpt(Object? v) async {
      if (v == null) return null;
      try { return await CryptoService.decrypt('$v'); } catch (_) { return '$v'; }
    }
    CategoryValidationRules? rules;
    final rulesRaw = await decOpt(r['validation_rules']);
    if (rulesRaw != null && rulesRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(rulesRaw);
        if (decoded is Map) {
          rules = CategoryValidationRules.fromJson(
              decoded.map((k, v) => MapEntry('$k', v)));
        }
      } catch (_) {
        rules = null;
      }
    }
    return Category(
      id: (r['id'] as String?) ?? '',
      name: await dec(r['name']),
      color: (r['color'] as String?) ?? '#757575',
      iconCodePoint: (r['icon_code_point'] as int?) ?? 0xe3ae,
      iconFontFamily: r['icon_font_family'] as String?,
      iconFontPackage: r['icon_font_package'] as String?,
      validationRules: rules,
      isSystem: ((r['is_system'] as int?) ?? 0) == 1,
      isDeleted: ((r['is_deleted'] as int?) ?? 0) == 1,
      userId: (r['userId'] as String?) ?? 'primary',
      createdAt: DateTime.tryParse('${r['created_at']}') ?? DateTime.now(),
      updatedAt: DateTime.tryParse('${r['updated_at']}') ?? DateTime.now(),
      parentId: r['parent_id'] as String?,
    );
  }

  Future<void> insertCategory(Category category, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('categories', await _categoryToRow(category, userId: userId), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateCategory(Category category, {String userId = 'primary'}) async {
    await insertCategory(category, userId: userId);
  }

  Future<void> deleteCategory(String id, {String userId = 'primary'}) async {
    final db = await database;
    // Les catégories système ne peuvent pas être supprimées
    final rows = await db.query('categories', where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isNotEmpty && ((rows.first['is_system'] as int?) ?? 0) == 1) {
      return; // Silencieux: catégorie système protégée
    }
    await db.update('categories', {'is_deleted': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<void> purgeCategory(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.delete('categories', where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<void> restoreCategory(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('categories', {'is_deleted': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<List<Category>> getCategories({bool includeDeleted = false, String userId = 'primary'}) async {
    final db = await database;
    final where = includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0';
    final rows = await db.query('categories', where: where, whereArgs: [userId], orderBy: 'name ASC');
    final out = <Category>[];
    for (final r in rows) { out.add(await _categoryFromRow(r)); }
    return out;
  }

  Future<Category?> getCategoryById(String id, {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('categories', where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) return null;
    return _categoryFromRow(rows.first);
  }

  // ── Recurring Transactions (LOT 9.3) — transactions récurrentes/échéances ──
  Future<Map<String, Object?>> _recurringToRow(RecurringTransaction r, {String userId = 'primary'}) async {
    return {
      'id': r.id,
      'name': await CryptoService.encrypt(r.name),
      'amount_cents': await CryptoService.encrypt(r.amountCents.toString()),
      'category': await CryptoService.encrypt(r.category),
      'description': r.description == null ? null : await CryptoService.encrypt(r.description!),
      'type': await CryptoService.encrypt(r.type.name),
      'account_id': r.accountId,
      'transfer_account_id': r.transferAccountId,
      'frequency': r.frequency.name,
      'day_of_month': r.dayOfMonth,
      'day_of_week': r.dayOfWeek,
      'start_date': r.startDate.toIso8601String(),
      'end_date': r.endDate?.toIso8601String(),
      'last_generated_date': r.lastGeneratedDate?.toIso8601String(),
      'next_generation_date': r.nextGenerationDate.toIso8601String(),
      'is_active': r.isActive ? 1 : 0,
      'is_deleted': r.isDeleted ? 1 : 0,
      'userId': userId,
      'created_at': r.createdAt.toIso8601String(),
      'updated_at': r.updatedAt.toIso8601String(),
    };
  }

  Future<RecurringTransaction> _recurringFromRow(Map<String, Object?> r) async {
    Future<String> dec(Object? v, [String fb = '']) async {
      try { return await CryptoService.decrypt('${v ?? fb}'); } catch (_) { return '${v ?? fb}'; }
    }
    Future<String?> decOpt(Object? v) async {
      if (v == null) return null;
      try { return await CryptoService.decrypt('$v'); } catch (_) { return '$v'; }
    }
    return RecurringTransaction(
      id: (r['id'] as String?) ?? '',
      name: await dec(r['name']),
      amountCents: int.tryParse(await dec(r['amount_cents'], '0')) ?? 0,
      category: await dec(r['category']),
      description: await decOpt(r['description']),
      type: model.TransactionType.values.byName(await dec(r['type'])),
      accountId: (r['account_id'] as String?) ?? 'default',
      transferAccountId: r['transfer_account_id'] as String?,
      frequency: RecurrenceFrequency.fromString((r['frequency'] as String?) ?? 'monthly'),
      dayOfMonth: r['day_of_month'] as int?,
      dayOfWeek: r['day_of_week'] as int?,
      startDate: DateTime.parse('${r['start_date']}'),
      endDate: r['end_date'] == null ? null : DateTime.tryParse('${r['end_date']}'),
      lastGeneratedDate: r['last_generated_date'] == null ? null : DateTime.tryParse('${r['last_generated_date']}'),
      nextGenerationDate: DateTime.parse('${r['next_generation_date']}'),
      isActive: ((r['is_active'] as int?) ?? 1) == 1,
      isDeleted: ((r['is_deleted'] as int?) ?? 0) == 1,
      userId: (r['userId'] as String?) ?? 'primary',
      createdAt: DateTime.tryParse('${r['created_at']}') ?? DateTime.now(),
      updatedAt: DateTime.tryParse('${r['updated_at']}') ?? DateTime.now(),
    );
  }

  Future<void> insertRecurringTransaction(RecurringTransaction r, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('recurring_transactions', await _recurringToRow(r, userId: userId), conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> updateRecurringTransaction(RecurringTransaction r, {String userId = 'primary'}) async {
    await insertRecurringTransaction(r, userId: userId);
  }

  Future<void> deleteRecurringTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('recurring_transactions', {'is_deleted': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<void> purgeRecurringTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.delete('recurring_transactions', where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<void> restoreRecurringTransaction(String id, {String userId = 'primary'}) async {
    final db = await database;
    await db.update('recurring_transactions', {'is_deleted': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
        where: 'id = ? AND userId = ?', whereArgs: [id, userId]);
  }

  Future<List<RecurringTransaction>> getRecurringTransactions({bool includeDeleted = false, String userId = 'primary'}) async {
    final db = await database;
    final where = includeDeleted ? 'userId = ?' : 'userId = ? AND is_deleted = 0';
    final rows = await db.query('recurring_transactions', where: where, whereArgs: [userId], orderBy: 'next_generation_date ASC');
    final out = <RecurringTransaction>[];
    for (final r in rows) { out.add(await _recurringFromRow(r)); }
    return out;
  }

  Future<RecurringTransaction?> getRecurringTransactionById(String id, {String userId = 'primary'}) async {
    final db = await database;
    final rows = await db.query('recurring_transactions', where: 'id = ? AND userId = ?', whereArgs: [id, userId], limit: 1);
    if (rows.isEmpty) return null;
    return _recurringFromRow(rows.first);
  }

  /// Génère les transactions dues pour toutes les récurrences actives.
  ///
  /// Idempotent : l'identifiant de chaque transaction générée est déterministe
  /// (`rec_<règle>_<AAAAMMJJ>`), donc relancer la génération ne crée pas de
  /// doublon. Retourne le nombre de transactions réellement créées.
  Future<int> generateDueRecurringTransactions({
    String userId = 'primary',
    DateTime? now,
    int maxPerRule = 120,
  }) async {
    final db = await database;
    final reference = now ?? DateTime.now();
    final today = DateTime(
        reference.year, reference.month, reference.day, 23, 59, 59, 999);
    final recurring = await getRecurringTransactions(userId: userId);
    int generated = 0;
    for (final r in recurring) {
      if (!r.isActive || r.isDeleted) continue;
      var nextGen = r.nextGenerationDate;
      DateTime? lastGen;
      var stillActive = true;
      var guard = 0;
      while (!nextGen.isAfter(today) && guard < maxPerRule) {
        if (r.endDate != null && nextGen.isAfter(r.endDate!)) {
          stillActive = false;
          break;
        }
        final id = _recurringTransactionId(r.id, nextGen);
        final existing = await db.query('transactions',
            columns: ['id'],
            where: 'id = ? AND userId = ?',
            whereArgs: [id, userId],
            limit: 1);
        if (existing.isEmpty) {
          final tx = model.Transaction(
            id: id,
            amountCents: r.amountCents,
            category: r.category,
            description: r.description ?? r.name,
            date: nextGen,
            type: r.type,
            accountId: r.accountId,
            transferAccountId: r.transferAccountId,
            notes: 'Générée par la récurrence « ${r.name} »',
          );
          await insertTransaction(tx, userId: userId);
          generated++;
        }
        lastGen = nextGen;
        final following = r.calculateNextGenerationDate(fromDate: nextGen);
        if (!following.isAfter(nextGen)) break;
        nextGen = following;
        guard++;
      }
      if (lastGen != null || !stillActive) {
        await updateRecurringTransaction(
          r.copyWith(
            lastGeneratedDate: lastGen,
            nextGenerationDate: nextGen,
            isActive: stillActive,
          ),
          userId: userId,
        );
      }
    }
    return generated;
  }

  String _recurringTransactionId(String ruleId, DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return 'rec_${ruleId}_${date.year}$month$day';
  }


  Future<String> exportTransactionsToCsv({bool includeDeleted = false, String userId = 'primary'}) async {
    final transactions = await getTransactions(includeDeleted: includeDeleted, userId: userId);
    final rows = <List<dynamic>>[
      ['id', 'amount', 'category', 'description', 'date', 'type', 'isDeleted', 'notes', 'tags', 'account', 'transferAccount']
    ];
    for (final tx in transactions) {
      rows.add([
        tx.id,
        tx.amount.toStringAsFixed(2).replaceAll('.', ','),
        csvSafe(tx.category),
        csvSafe(tx.description),
        '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')}',
        tx.type.name,
        tx.isDeleted ? '1' : '0',
        csvSafe(tx.notes),
        csvSafe(tx.tags.join(', ')),
        tx.accountId,
        tx.transferAccountId ?? '',
      ]);
    }
    return const ListToCsvConverter(eol: '\n').convert(rows);
  }

  Future<int> importTransactionsFromCsv(String csvData, {String userId = 'primary'}) async {
    if (csvData.trim().isEmpty) return 0;
    final rows = const CsvToListConverter(eol: '\n', shouldParseNumbers: false).convert(csvData);
    if (rows.isEmpty || rows.length < 2) return 0;
    final headers = rows.first.map((e) => e.toString().toLowerCase().trim()).toList();
    int idx(String name) => headers.indexOf(name);
    final iDate = idx('date');
    final iAmount = idx('amount') >= 0 ? idx('amount') : idx('montant');
    final iAmountCents = idx('amount_cents') >= 0 ? idx('amount_cents') : idx('amountcents');
    final iDesc = idx('description') >= 0 ? idx('description') : (idx('libelle') >= 0 ? idx('libelle') : idx('label'));
    final iCat = idx('category') >= 0 ? idx('category') : idx('categorie');
    final iType = idx('type');
    final iDeleted = idx('isdeleted');
    final iNotes = idx('notes');
    final iTags = idx('tags') >= 0 ? idx('tags') : idx('etiquettes');
    final iAccount = idx('account');
    final iTransfer = idx('transferaccount');
    final iId = idx('id');
    if (iDate < 0 || (iAmount < 0 && iAmountCents < 0)) return 0;
    int imported = 0;
    for (var i = 1; i < rows.length; i++) {
      try {
        final row = rows[i];
        if (row.isEmpty) continue;
        String cell(int j) => (j >= 0 && j < row.length) ? row[j].toString().trim() : '';
        final dateStr = cell(iDate);
        if (dateStr.isEmpty) continue;
        DateTime date;
        try { date = DateTime.parse(dateStr); } catch (_) {
          final parts = dateStr.split(RegExp(r'[-/]'));
          if (parts.length != 3) continue;
          if (parts[0].length == 4) {
            date = DateTime(int.parse(parts[0]), int.parse(parts[1]), int.parse(parts[2]));
          } else {
            final y = parts[2].length == 2 ? '20${parts[2]}' : parts[2];
            date = DateTime(int.parse(y), int.parse(parts[1]), int.parse(parts[0]));
          }
        }
        final amountCents = iAmountCents >= 0 && cell(iAmountCents).isNotEmpty
            ? int.parse(cell(iAmountCents).replaceAll(' ', ''))
            : Money.parseToCents(cell(iAmount));
        final description = iDesc >= 0 ? cell(iDesc) : '';
        final category = (iCat >= 0 && cell(iCat).isNotEmpty) ? cell(iCat) : 'Autre';
        final typeStr = iType >= 0 ? cell(iType).toLowerCase() : 'expense';
        model.TransactionType type;
        switch (typeStr) {
          case 'income': type = model.TransactionType.income; break;
          case 'expense': type = model.TransactionType.expense; break;
          case 'transfer': type = model.TransactionType.transfer; break;
          case 'refund': type = model.TransactionType.refund; break;
          default: continue;
        }
        final isDeleted = iDeleted >= 0 && cell(iDeleted) == '1';
        final notes = iNotes >= 0 ? cell(iNotes) : '';
        String id;
        if (iId >= 0) {
          final rawId = cell(iId);
          if (rawId.isEmpty) continue;
          id = rawId;
        } else {
          id = 'imp_${date.millisecondsSinceEpoch}_$i';
        }
        await insertTransaction(model.Transaction(
            id: id, amountCents: amountCents, category: category, description: description,
            date: date, type: type, isDeleted: isDeleted, notes: notes,
            accountId: cell(iAccount).isEmpty ? 'default' : cell(iAccount),
            transferAccountId:
                cell(iTransfer).isEmpty ? null : cell(iTransfer),
            tags: cell(iTags)
                .split(',')
                .map((t) => t.trim())
                .where((t) => t.isNotEmpty)
                .toList()), userId: userId);
        imported++;
      } catch (_) { continue; }
    }
    return imported;
  }

  // ── Migration message ────────────────────────────────────────────────────
  Future<ImportContext> getImportContext({String userId = 'primary'}) async {
    final txs = await getTransactions(userId: userId, includeDeleted: true);
    final fps = <String>{};
    final ids = <String, String>{};
    final refs = <ExistingTransactionRef>[];
    for (final t in txs) {
      final signedCents = t.type == model.TransactionType.expense
          ? -t.amountCents.abs()
          : t.amountCents.abs();
      final fp = ImportService.fingerprintFor(
        date: t.date,
        amountCents: signedCents,
        description: t.description,
      );
      fps.add(fp);
      ids[t.id] = fp;
      refs.add(
        ExistingTransactionRef(
          id: t.id,
          date: t.date,
          amountCentsSigned: signedCents,
          description: t.description,
          category: t.category,
        ),
      );
    }
    final categories = <String>{};
    final accounts = <String>{};
    try {
      for (final category in await getCategories(
        includeDeleted: true,
        userId: userId,
      )) {
        if (category.name.trim().isNotEmpty) categories.add(category.name);
      }
      for (final account in await getAccounts(
        includeArchived: true,
        userId: userId,
      )) {
        accounts.add(account.id);
      }
    } catch (_) {
      // La déduplication reste utilisable même si une table annexe est absente
      // (base ancienne en cours de migration).
    }
    return ImportContext(
      fingerprints: fps,
      existingIds: ids,
      existingTransactions: refs,
      knownCategories: categories,
      knownAccountIds: accounts,
    );
  }

  Future<ImportCommitResult> commitImportPlan(List<PreparedTransaction> prepared, {String userId = 'primary'}) async {
    int imported = 0, updated = 0, skipped = 0;
    final conflicts = <String>[];
    final insertedIds = <String>[];
    final db = await database;
    await db.transaction((txn) async {
      for (final p in prepared) {
        final existing = await txn.query('transactions', columns: ['id'], where: 'id = ? AND userId = ?', whereArgs: [p.id, userId], limit: 1);
        final tx = p.toTransaction(preserveSignedAmount: p.preserveSignedAmount);
        if (existing.isNotEmpty) {
          if (p.canonicalIdUpdate) {
            // Un fichier sans étiquettes ne doit pas effacer celles de la
            // transaction existante.
            final row = await _toRow(tx, userId: userId)
              ..remove('refund_of');
            if (p.tags.isEmpty) row.remove('tags');
            await txn.update('transactions', row, where: 'id = ? AND userId = ?', whereArgs: [p.id, userId]);
            updated++;
            imported++;
          } else { skipped++; conflicts.add('Collision ID ${p.id}: existant conservé'); }
          continue;
        }
        await txn.insert('transactions', await _toRow(tx, userId: userId), conflictAlgorithm: ConflictAlgorithm.abort);
        imported++;
        insertedIds.add(p.id);
      }
    });
    return ImportCommitResult(imported: imported, updated: updated, skipped: skipped, conflicts: conflicts, insertedIds: insertedIds);
  }

  static void _checkAndSetMigrationMessage(int oldVersion, int newVersion) {
    if (oldVersion < 3 && newVersion >= 3) {
      _migrationMessage = 'Tes données ont été migrées vers le chiffrement renforcé au démarrage précédent.';
    } else if (oldVersion < 5 && newVersion >= 5) {
      _migrationMessage = 'Tes budgets et objectifs ont été chiffrés pour une sécurité renforcée.';
    } else if (oldVersion < 7 && newVersion >= 7) {
      _migrationMessage = 'Tes objectifs d\'épargne ont été enrichis avec catégories, dates cibles et contributions récurrentes.';
    } else if (oldVersion < 9 && newVersion >= 9) {
      _migrationMessage = 'Justificatifs locaux et isolation des profils activés (données préservées).';
    } else if (oldVersion < 10 && newVersion >= 10) {
      _migrationMessage = 'Montants convertis en centimes entiers pour des calculs exacts (données préservées).';
    } else if (oldVersion < 11 && newVersion >= 11) {
      _migrationMessage = 'Patrimoine déclaratif ajouté (comptes, actifs et passifs saisis localement).';
    } else if (oldVersion < 12 && newVersion >= 12) {
      _migrationMessage = 'Comptes financiers ajoutés : tes transactions existantes sont rattachées au compte principal.';
    } else {
      _migrationMessage = null;
    }
  }

  static String? get migrationMessage => _migrationMessage;
  static int get storedSchemaVersion => _storedSchemaVersion;

  Future<List<FinanceEntry>> getFinanceEntries({String userId = 'primary', bool includeArchived = true}) async {
    final db = await database;
    final rows = await db.query(
      'finance_entries',
      where: includeArchived ? 'userId = ?' : 'userId = ? AND archived = 0',
      whereArgs: [userId],
      orderBy: 'created_at ASC',
    );
    final out = <FinanceEntry>[];
    for (final row in rows) {
      out.add(await _financeEntryFromRow(row));
    }
    return out;
  }

  Future<Map<String, Object?>> _financeEntryToRow(FinanceEntry entry,
      {String userId = 'primary'}) async {
    final now = DateTime.now().toUtc().toIso8601String();
    return {
      'id': entry.id,
      'kind': entry.kind.name,
      'subtype': entry.subtype,
      'name': await CryptoService.encrypt(entry.name),
      'institution': entry.institution == null
          ? null
          : await CryptoService.encrypt(entry.institution!),
      'currency': entry.currency,
      'amount_cents': await CryptoService.encrypt(entry.amountCents.toString()),
      'initial_amount_cents': entry.initialAmountCents == null
          ? null
          : await CryptoService.encrypt(entry.initialAmountCents!.toString()),
      'notes': entry.notes == null ? null : await CryptoService.encrypt(entry.notes!),
      'loan_terms': entry.loan == null
          ? null
          : await CryptoService.encrypt(jsonEncode(entry.loan!.toJson())),
      'repayments': entry.repayments.isEmpty
          ? null
          : await CryptoService.encrypt(jsonEncode(
              [for (final r in entry.repayments) r.toJson()])),
      'archived': entry.archived ? 1 : 0,
      'userId': userId,
      'created_at': entry.createdAt.isEmpty ? now : entry.createdAt,
      'updated_at': entry.updatedAt.isEmpty ? now : entry.updatedAt,
    };
  }

  Future<FinanceEntry> _financeEntryFromRow(Map<String, Object?> row) async {
    Future<String?> decOpt(Object? v) async {
      if (v == null) return null;
      try {
        return await CryptoService.decrypt('$v');
      } catch (_) {
        return '$v';
      }
    }

    Future<int> decCents(Object? v) async {
      if (v == null) return 0;
      final raw = '$v';
      try {
        return int.parse(await CryptoService.decrypt(raw));
      } on CryptoException {
        return await _legacyAmountToCents(raw);
      } catch (_) {
        return int.tryParse(raw) ?? await _legacyAmountToCents(raw);
      }
    }

    final kindName = '${row['kind'] ?? 'account'}';
    LoanTerms? loan;
    final rawLoan = await decOpt(row['loan_terms']);
    if (rawLoan != null) {
      try {
        loan = LoanTerms.fromJson(jsonDecode(rawLoan));
      } on FormatException {
        loan = null;
      }
    }
    var repayments = const <Repayment>[];
    final rawRepayments = await decOpt(row['repayments']);
    if (rawRepayments != null) {
      try {
        repayments = Repayment.listFrom(jsonDecode(rawRepayments));
      } on FormatException {
        repayments = const [];
      }
    }
    return FinanceEntry(
      repayments: repayments,
      loan: loan,
      id: (row['id'] as String?) ?? '',
      kind: FinanceEntryKind.values.firstWhere(
        (k) => k.name == kindName,
        orElse: () => FinanceEntryKind.account,
      ),
      subtype: (row['subtype'] as String?) ?? 'other',
      name: await decOpt(row['name']) ?? 'Sans nom',
      institution: await decOpt(row['institution']),
      currency: (row['currency'] as String?) ?? 'EUR',
      amountCents: await decCents(row['amount_cents']),
      initialAmountCents: row['initial_amount_cents'] == null
          ? null
          : await decCents(row['initial_amount_cents']),
      notes: await decOpt(row['notes']),
      archived: ((row['archived'] as int?) ?? 0) == 1,
      createdAt: (row['created_at'] as String?) ?? '',
      updatedAt: (row['updated_at'] as String?) ?? '',
    );
  }

  Future<void> insertFinanceEntry(FinanceEntry entry, {String userId = 'primary'}) async {
    final db = await database;
    await db.insert('finance_entries', await _financeEntryToRow(entry, userId: userId),
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<bool> updateFinanceEntry(FinanceEntry entry, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'finance_entries',
      await _financeEntryToRow(entry, userId: userId),
      where: 'id = ? AND userId = ?',
      whereArgs: [entry.id, userId],
    );
    return count > 0;
  }

  /// Archive une entrée sans effacer son historique.
  Future<bool> archiveFinanceEntry(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'finance_entries',
      {'archived': 1, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

  Future<bool> restoreFinanceEntry(String id, {String userId = 'primary'}) async {
    final db = await database;
    final count = await db.update(
      'finance_entries',
      {'archived': 0, 'updated_at': DateTime.now().toUtc().toIso8601String()},
      where: 'id = ? AND userId = ?',
      whereArgs: [id, userId],
    );
    return count > 0;
  }

}

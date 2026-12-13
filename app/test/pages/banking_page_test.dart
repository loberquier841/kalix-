import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:kalix/models/account.dart';
import 'package:kalix/pages/accounts_page.dart';
import 'package:kalix/pages/banking_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/theme/tena_app_theme.dart';

class _MemoryKeyStore implements SecretKeyStore {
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    tempDir = await Directory.systemTemp.createTemp('tena_accounts_page_');
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = p.join(tempDir.path, 'accounts.db');
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(_MemoryKeyStore());
  });

  tearDown(() async {
    await DatabaseService.resetAndDeleteTestDatabase();
    DatabaseService.testDatabasePath = null;
    if (tempDir.existsSync()) {
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    }
  });

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1400, 1000);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildTenaTheme(),
          home: const BankingPage(),
        ),
      );
      await Future.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('affiche un état vide honnête quand aucun compte actif n’existe', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await AccountService.archive('default');
    });
    await pumpPage(tester);

    expect(find.text('Aucun compte'), findsOneWidget);
    expect(find.text('Créer un compte'), findsOneWidget);
    expect(
      find.textContaining('Aucune connexion bancaire automatique'),
      findsOneWidget,
    );
  });

  testWidgets('affiche les comptes réels et leur solde calculé', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 123456,
      );
      await AccountService.create(
        name: 'Livret A',
        type: AccountType.savings,
        initialBalanceCents: 500000,
        currency: 'EUR',
      );
    });

    await pumpPage(tester);

    expect(find.text('Compte courant'), findsOneWidget);
    expect(find.text('Livret A'), findsOneWidget);
    expect(find.textContaining('1\u202F234,56'), findsWidgets);
    expect(find.textContaining('5\u202F000,00'), findsWidgets);
    expect(find.text('Aucun compte'), findsNothing);
  });

  testWidgets('valide le formulaire de création de compte', (tester) async {
    await pumpPage(tester);

    await tester.tap(find.text('Nouveau compte'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    await tester.tap(find.text('Créer le compte'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 500));
    });
    await tester.pump();

    expect(find.text('Le nom est obligatoire.'), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future.delayed(const Duration(milliseconds: 300));
    });
    await tester.pump();
  });

  testWidgets('ouvre le détail du compte et ses opérations', (tester) async {
    await tester.runAsync(() async {
      await AccountService.create(
        name: 'Compte détail',
        type: AccountType.checking,
        initialBalanceCents: 20000,
      );
    });
    await pumpPage(tester);

    await tester.tap(find.text('Compte détail'));
    await tester.pump();
    await tester.runAsync(() async {
      await Future.delayed(const Duration(seconds: 1));
    });
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('OPÉRATIONS DU COMPTE'), findsOneWidget);
    expect(
      find.textContaining('Aucune opération rattachée à ce compte'),
      findsOneWidget,
    );
  });

  testWidgets('ouvre la gestion des comptes (modifier/archiver)', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await AccountService.create(
        name: 'Compte à gérer',
        type: AccountType.checking,
        initialBalanceCents: 10000,
      );
    });
    await pumpPage(tester);

    expect(find.byIcon(Icons.edit_note_outlined), findsOneWidget);
    await tester.runAsync(() async {
      await tester.tap(find.byTooltip('Gérer les comptes (modifier, archiver)'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await Future.delayed(const Duration(seconds: 1));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(AccountsPage), findsOneWidget);
    expect(find.text('Compte à gérer'), findsOneWidget);
    expect(find.byIcon(Icons.archive_outlined), findsWidgets);
  });
}

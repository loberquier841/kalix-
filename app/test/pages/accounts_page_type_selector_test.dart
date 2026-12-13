import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/pages/accounts_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../helpers/memory_key_store.dart';

/// Bug trouvé le 2026-12-13 : le sélecteur de type de compte convertissait
/// le libellé affiché (« Épargne ») via `AccountType.fromName`, qui
/// n'accepte que le nom technique de l'enum (`savings`) — toutes les options
/// retombaient donc silencieusement sur `AccountType.checking`, quel que
/// soit le choix réel de l'utilisateur. Corrigé en utilisant directement la
/// valeur de l'enum comme valeur du menu déroulant.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir =
        Directory.systemTemp.createTempSync('kalix_account_type_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    DatabaseService.testDatabasePath = p.join(tempDir.path, 'test.db');
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    await DatabaseService.resetAndDeleteTestDatabase();
  });

  testWidgets(
      'créer un compte avec le type "Épargne" l’enregistre bien comme Épargne, pas Compte courant',
      (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(const MaterialApp(home: AccountsPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Nouveau compte'), findsOneWidget);

    await tester.runAsync(() async {
      await tester.enterText(
          find.widgetWithText(TextField, 'Nom du compte'), 'Mon Livret');
      await tester.tap(find.widgetWithText(
          DropdownButtonFormField<AccountType>, 'Type de compte'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.text('Épargne').last);
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 200));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() async {
      await tester.tap(find.text('Créer'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    late List<Account> accounts;
    await tester.runAsync(() async {
      accounts = await AccountService.getAccounts(userId: AppScope.activeUserId);
    });
    final created = accounts.where((a) => a.name == 'Mon Livret');
    expect(created, hasLength(1));
    expect(created.first.type, AccountType.savings);
  });
}

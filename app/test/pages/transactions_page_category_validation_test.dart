import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/category.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/transactions_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Le dialogue complet « Nouvelle transaction / Modifier la transaction »
/// (`_TransactionDialog`, seul chemin pour modifier une transaction
/// existante) ignorait entièrement les règles de validation d'une catégorie
/// (montant maximum, note obligatoire...) : elles n'étaient appliquées que
/// dans la feuille de saisie rapide. Corrigé le 2026-12-15.
// Attend l'état voulu plutôt qu'un délai fixe : les lectures chiffrées de la
// base prennent un temps variable quand toute la suite tourne en parallèle.
Future<void> _pumpUntil(WidgetTester tester, bool Function() ready) async {
  for (var i = 0; i < 100 && !ready(); i++) {
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir =
        Directory.systemTemp.createTempSync('kalix_tx_category_validation_');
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
      'le dialogue complet refuse un montant au-dessus du plafond de la catégorie',
      (tester) async {
    // Écran assez haut pour que le menu construise toutes les catégories :
    // ses éléments hors champ n'existent pas dans l'arbre.
    tester.view.physicalSize = const Size(1200, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final now = DateTime.now();

    await tester.runAsync(() async {
      await AccountService.create(
        name: 'Compte courant',
        type: AccountType.checking,
        initialBalanceCents: 0,
      );
      await DatabaseService.instance.insertCategory(
        Category(
          id: 'cat_plafonnee',
          name: 'Loisirs plafonnés',
          validationRules: const CategoryValidationRules(maxAmountCents: 5000),
          userId: AppScope.activeUserId,
          createdAt: now,
          updatedAt: now,
        ),
        userId: AppScope.activeUserId,
      );

    });

    await tester.pumpWidget(const MaterialApp(home: TransactionsPage()));
    await _pumpUntil(tester, () => find.byIcon(Icons.add).evaluate().isNotEmpty);
    await tester.tap(find.byIcon(Icons.add));

    final dropdown =
        find.widgetWithText(DropdownButtonFormField<Category>, 'Catégorie');
    await _pumpUntil(
        tester,
        () =>
            dropdown.evaluate().isNotEmpty &&
            tester
                    .widget<DropdownButton<Category>>(find.descendant(
                        of: dropdown,
                        matching: find.byType(DropdownButton<Category>)))
                    .items
                    ?.any((item) => item.value?.name == 'Loisirs plafonnés') ==
                true);

    await tester.enterText(find.widgetWithText(TextFormField, 'Montant'), '100');
    await tester.pump();

    await tester.ensureVisible(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(dropdown);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Loisirs plafonnés').last);
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(
      of: find.byType(AlertDialog),
      matching: find.text('Ajouter'),
    ));
    await _pumpUntil(
        tester, () => find.textContaining('Montant maximum').evaluate().isNotEmpty);

    // Le dialogue reste ouvert : l'enregistrement a été refusé.
    expect(find.text('Nouvelle transaction'), findsOneWidget);
    expect(find.textContaining('Montant maximum'), findsOneWidget);

    late List<Transaction> all;
    await tester.runAsync(() async {
      all = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
    });
    expect(all, isEmpty);
  });
}

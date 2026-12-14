import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/import_csv_page.dart';
import 'package:kalix/pages/import_history_page.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Catalogue KALIX-F04401–04450 : `bank_imports` restait toujours vide avant
/// le 2026-12-14 (rien n'écrivait dedans). Vérifie qu'un import CSV
/// réel apparaît maintenant dans l'historique, et que l'annuler supprime
/// bien la transaction créée (sans toucher à une donnée saisie à la main).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir = Directory.systemTemp.createTempSync('kalix_import_hist_');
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

  Future<void> importOneRow(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: ImportCsvPage()));
    await tester.pump();

    await tester.enterText(
      find.byType(TextField).first,
      'date;label;amount\n15/01/2026;Courses;-4550',
    );
    await tester.tap(find.text('Analyser'));
    await tester.pump();
    await Future.delayed(const Duration(milliseconds: 300));
    await tester.pump();

    await tester.tap(find.text('Valider l\'importation'));
    await tester.pump();
    await Future.delayed(const Duration(milliseconds: 200));
    await tester.pump();

    await tester.tap(find.text('Importer'));
    await tester.pump();
    await Future.delayed(const Duration(milliseconds: 300));
    await tester.pump();
  }

  testWidgets('un import réel apparaît dans l’historique', (tester) async {
    await tester.runAsync(() async {
      await importOneRow(tester);
      await tester.pumpWidget(const MaterialApp(home: ImportHistoryPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Collé manuellement'), findsOneWidget);
    expect(find.textContaining('1 importée(s)'), findsOneWidget);
  });

  testWidgets('annuler un import supprime la transaction créée',
      (tester) async {
    await tester.runAsync(() async {
      await importOneRow(tester);
      await tester.pumpWidget(const MaterialApp(home: ImportHistoryPage()));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    await tester.runAsync(() async {
      await tester.tap(find.text('Annuler'));
      await tester.pump();
    });
    await tester.pump();

    await tester.runAsync(() async {
      await tester.tap(find.text('Annuler l\'import'));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    late List<Transaction> remaining;
    await tester.runAsync(() async {
      remaining = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
    });
    expect(remaining, isEmpty);
    expect(find.text('Annulé'), findsOneWidget);
  });
}

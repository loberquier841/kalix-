import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/main.dart';
import 'package:kalix/state/period_state.dart';
import 'package:kalix/theme/tena_app_theme.dart';
import 'package:kalix/theme/tena_theme.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/preferences_page.dart';
import 'package:kalix/pages/budget_page.dart';
import 'package:kalix/pages/transactions_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Accueil, transactions, budget et préférences : texte doublé sans
/// débordement, contraste suffisant en clair et en sombre, boutons nommés.
void main() {
  late Directory dir;

  Future<void> loadRoboto() async {
    final root = Platform.environment['FLUTTER_ROOT'];
    final loader = FontLoader('Roboto');
    for (final name in ['Roboto-Regular.ttf', 'Roboto-Medium.ttf', 'Roboto-Bold.ttf']) {
      final file = File('$root/bin/cache/artifacts/material_fonts/$name');
      if (file.existsSync()) {
        loader.addFont(file.readAsBytes().then((b) => ByteData.sublistView(b)));
      }
    }
    await loader.load();
  }

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    await loadRoboto();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    useMemoryKeyStore();
    dir = Directory.systemTemp.createTempSync('kalix_phone_');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
    SharedPreferences.setMockInitialValues({});
    AppScope.resetForTest();
    await AppScope.init();
    DatabaseService.testDatabasePath = p.join(dir.path, 'test.db');
    await DatabaseService.resetAndDeleteTestDatabase();
    final account = await AccountService.create(
        name: 'Compte courant Crédit Agricole',
        type: AccountType.checking,
        initialBalanceCents: 1234567);
    await DatabaseService.instance.insertTransaction(
      Transaction(
        id: 'long',
        amountCents: 1234567,
        category: 'Alimentation',
        description: 'CB SUPERMARCHE AVEC UN LIBELLE BANCAIRE TRES LONG 16/12',
        date: DateTime.now(),
        type: TransactionType.expense,
        accountId: account.id,
      ),
      userId: AppScope.activeUserId,
    );
  });

  Future<List<String>> overflowsOf(
    WidgetTester tester,
    Widget page, {
    Future<void> Function()? then,
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final found = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.toString();
      if (text.contains('overflowed')) {
        final where = RegExp(r'[\w/]+\.dart:\d+')
                .allMatches(text)
                .map((m) => m.group(0))
                .take(3)
                .join(' ');
        found.add('${details.exceptionAsString().split('\n').first} @ $where');
      }
    };
    Future<void> settle() async {
      for (var i = 0; i < 60; i++) {
        await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    try {
      await tester.pumpWidget(MaterialApp(
          theme: theme,
          builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(textScale)),
              child: child!),
          home: Scaffold(body: page)));
      await settle();
      if (then != null) {
        await then();
        await settle();
      }
    } finally {
      FlutterError.onError = previous;
    }
    return found.toSet().toList();
  }

  final pages = <String, Widget Function()>{
    'transactions': () => const TransactionsPage(),
    'budget': () => BudgetPage(month: DateTime(DateTime.now().year, DateTime.now().month)),
    'préférences': () => const PreferencesPage(),
  };

  final main4 = <String, Widget Function()>{
    'accueil': () => DashboardPage(period: PeriodState(), onNavigate: (_) {}),
    'transactions': pages['transactions']!,
    'budget': pages['budget']!,
    'préférences': pages['préférences']!,
  };

  for (final entry in main4.entries) {
    testWidgets('${entry.key} : texte deux fois plus grand sans débordement',
        (tester) async {
      expect(await overflowsOf(tester, entry.value(), textScale: 2), isEmpty);
    });

    for (final light in [true, false]) {
      testWidgets(
          '${entry.key} : contraste et boutons nommés (${light ? 'clair' : 'sombre'})',
          (tester) async {
        final semantics = tester.ensureSemantics();
        TenaColors.light = light;
        addTearDown(() => TenaColors.light = false);
        await overflowsOf(tester, entry.value(),
            theme: light ? buildTenaLightTheme() : buildTenaDarkTheme());
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        semantics.dispose();
      });
    }
  }

}

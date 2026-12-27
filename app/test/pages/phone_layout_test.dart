import 'package:kalix/pages/coins_page.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/account.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/pages/bank_provider_page.dart';
import 'package:kalix/pages/banking_page.dart';
import 'package:kalix/pages/category_rules_page.dart';
import 'package:kalix/pages/cloud_account_page.dart';
import 'package:kalix/pages/documents_page.dart';
import 'package:kalix/pages/forecast_page.dart';
import 'package:kalix/pages/health_center_page.dart';
import 'package:kalix/pages/import_csv_page.dart';
import 'package:kalix/pages/import_history_page.dart';
import 'package:kalix/pages/patrimoine_page.dart';
import 'package:kalix/pages/paywall_page.dart';
import 'package:kalix/pages/preferences_page.dart';
import 'package:kalix/pages/profile_page.dart';
import 'package:kalix/pages/recurring_page.dart';
import 'package:kalix/pages/reports_page.dart';
import 'package:kalix/pages/statistics_page.dart';
import 'package:kalix/pages/wallet_page.dart';
import 'package:kalix/pages/accounts_page.dart';
import 'package:kalix/pages/backups_page.dart';
import 'package:kalix/pages/budget_page.dart';
import 'package:kalix/pages/categories_page.dart';
import 'package:kalix/pages/goals_page.dart';
import 'package:kalix/pages/family_page.dart';
import 'package:kalix/pages/friends_page.dart';
import 'package:kalix/pages/comparator_page.dart';
import 'package:kalix/pages/pro_page.dart';
import 'package:kalix/pages/trips_page.dart';
import 'package:kalix/pages/help_page.dart';
import 'package:kalix/pages/notifications_page.dart';
import 'package:kalix/pages/settings_page.dart';
import 'package:kalix/pages/transactions_page.dart';
import 'package:kalix/pages/wifi_transfer_page.dart';
import 'package:kalix/services/account_service.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart' hide Transaction;

import '../helpers/memory_key_store.dart';

/// Les écrans principaux et le formulaire de transaction doivent tenir sur un
/// téléphone Android courant (360 points de large) sans déborder. La police
/// Roboto réelle est chargée : la police de test par défaut fausse les largeurs.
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
  }) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final found = <String>[];
    final previous = FlutterError.onError;
    FlutterError.onError = (details) {
      final text = details.toString();
      if (text.contains('overflowed')) {
        final where = RegExp(r'lib/pages/\S+').firstMatch(text)?.group(0) ??
            text.substring(0, text.length.clamp(0, 1200));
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
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: page)));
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
    'comptes': () => const AccountsPage(),
    'réglages': () => const SettingsPage(),
    'sauvegardes': () => const BackupsPage(),
    'transfert Wi-Fi': () => const WifiTransferPage(),
    'notifications': () => const NotificationsPage(),
    'catégories': () => const CategoriesPage(),
    'objectifs': () => const GoalsPage(),
    'fournisseur bancaire': () => const BankProviderPage(),
    'banque': () => const BankingPage(),
    'règles': () => const CategoryRulesPage(),
    'compte KALIX': () => const CloudAccountPage(),
    'documents': () => const DocumentsPage(),
    'prévisions': () => const ForecastPage(),
    'centre de santé': () => const HealthCenterPage(),
    'import': () => const ImportCsvPage(),
    'historique des imports': () => const ImportHistoryPage(),
    'patrimoine': () => const PatrimoinePage(),
    'offre': () => const PaywallPage(),
    'préférences': () => const PreferencesPage(),
    'profil': () => const ProfilePage(),
    'récurrences': () => const RecurringPage(),
    'rapports': () => const ReportsPage(),
    'statistiques': () => const StatisticsPage(),
    'portefeuille': () => const WalletPage(),
    'entre amis': () => const FriendsPage(),
    'pro': () => const ProPage(),
    'voyage': () => const TripsPage(),
    'comparateur': () => const ComparatorPage(),
    'famille': () => const FamilyPage(),
    'crypto': () => const CoinsPage(),
    'aide': () => const HelpPage(),
    'confidentialité': () => const LegalPage(slug: 'confidentialite'),
  };

  for (final entry in pages.entries) {
    testWidgets('${entry.key} tient sur 360 points de large', (tester) async {
      expect(await overflowsOf(tester, entry.value()), isEmpty);
    });
  }

  testWidgets('le formulaire de transaction tient sur 360 points de large',
      (tester) async {
    final found = await overflowsOf(tester, const TransactionsPage(), then: () async {
      final add = find.text('Ajouter');
      expect(add, findsOneWidget);
      await tester.tap(add);
    });
    expect(found, isEmpty);
  });
}

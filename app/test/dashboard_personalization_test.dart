import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/main.dart' show DashboardPage;
import 'package:kalix/models/user_profile.dart';
import 'package:kalix/services/app_scope.dart';
import 'package:kalix/services/database_service.dart';
import 'package:kalix/services/user_profile_service.dart';
import 'package:kalix/state/period_state.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'helpers/memory_key_store.dart';

/// Vérifie que les cartes choisies au questionnaire de démarrage
/// (`UserProfile.dashboard['visibleCards']`) sont bien appliquées au tableau
/// de bord. Avant ce correctif, ces réponses étaient enregistrées mais
/// jamais relues : le tableau de bord affichait toujours les mêmes cartes.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    useMemoryKeyStore();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final tempDir =
        Directory.systemTemp.createTempSync('kalix_dashboard_personalization_');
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

  Future<void> _saveProfile(Set<String> visibleCards) async {
    final now = DateTime.now().toUtc().toIso8601String();
    await UserProfileService.saveProfile(UserProfile(
      createdAt: now,
      updatedAt: now,
      completedAt: now,
      answers: const {
        'priorities': ['understand-money'],
      },
      dashboard: {'visibleCards': visibleCards.toList(), 'compact': false},
    ));
  }

  testWidgets(
      'sans profil enregistré, toutes les cartes restent affichées (comportement par défaut)',
      (tester) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
        home: DashboardPage(period: PeriodState(), onNavigate: (_) {}),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Revenus et dépenses'), findsOneWidget);
  });

  testWidgets(
      'avec "spending" retiré au questionnaire, le graphique de dépenses disparaît',
      (tester) async {
    await tester.runAsync(() async {
      await _saveProfile({'goals', 'recent-transactions', 'alerts', 'forecast'});
      await tester.pumpWidget(MaterialApp(
        home: DashboardPage(period: PeriodState(), onNavigate: (_) {}),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Revenus et dépenses'), findsNothing);
  });

  testWidgets(
      '"forecast" choisi au questionnaire affiche la carte Prévisions (KALIX-F07651–07700)',
      (tester) async {
    await tester.runAsync(() async {
      await _saveProfile({'spending', 'goals', 'recent-transactions', 'alerts', 'forecast'});
      await tester.pumpWidget(MaterialApp(
        home: DashboardPage(period: PeriodState(), onNavigate: (_) {}),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Prévisions de fin de mois'), findsOneWidget);
  });

  testWidgets(
      '"forecast" retiré au questionnaire masque la carte Prévisions',
      (tester) async {
    await tester.runAsync(() async {
      await _saveProfile({'spending', 'goals', 'recent-transactions', 'alerts'});
      await tester.pumpWidget(MaterialApp(
        home: DashboardPage(period: PeriodState(), onNavigate: (_) {}),
      ));
      await tester.pump();
      await Future.delayed(const Duration(milliseconds: 300));
      await tester.pump();
    });
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Prévisions de fin de mois'), findsNothing);
  });
}

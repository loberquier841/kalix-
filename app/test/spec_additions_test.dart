import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/pages/onboarding_page.dart';
import 'package:kalix/services/appearance_service.dart';
import 'package:kalix/services/kalix_cloud_service.dart';
import 'package:kalix/services/usage_stats.dart';
import 'package:kalix/theme/tena_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('mot de passe : longueur, majuscule, minuscule et chiffre', () {
    KalixCloudService.checkPassword('Abcdefgh12');
    KalixCloudService.checkPassword('Éléphants9x');
    for (final weak in ['Abc12', 'abcdefgh12', 'ABCDEFGH12', 'Abcdefghij']) {
      expect(() => KalixCloudService.checkPassword(weak),
          throwsA(isA<CloudException>()),
          reason: weak);
    }
  });

  test('statistiques : rien sans accord, un envoi par jour avec', () async {
    final sent = <Map<String, dynamic>>[];
    final client = MockClient((r) async {
      sent.add(jsonDecode(r.body) as Map<String, dynamic>);
      return http.Response('{"ok":true}', 201);
    });
    await UsageStats.screen('Budget');
    await UsageStats.sendIfAllowed(client: client);
    expect(await UsageStats.counts(), isEmpty);
    expect(sent, isEmpty);

    await UsageStats.setAllowed(true);
    await UsageStats.screen('Budget');
    await UsageStats.screen('Budget');
    final day = DateTime(2026, 12, 27);
    await UsageStats.sendIfAllowed(client: client, now: day);
    expect(sent.single['counts']['ecran:Budget'], 2);
    await UsageStats.screen('Accueil');
    await UsageStats.sendIfAllowed(client: client, now: day);
    expect(sent.length, 1);
  });

  test('seconde couleur et graphiques retenus', () async {
    final a = AppearanceService.instance;
    await a.load();
    expect(a.chart, 'pie');
    await a.setAccent2(0xFF3B82F6);
    await a.setChart('bars');
    await a.load();
    expect(a.chart, 'bars');
    expect(TenaColors.accent2?.toARGB32(), 0xFF3B82F6);
    await a.setAccent2(null);
    expect(TenaColors.accent2, isNull);
  });

  test('l usage choisi oriente les modules proposés', () {
    expect(OnboardingPage.modulesFor('personal'),
        isNot(containsAll(['Pro', 'Famille'])));
    expect(OnboardingPage.modulesFor('pro'), contains('Pro'));
    expect(OnboardingPage.modulesFor('family'), contains('Famille'));
  });
}

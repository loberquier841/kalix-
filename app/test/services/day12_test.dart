import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/pages/comparator_page.dart';
import 'package:kalix/services/appearance_service.dart';
import 'package:kalix/services/error_log.dart';
import 'package:kalix/services/exchange_rate.dart';
import 'package:kalix/services/price_search.dart';
import 'package:kalix/widgets/budget_modes.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> price(num value, int store, String city) => {
      'price': value,
      'currency': 'EUR',
      'date': '2026-12-0$store',
      'location': {
        'id': store,
        'osm_name': 'Magasin $store',
        'osm_address_city': city
      },
    };

final fake = MockClient((request) async => http.Response(
    jsonEncode(request.url.host.startsWith('search')
        ? {
            'hits': [
              {'code': '123', 'product_name': 'Pâte', 'brands': ['xx:Test']}
            ]
          }
        : {
            'items': [
              price(3.5, 1, 'Lyon'),
              price(2.9, 2, 'Sceaux'),
              price(1.0, 2, 'Sceaux'),
            ]
          }),
    200,
    headers: {'content-type': 'application/json; charset=utf-8'}));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('prix triés, un par magasin, filtrables par ville', () async {
    final offers = await PriceSearch(client: fake).prices('123');
    expect(offers.map((o) => o.cents), [290, 350]);
    expect(offers.first.store, 'Magasin 2');
    expect(PriceSearch.inCity(offers, 'lyon').single.cents, 350);
  });

  testWidgets('chercher puis voir deux prix avec source et date', (t) async {
    await t.pumpWidget(MaterialApp(
        home: ComparatorPage(search: PriceSearch(client: fake))));
    await t.enterText(find.byType(TextField).first, 'pâte');
    await t.tap(find.byTooltip('Chercher'));
    await t.pumpAndSettle();
    await t.tap(find.text('Pâte'));
    await t.pumpAndSettle();
    expect(find.textContaining('relevé le'), findsNWidgets(2));
    expect(find.textContaining('Open Prices'), findsWidgets);
  });

  test('taux : en ligne, puis dernier connu signalé hors ligne', () async {
    SharedPreferences.setMockInitialValues({});
    final ok = MockClient((_) async => http.Response(
        '{"date":"2026-12-24","rates":{"EUR":0.9}}', 200));
    final ko = MockClient((_) async => throw Exception('hors ligne'));
    expect(await ExchangeRate.toEuro('USD', client: ko), isNull);
    expect((await ExchangeRate.toEuro('USD', client: ok))!.stale, isFalse);
    final last = (await ExchangeRate.toEuro('USD', client: ko))!;
    expect((last.toEur, last.stale), (0.9, true));
  });

  test('journal d’erreurs : type et pile, ni message ni chemin', () {
    final text = ErrorLog.entry(
        StateError('solde 1234 de Camille'),
        StackTrace.fromString('#0 f (file:///Users/camille/x/lib/a.dart:1:2)'),
        DateTime.utc(2026));
    expect(text, contains('StateError'));
    expect(text, contains('a.dart:1:2'));
    expect(text, isNot(contains('1234')));
    expect(text.toLowerCase(), isNot(contains('camille')));
  });

  test('le mode de budget est gardé', () async {
    SharedPreferences.setMockInitialValues({});
    final a = AppearanceService.instance;
    await a.load();
    expect(a.budgetMode, 'detail');
    await a.setBudgetMode('envelopes');
    await a.load();
    expect(a.budgetMode, 'envelopes');
    expect(budgetCap(0, {'a': 10, 'b': 5}), 15);
    expect(budgetCap(40, {'a': 10}), 40);
    await a.setBudgetMode('detail');
  });

  test('distance à vol d’oiseau et tri', () {
    final date = DateTime(2026);
    final offers = [
      PriceOffer(100, 'Marseille', '', date, lat: 43.2965, lon: 5.3698),
      PriceOffer(200, 'Sans position', '', date),
      PriceOffer(300, 'Lyon', '', date, lat: 45.758, lon: 4.835),
    ];
    const paris = (48.8566, 2.3522);
    expect(offers[2].kmFrom(paris), closeTo(392, 5));
    expect(PriceSearch.byDistance(offers, paris).map((o) => o.store),
        ['Lyon', 'Marseille', 'Sans position']);
  });
}

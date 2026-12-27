import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Taux vers l'euro publié par la Banque centrale européenne (service
/// Frankfurter). Hors ligne, le dernier taux connu est rendu et signalé.
typedef Rate = ({double toEur, DateTime date, bool stale});

class ExchangeRate {
  static const currencies = [
    'EUR', 'USD', 'GBP', 'CHF', 'JPY', 'CAD', 'AUD', 'CNY', 'SEK', 'NOK',
    'DKK', 'PLN', 'CZK', 'TRY', 'THB',
  ];

  static Future<Rate?> toEuro(String currency, {http.Client? client}) async {
    if (currency == 'EUR') {
      return (toEur: 1.0, date: DateTime.now(), stale: false);
    }
    final prefs = await SharedPreferences.getInstance();
    final key = 'kalix_rate_$currency';
    final c = client ?? http.Client();
    try {
      final r = await c
          .get(Uri.https('api.frankfurter.dev', '/v1/latest',
              {'base': currency, 'symbols': 'EUR'}))
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(r.body) as Map<String, dynamic>;
      final value = ((json['rates'] as Map)['EUR'] as num).toDouble();
      final date = DateTime.parse(json['date'] as String);
      await prefs.setString(key, '$value|${date.toIso8601String()}');
      return (toEur: value, date: date, stale: false);
    } catch (_) {
      final known = prefs.getString(key)?.split('|');
      if (known == null) return null;
      return (
        toEur: double.parse(known[0]),
        date: DateTime.parse(known[1]),
        stale: true
      );
    } finally {
      if (client == null) c.close();
    }
  }
}

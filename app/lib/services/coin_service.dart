/// Suivi de cryptomonnaies : quantités notées par la personne, cours en euros
/// mis à jour tout seuls (CoinGecko). KALIX n'achète, ne vend et ne détient
/// rien, et ne demande jamais de clé de portefeuille.
library;

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';
import 'crypto_service.dart';

class Coin {
  /// Identifiant CoinGecko (« bitcoin »).
  final String id;
  final String name, symbol;
  final double quantity;

  /// Somme payée au total ; 0 si inconnue.
  final int costCents;
  const Coin(this.id, this.name, this.symbol, this.quantity,
      {this.costCents = 0});

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'symbol': symbol,
        'quantity': quantity,
        'costCents': costCents,
      };

  factory Coin.fromJson(Map<String, dynamic> j) => Coin(j['id'] as String,
      j['name'] as String, j['symbol'] as String, (j['quantity'] as num).toDouble(),
      costCents: (j['costCents'] as num?)?.toInt() ?? 0);
}

class CoinPrice {
  final double eur, change24h;
  final DateTime at;
  const CoinPrice(this.eur, this.change24h, this.at);
}

class CoinService {
  static String _key(String userId) => 'kalix_coins_$userId';
  static const _priceKey = 'kalix_coin_prices';
  static const _host = 'api.coingecko.com';

  static Future<List<Coin>> load({String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId ?? AppScope.activeUserId));
    if (raw == null) return [];
    return [
      for (final j in jsonDecode(await CryptoService.decrypt(raw)) as List)
        Coin.fromJson(j as Map<String, dynamic>)
    ];
  }

  static Future<void> save(List<Coin> coins, {String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key(userId ?? AppScope.activeUserId),
        await CryptoService.encrypt(
            jsonEncode([for (final c in coins) c.toJson()])));
  }

  static Future<Object?> _get(Uri uri, http.Client? client) async {
    final c = client ?? http.Client();
    try {
      final r = await c.get(uri).timeout(const Duration(seconds: 12));
      return r.statusCode == 200 ? jsonDecode(utf8.decode(r.bodyBytes)) : null;
    } catch (_) {
      return null;
    } finally {
      if (client == null) c.close();
    }
  }

  /// `null` : service injoignable.
  static Future<List<Coin>?> search(String query,
      {http.Client? client}) async {
    final json =
        await _get(Uri.https(_host, '/api/v3/search', {'query': query}), client);
    if (json is! Map) return null;
    return [
      for (final c in (json['coins'] as List? ?? const []).take(20))
        Coin(c['id'] as String, c['name'] as String,
            (c['symbol'] as String).toUpperCase(), 0)
    ];
  }

  static Future<Map<String, CoinPrice>> cached() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_priceKey);
    if (raw == null) return {};
    return {
      for (final e in (jsonDecode(raw) as Map<String, dynamic>).entries)
        e.key: CoinPrice(
            (e.value['eur'] as num).toDouble(),
            (e.value['change'] as num).toDouble(),
            DateTime.parse(e.value['at'] as String))
    };
  }

  /// Cours à jour, sinon les derniers connus (avec leur date).
  static Future<Map<String, CoinPrice>> prices(Iterable<String> ids,
      {http.Client? client, DateTime? now}) async {
    final known = await cached();
    if (ids.isEmpty) return known;
    final json = await _get(
        Uri.https(_host, '/api/v3/simple/price', {
          'ids': ids.join(','),
          'vs_currencies': 'eur',
          'include_24hr_change': 'true',
        }),
        client);
    if (json is! Map) return known;
    final at = now ?? DateTime.now();
    for (final e in json.entries) {
      final v = e.value;
      if (v is Map && v['eur'] is num) {
        known[e.key as String] = CoinPrice((v['eur'] as num).toDouble(),
            (v['eur_24h_change'] as num?)?.toDouble() ?? 0, at);
      }
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _priceKey,
        jsonEncode({
          for (final e in known.entries)
            e.key: {
              'eur': e.value.eur,
              'change': e.value.change24h,
              'at': e.value.at.toIso8601String(),
            }
        }));
    return known;
  }

  static int valueCents(List<Coin> coins, Map<String, CoinPrice> prices) =>
      coins.fold(
          0,
          (sum, c) =>
              sum + (c.quantity * (prices[c.id]?.eur ?? 0) * 100).round());
}

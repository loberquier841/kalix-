/// Recherche de prix dans deux bases ouvertes et gratuites : Open Food Facts
/// (le produit) et Open Prices (les prix relevés par des contributeurs).
///
/// Seuls le texte cherché ou le code-barres partent sur le réseau. La
/// couverture est partielle et dépend des relevés.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:http/http.dart' as http;

typedef Product = ({String code, String name, String brand, String quantity});

class PriceOffer {
  final int cents;
  final String store;
  final String city;
  final DateTime date;
  final bool promo;
  final double? lat, lon;
  const PriceOffer(this.cents, this.store, this.city, this.date,
      {this.promo = false, this.lat, this.lon});

  /// Distance à vol d'oiseau, en kilomètres.
  double? kmFrom((double, double)? from) {
    if (from == null || lat == null || lon == null) return null;
    const rad = math.pi / 180;
    final dLat = (lat! - from.$1) * rad, dLon = (lon! - from.$2) * rad;
    final a = math.pow(math.sin(dLat / 2), 2) +
        math.cos(from.$1 * rad) *
            math.cos(lat! * rad) *
            math.pow(math.sin(dLon / 2), 2);
    return 12742 * math.asin(math.sqrt(a));
  }

  Uri? get map => lat == null || lon == null
      ? null
      : Uri.https('www.openstreetmap.org', '/', {'mlat': '$lat', 'mlon': '$lon'})
          .replace(fragment: 'map=17/$lat/$lon');
}

class PriceSearchException implements Exception {
  final String message;
  const PriceSearchException(this.message);
  @override
  String toString() => message;
}

class PriceSearch {
  final http.Client _client;
  PriceSearch({http.Client? client}) : _client = client ?? http.Client();

  Future<Map<String, dynamic>> _get(Uri uri) async {
    try {
      final r = await _client.get(uri).timeout(const Duration(seconds: 15));
      if (r.statusCode != 200) {
        throw const PriceSearchException(
            'La base de prix ne répond pas pour le moment.');
      }
      return jsonDecode(utf8.decode(r.bodyBytes)) as Map<String, dynamic>;
    } on PriceSearchException {
      rethrow;
    } catch (_) {
      throw const PriceSearchException(
          'Recherche impossible : vérifie ta connexion Internet.');
    }
  }

  /// Un code-barres tapé tel quel évite la recherche par nom.
  Future<List<Product>> products(String query) async {
    final text = query.trim();
    if (text.isEmpty) return const [];
    if (RegExp(r'^\d{8,14}$').hasMatch(text)) {
      return [(code: text, name: 'Code $text', brand: '', quantity: '')];
    }
    final json = await _get(Uri.https('search.openfoodfacts.org', '/search', {
      'q': text,
      'page_size': '15',
      'fields': 'code,product_name,brands,quantity',
    }));
    String join(Object? v) => v is List ? v.join(', ') : '${v ?? ''}';
    return [
      for (final hit in (json['hits'] as List? ?? const []))
        if (hit is Map && hit['code'] != null && hit['product_name'] != null)
          (
            code: '${hit['code']}',
            name: join(hit['product_name']),
            brand: join(hit['brands']).replaceAll('xx:', ''),
            quantity: join(hit['quantity']),
          )
    ];
  }

  /// Prix en euros, du moins cher au plus cher ; un seul (le plus récent) par
  /// magasin.
  Future<List<PriceOffer>> prices(String code) async {
    final json = await _get(Uri.https('prices.openfoodfacts.org',
        '/api/v1/prices', {
      'product_code': code,
      'currency': 'EUR',
      'size': '100',
      'order_by': '-date',
    }));
    return parsePrices(json);
  }

  static List<PriceOffer> parsePrices(Map<String, dynamic> json) {
    final seen = <String>{};
    final out = <PriceOffer>[];
    for (final item in (json['items'] as List? ?? const [])) {
      if (item is! Map) continue;
      final price = item['price'];
      final date = DateTime.tryParse('${item['date']}');
      final location = item['location'];
      if (price is! num || date == null || location is! Map) continue;
      if (item['currency'] != 'EUR') continue;
      final store =
          '${location['osm_name'] ?? location['website_url'] ?? ''}'.trim();
      if (store.isEmpty) continue;
      if (!seen.add('${location['id'] ?? store}')) continue;
      out.add(PriceOffer((price * 100).round(), store,
          '${location['osm_address_city'] ?? ''}', date,
          promo: item['price_is_discounted'] == true,
          lat: (location['osm_lat'] as num?)?.toDouble(),
          lon: (location['osm_lon'] as num?)?.toDouble()));
    }
    return out..sort((a, b) => a.cents.compareTo(b.cents));
  }

  /// Position d'une adresse ou d'une ville, par le géocodeur public français.
  Future<(double, double)?> locate(String address) async {
    if (address.trim().length < 3) return null;
    final json = await _get(Uri.https('data.geopf.fr', '/geocodage/search',
        {'q': address.trim(), 'limit': '1'}));
    final features = json['features'] as List? ?? const [];
    if (features.isEmpty) return null;
    final c = features.first['geometry']['coordinates'] as List;
    return ((c[1] as num).toDouble(), (c[0] as num).toDouble());
  }

  /// Les plus proches d'abord ; les magasins sans position à la fin.
  static List<PriceOffer> byDistance(
          List<PriceOffer> offers, (double, double) from) =>
      [...offers]..sort((a, b) => (a.kmFrom(from) ?? double.infinity)
          .compareTo(b.kmFrom(from) ?? double.infinity));

  static List<PriceOffer> inCity(List<PriceOffer> offers, String city) {
    final c = city.trim().toLowerCase();
    return c.isEmpty
        ? offers
        : [for (final o in offers) if (o.city.toLowerCase().contains(c)) o];
  }
}

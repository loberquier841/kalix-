/// Service de devises et conversions financières locales pour KALIX.
///
/// Aucun appel réseau n'est effectué de manière silencieuse :
/// - Les montants sont manipulés en centimes entiers ;
/// - Les taux de conversion sont horodatés et configurables ;
/// - En l'absence de taux de change entre deux devises, les opérations ne sont
///   jamais sommées aveuglément : elles sont isolées par devise.
library;

import 'package:flutter/foundation.dart';

@immutable
class ExchangeRate {
  final String baseCurrency;
  final String targetCurrency;
  final double rate; // base * rate = target
  final DateTime updatedAt;
  final String source;

  const ExchangeRate({
    required this.baseCurrency,
    required this.targetCurrency,
    required this.rate,
    required this.updatedAt,
    this.source = 'local_table',
  });
}

class CurrencyService {
  CurrencyService._();
  static final CurrencyService instance = CurrencyService._();

  /// Taux de référence indicatifs locaux (sans connexion requise).
  final Map<String, double> _eurRates = {
    'EUR': 1.0,
    'USD': 1.08,
    'GBP': 0.85,
    'CHF': 0.96,
    'CAD': 1.48,
    'JPY': 165.0,
  };

  /// Convertit [amountCents] depuis [fromCurrency] vers [toCurrency].
  ///
  /// Retourne `null` si aucune conversion fiable n'est disponible, pour
  /// empêcher une addition erronée de deux monnaies distinctes.
  int? convertCents({
    required int amountCents,
    required String fromCurrency,
    required String toCurrency,
  }) {
    final from = fromCurrency.toUpperCase().trim();
    final to = toCurrency.toUpperCase().trim();

    if (from == to) return amountCents;

    final rateFrom = _eurRates[from];
    final rateTo = _eurRates[to];

    if (rateFrom == null || rateTo == null) return null;

    // Calcul : (amount / rateFrom) * rateTo
    final inEur = amountCents / rateFrom;
    final converted = (inEur * rateTo).round();
    return converted;
  }

  /// Groupe une liste de montants par devise pour éviter les additions aveugles.
  Map<String, int> aggregateByCurrency(Iterable<({String currency, int amountCents})> items) {
    final map = <String, int>{};
    for (final item in items) {
      final c = item.currency.toUpperCase().trim();
      map[c] = (map[c] ?? 0) + item.amountCents;
    }
    return map;
  }

  /// Liste des devises courantes prises en charge.
  List<String> get supportedCurrencies => _eurRates.keys.toList();
}

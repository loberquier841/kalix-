/// Fournisseur de données bancaires : Bridge, et lui seul (DEC-045).
///
/// Aucun secret n'est stocké ici : ils restent sur le serveur KALIX.
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'bank_provider.dart';
import 'bank_types.dart';
import 'bridge_bank_provider.dart';

/// Entrée déclarative d'un fournisseur supporté.
@immutable
class BankProviderEntry {
  final String id;
  final String displayName;
  final Set<String> supportedCountries;
  final Set<String> supportedFeatures;
  final bool requiresConnectorUrl;

  const BankProviderEntry({
    required this.id,
    required this.displayName,
    this.supportedCountries = const {'FR'},
    this.supportedFeatures = const {'balances', 'transactions', 'details'},
    this.requiresConnectorUrl = true,
  });
}

/// Le seul fournisseur de KALIX.
final List<BankProviderEntry> availableBankProviders = [
  BankProviderEntry(
    id: BankProviderId.bridge,
    displayName: 'Bridge',
    supportedCountries: const {'FR'},
    supportedFeatures: const {'balances', 'transactions', 'details'},
  ),
];

/// Renvoie l'entrée déclarative d'un fournisseur.
///
/// Lève [UnknownBankProviderException] si l'identifiant n'est pas déclaré :
/// aucun fournisseur implicite n'est inventé.
BankProviderEntry findProviderEntry(String id) {
  for (final entry in availableBankProviders) {
    if (entry.id == id) return entry;
  }
  throw UnknownBankProviderException(id);
}

/// Exception levée pour un fournisseur inconnu.
class UnknownBankProviderException implements Exception {
  final String providerId;
  const UnknownBankProviderException(this.providerId);
  @override
  String toString() => 'Fournisseur bancaire inconnu : $providerId';
}

/// Construit le fournisseur Bridge ; tout autre identifiant est refusé.
Future<BankProvider> buildProvider({
  required String providerId,
  required http.Client client,
  required String baseUrl,
  Duration timeout = const Duration(seconds: 20),
}) async {
  findProviderEntry(providerId);
  return BridgeBankProvider(client: client, baseUrl: baseUrl, timeout: timeout);
}

/// Informations de configuration d'un fournisseur sélectionnées par l'utilisateur.
///
/// Seule l'URL du connecteur distant est persistée (pas de secret).
@immutable
class BankProviderConfig {
  final String providerId;
  final String baseUrl;

  const BankProviderConfig({
    required this.providerId,
    required this.baseUrl,
  });

  bool get isValid =>
      providerId.isNotEmpty && baseUrl.isNotEmpty && Uri.tryParse(baseUrl) != null;

  Map<String, dynamic> toJson() => {
        'providerId': providerId,
        'baseUrl': baseUrl,
      };

  factory BankProviderConfig.fromJson(Map<String, dynamic> json) =>
      BankProviderConfig(
        providerId: '${json['providerId'] ?? ''}',
        baseUrl: '${json['baseUrl'] ?? ''}',
      );
}

/// Stockage des préférences de fournisseur (non secrètes).
class BankProviderSettings {
  static const String _configKey = 'kalix.bank.provider_config';

  final SharedPreferences _prefs;

  BankProviderSettings(this._prefs);

  BankProviderConfig? get config {
    final raw = _prefs.getString(_configKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      return BankProviderConfig.fromJson(
        jsonDecode(raw) as Map<String, dynamic>,
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> save(BankProviderConfig config) async {
    if (!config.isValid) {
      throw const BankProviderException(
        'INVALID_PROVIDER_CONFIG',
        'Configuration de fournisseur invalide.',
      );
    }
    await _prefs.setString(_configKey, jsonEncode(config.toJson()));
  }

  Future<void> clear() async => _prefs.remove(_configKey);
}

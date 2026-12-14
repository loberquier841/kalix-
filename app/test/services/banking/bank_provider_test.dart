import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:kalix/services/banking/bank_provider.dart';
import 'package:kalix/services/banking/bank_provider_registry.dart';
import 'package:kalix/services/banking/bank_types.dart';

void main() {
  group('BankProviderRegistry', () {
    test('liste les fournisseurs déclarés', () {
      expect(availableBankProviders.isNotEmpty, isTrue);
      expect(availableBankProviders.any((e) => e.id == 'gocardless'), isTrue);
    });

    test('trouve un fournisseur connu', () {
      final entry = findProviderEntry('gocardless');
      expect(entry.id, 'gocardless');
      expect(entry.displayName, 'GoCardless');
    });

    test('lance une exception pour un fournisseur inconnu', () {
      expect(() => findProviderEntry('inconnu'), throwsA(isA<UnknownBankProviderException>()));
    });
  });

  group('BankProvider.buildProvider', () {
    test('construit un connecteur GoCardless depuis une URL valide', () async {
      final provider = await buildProvider(
        providerId: 'gocardless',
        client: http.Client(),
        baseUrl: 'https://bank.example.com',
      );
      expect(provider.providerId, 'gocardless');
      expect(provider.displayName, 'GoCardless');
    });

    test('rejette une URL invalide', () async {
      expect(
        () async =>
            await buildProvider(
              providerId: 'gocardless',
              client: http.Client(),
              baseUrl: 'not-a-url',
            ),
        throwsA(isA<BankConnectorException>()),
      );
    });

    test('construit un connecteur Powens depuis une URL valide (DEC-035)', () async {
      final provider = await buildProvider(
        providerId: 'powens',
        client: http.Client(),
        baseUrl: 'https://bank.example.com',
      );
      expect(provider.providerId, 'powens');
      expect(provider.displayName, 'Powens');
    });

    test('construit un connecteur Bridge depuis une URL valide (DEC-037, fournisseur de référence)',
        () async {
      final provider = await buildProvider(
        providerId: 'bridge',
        client: http.Client(),
        baseUrl: 'https://bank.example.com',
      );
      expect(provider.providerId, 'bridge');
      expect(provider.displayName, 'Bridge');
    });

    test('lance UnsupportedError pour un fournisseur non implémenté', () async {
      expect(
        () async =>
            await buildProvider(
              providerId: 'enable_banking',
              client: http.Client(),
              baseUrl: 'https://bank.example.com',
            ),
        throwsA(isA<UnsupportedError>()),
      );
    });
  });
}

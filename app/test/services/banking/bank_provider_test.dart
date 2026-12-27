import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import 'package:kalix/services/banking/bank_provider.dart';
import 'package:kalix/services/banking/bank_provider_registry.dart';
import 'package:kalix/services/banking/bank_types.dart';

void main() {
  group('BankProviderRegistry', () {
    test('liste les fournisseurs déclarés', () {
      expect(availableBankProviders.isNotEmpty, isTrue);
      expect(availableBankProviders.single.id, 'bridge');
    });

    test('trouve un fournisseur connu', () {
      final entry = findProviderEntry('bridge');
      expect(entry.id, 'bridge');
      expect(entry.displayName, 'Bridge');
    });

    test('lance une exception pour un fournisseur inconnu', () {
      expect(() => findProviderEntry('inconnu'), throwsA(isA<UnknownBankProviderException>()));
    });
  });

  group('BankProvider.buildProvider', () {
    test('construit un fournisseur Bridge depuis une URL valide', () async {
      final provider = await buildProvider(
        providerId: 'bridge',
        client: http.Client(),
        baseUrl: 'https://bank.example.com',
      );
      expect(provider.providerId, 'bridge');
      expect(provider.displayName, 'Bridge');
    });

    test('rejette une URL invalide', () async {
      expect(
        () async =>
            await buildProvider(
              providerId: 'bridge',
              client: http.Client(),
              baseUrl: 'not-a-url',
            ),
        throwsA(isA<BankConnectorException>()),
      );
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

    test('refuse tout autre fournisseur', () async {
      expect(
        () async =>
            await buildProvider(
              providerId: 'powens',
              client: http.Client(),
              baseUrl: 'https://bank.example.com',
            ),
        throwsA(isA<UnknownBankProviderException>()),
      );
    });
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kalix/models/wallet_card.dart';
import 'package:kalix/services/wallet_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('WalletService', () {
    final service = WalletService.instance;

    test('enregistre et liste une carte de fidélité', () async {
      final now = DateTime.now();
      final card = WalletCard(
        id: 'card_1',
        title: 'Carte E.Leclerc',
        merchant: 'E.Leclerc',
        kind: WalletCardKind.loyalty,
        identifier: '0421234567890',
        barcodeFormat: 'EAN13',
        createdAt: now,
        updatedAt: now,
      );

      await service.saveCard(card);
      final list = await service.getCards();
      expect(list.length, 1);
      expect(list.first.merchant, 'E.Leclerc');
      expect(list.first.identifier, '0421234567890');
    });

    test('bascule le statut favori', () async {
      final now = DateTime.now();
      final card = WalletCard(
        id: 'card_fav',
        title: 'Carte Fnac',
        merchant: 'Fnac',
        kind: WalletCardKind.loyalty,
        identifier: 'FNAC987654',
        createdAt: now,
        updatedAt: now,
        isFavorite: false,
      );

      await service.saveCard(card);
      await service.toggleFavorite('card_fav');
      final list = await service.getCards();
      expect(list.first.isFavorite, isTrue);
    });

    test('supprime une carte', () async {
      final now = DateTime.now();
      final card = WalletCard(
        id: 'card_del',
        title: 'Abonnement Métro',
        kind: WalletCardKind.transport,
        identifier: 'NAVIGO_123',
        createdAt: now,
        updatedAt: now,
      );

      await service.saveCard(card);
      await service.deleteCard('card_del');
      final list = await service.getCards();
      expect(list.isEmpty, isTrue);
    });
  });
}

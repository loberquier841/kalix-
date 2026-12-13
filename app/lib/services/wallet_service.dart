/// Service de persistance et de gestion du portefeuille KALIX.
///
/// Fonctionne 100% hors ligne et en local-first.
/// Les cartes de fidélité et moyens de paiement y sont gérés de manière sécurisée.
library;

import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/wallet_card.dart';
import 'app_scope.dart';

class WalletService {
  WalletService._();
  static final WalletService instance = WalletService._();

  static const String _storageKey = 'kalix_wallet_cards_';

  String _key(String userId) => '$_storageKey$userId';

  Future<List<WalletCard>> getCards({String? userId}) async {
    userId ??= AppScope.activeUserId;
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getStringList(_key(userId)) ?? [];
    final cards = <WalletCard>[];
    for (final str in raw) {
      try {
        cards.add(WalletCard.fromJson(jsonDecode(str) as Map<String, dynamic>));
      } catch (_) {}
    }
    // Favoris d'abord, puis plus récentes
    cards.sort((a, b) {
      if (a.isFavorite != b.isFavorite) {
        return a.isFavorite ? -1 : 1;
      }
      return b.updatedAt.compareTo(a.updatedAt);
    });
    return cards;
  }

  Future<void> saveCard(WalletCard card, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final cards = await getCards(userId: userId);
    final index = cards.indexWhere((c) => c.id == card.id);
    if (index >= 0) {
      cards[index] = card.copyWith(updatedAt: DateTime.now());
    } else {
      cards.add(card);
    }
    await _persist(cards, userId: userId);
  }

  Future<void> deleteCard(String id, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final cards = await getCards(userId: userId);
    cards.removeWhere((c) => c.id == id);
    await _persist(cards, userId: userId);
  }

  Future<void> toggleFavorite(String id, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final cards = await getCards(userId: userId);
    final index = cards.indexWhere((c) => c.id == id);
    if (index >= 0) {
      cards[index] = cards[index].copyWith(
        isFavorite: !cards[index].isFavorite,
        updatedAt: DateTime.now(),
      );
      await _persist(cards, userId: userId);
    }
  }

  Future<void> _persist(List<WalletCard> cards, {required String userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final serialized = cards.map((c) => jsonEncode(c.toJson())).toList();
    await prefs.setStringList(_key(userId), serialized);
  }
}

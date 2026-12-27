import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/transaction.dart';
import 'app_scope.dart';
import 'crypto_service.dart';

/// Budget d'un voyage. Une dépense en fait partie quand une de ses étiquettes
/// reprend le nom du voyage.
class Trip {
  final String name;
  final int budgetCents;
  final DateTime end;
  /// Devise du voyage ; le budget reste enregistré en euros, au taux connu.
  final String currency;
  const Trip(this.name, this.budgetCents, this.end, {this.currency = 'EUR'});

  int spent(List<Transaction> transactions) {
    final tag = name.trim().toLowerCase();
    return transactions
        .where((t) =>
            !t.isDeleted &&
            t.type == TransactionType.expense &&
            t.tags.any((x) => x.trim().toLowerCase() == tag))
        .fold(0, (s, t) => s + t.amountCents.abs());
  }

  /// Ce qui reste par jour jusqu'à la fin, jour du retour compris.
  int perDay(List<Transaction> transactions, DateTime now) {
    final days = DateTime.utc(end.year, end.month, end.day)
            .difference(DateTime.utc(now.year, now.month, now.day))
            .inDays +
        1;
    final left = budgetCents - spent(transactions);
    return days <= 0 || left <= 0 ? 0 : left ~/ days;
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'budgetCents': budgetCents,
        'end': end.toIso8601String(),
        'currency': currency,
      };

  factory Trip.fromJson(Map<String, dynamic> j) => Trip(j['name'] as String,
      (j['budgetCents'] as num).toInt(), DateTime.parse(j['end'] as String),
      currency: j['currency'] as String? ?? 'EUR');
}

class TripsService {
  static String _key(String userId) => 'kalix_trips_$userId';

  static Future<List<Trip>> load({String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId ?? AppScope.activeUserId));
    if (raw == null) return [];
    final list = jsonDecode(await CryptoService.decrypt(raw)) as List;
    return [for (final j in list) Trip.fromJson(j as Map<String, dynamic>)];
  }

  static Future<void> save(List<Trip> trips, {String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key(userId ?? AppScope.activeUserId),
        await CryptoService.encrypt(
            jsonEncode([for (final t in trips) t.toJson()])));
  }
}

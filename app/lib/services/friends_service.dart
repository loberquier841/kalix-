import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';
import 'crypto_service.dart';

/// Dépenses partagées entre proches. KALIX suit seulement qui doit quoi : il
/// ne transfère jamais d'argent.
class SharedExpense {
  final String id;
  final String label;
  final int amountCents;
  final String paidBy;
  final List<String> participants;
  final DateTime date;

  /// Jour à partir duquel rappeler que les comptes ne sont pas soldés.
  final DateTime? remindOn;

  const SharedExpense({
    required this.id,
    required this.label,
    required this.amountCents,
    required this.paidBy,
    required this.participants,
    required this.date,
    this.remindOn,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'amountCents': amountCents,
        'paidBy': paidBy,
        'participants': participants,
        'date': date.toIso8601String(),
        'remindOn': remindOn?.toIso8601String(),
      };

  factory SharedExpense.fromJson(Map<String, dynamic> j) => SharedExpense(
        id: j['id'] as String,
        label: j['label'] as String,
        amountCents: (j['amountCents'] as num).toInt(),
        paidBy: j['paidBy'] as String,
        participants: (j['participants'] as List).cast<String>(),
        date: DateTime.parse(j['date'] as String),
        remindOn: DateTime.tryParse('${j['remindOn']}'),
      );
}

typedef Transfer = ({String from, String to, int cents});

/// Qui doit combien à qui, en aussi peu de paiements que possible. Les
/// centimes qui ne se divisent pas vont aux premiers participants.
List<Transfer> settleUp(List<SharedExpense> expenses) {
  final balance = <String, int>{};
  for (final e in expenses) {
    if (e.participants.isEmpty) continue;
    final share = e.amountCents ~/ e.participants.length;
    var rest = e.amountCents - share * e.participants.length;
    balance[e.paidBy] = (balance[e.paidBy] ?? 0) + e.amountCents;
    for (final p in e.participants) {
      balance[p] = (balance[p] ?? 0) - share - (rest > 0 ? 1 : 0);
      if (rest > 0) rest--;
    }
  }
  final out = <Transfer>[];
  while (true) {
    String? debtor, creditor;
    for (final entry in balance.entries) {
      if (entry.value < 0 &&
          (debtor == null || entry.value < balance[debtor]!)) {
        debtor = entry.key;
      }
      if (entry.value > 0 &&
          (creditor == null || entry.value > balance[creditor]!)) {
        creditor = entry.key;
      }
    }
    if (debtor == null || creditor == null) return out;
    final owed = -balance[debtor]!, due = balance[creditor]!;
    final cents = owed < due ? owed : due;
    balance[debtor] = balance[debtor]! + cents;
    balance[creditor] = balance[creditor]! - cents;
    out.add((from: debtor, to: creditor, cents: cents));
  }
}

/// Liste chiffrée, propre à chaque profil.
class FriendsService {
  static String _key(String userId) => 'kalix_friends_$userId';

  static Future<List<SharedExpense>> load({String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key(userId ?? AppScope.activeUserId));
    if (raw == null) return [];
    final list = jsonDecode(await CryptoService.decrypt(raw)) as List;
    return [
      for (final j in list) SharedExpense.fromJson(j as Map<String, dynamic>)
    ];
  }

  static Future<void> save(List<SharedExpense> expenses,
      {String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
        _key(userId ?? AppScope.activeUserId),
        await CryptoService.encrypt(
            jsonEncode([for (final e in expenses) e.toJson()])));
  }
}

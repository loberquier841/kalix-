/// Journal des synchronisations : quand, avec quel appareil, combien.
library;

import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';

class SyncJournalEntry {
  const SyncJournalEntry({
    required this.at,
    required this.deviceName,
    required this.platform,
    required this.sent,
    required this.received,
    required this.changed,
    this.conflicts = 0,
  });

  final DateTime at;
  final String deviceName;
  final String platform;
  final Map<String, int> sent;
  final Map<String, int> received;
  final int changed;
  final int conflicts;

  static const _labels = {
    'transactions': 'transactions',
    'accounts': 'comptes',
    'budgets': 'budgets',
    'goals': 'objectifs',
    'periodBudgets': 'plafonds',
    'categories': 'catégories',
    'recurring': 'récurrences',
    'purged': 'suppressions définitives',
  };

  static String describe(Map<String, int> counts) => counts.isEmpty
      ? 'rien'
      : counts.entries.map((e) => '${e.value} ${_labels[e.key] ?? e.key}').join(', ');

  Map<String, dynamic> toJson() => {
        'at': at.toIso8601String(),
        'deviceName': deviceName,
        'platform': platform,
        'sent': sent,
        'received': received,
        'changed': changed,
        'conflicts': conflicts,
      };

  factory SyncJournalEntry.fromJson(Map<String, dynamic> j) => SyncJournalEntry(
        at: DateTime.parse(j['at'] as String),
        deviceName: j['deviceName'] as String,
        platform: j['platform'] as String,
        sent: Map<String, int>.from(j['sent'] as Map),
        received: Map<String, int>.from(j['received'] as Map),
        changed: j['changed'] as int,
        conflicts: j['conflicts'] as int? ?? 0,
      );
}

class SyncJournal {
  SyncJournal._();

  static const int maxEntries = 100;

  static String _key(String? userId) =>
      'kalix_sync_journal_${userId ?? AppScope.activeUserId}';

  static Future<void> add(SyncJournalEntry entry, {String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final list = prefs.getStringList(_key(userId)) ?? [];
    await prefs.setStringList(_key(userId),
        [jsonEncode(entry.toJson()), ...list].take(maxEntries).toList());
  }

  /// De la plus récente à la plus ancienne ; une ligne illisible est ignorée.
  static Future<List<SyncJournalEntry>> entries({String? userId}) async {
    final prefs = await SharedPreferences.getInstance();
    final out = <SyncJournalEntry>[];
    for (final line in prefs.getStringList(_key(userId)) ?? const <String>[]) {
      try {
        out.add(SyncJournalEntry.fromJson(jsonDecode(line) as Map<String, dynamic>));
      } catch (_) {}
    }
    return out;
  }
}

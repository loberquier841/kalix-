import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'crypto_service.dart';
import 'notification_service.dart';

enum UnlockMethod {
  pin('PIN'),
  biometric('Biométrie'),
  backupCode('Code de secours');

  const UnlockMethod(this.label);
  final String label;
}

class UnlockEntry {
  const UnlockEntry(this.at, this.method, this.success);
  final DateTime at;
  final UnlockMethod method;
  final bool success;
}

/// Journal local et chiffré des tentatives de déverrouillage. Rien ne quitte
/// l'appareil. Commun à tous les profils : c'est l'appareil qu'on protège.
class UnlockLogService {
  UnlockLogService._();

  static const _key = 'kalix_unlock_log';
  static const _maxEntries = 100;
  static const alertThreshold = 3;
  static const alertWindow = Duration(minutes: 2);

  // Les écritures sont mises en file : deux tentatives rapprochées ne doivent
  // pas s'écraser.
  static Future<void> _queue = Future.value();

  /// Du plus récent au plus ancien.
  static Future<List<UnlockEntry>> entries() async {
    final raw = (await SharedPreferences.getInstance()).getString(_key);
    if (raw == null) return [];
    try {
      final list = jsonDecode(await CryptoService.decrypt(raw)) as List;
      return [
        for (final e in list)
          UnlockEntry(
            DateTime.parse(e['at'] as String),
            UnlockMethod.values.byName(e['method'] as String),
            e['ok'] as bool,
          ),
      ];
    } catch (_) {
      return [];
    }
  }

  /// Ne lève jamais : un journal en panne ne doit pas empêcher d'entrer.
  static Future<void> record(UnlockMethod method,
      {required bool success, DateTime? now}) {
    return _queue = _queue.then((_) async {
      try {
        final at = now ?? DateTime.now();
        final all = [UnlockEntry(at, method, success), ...await entries()]
            .take(_maxEntries)
            .toList();
        await (await SharedPreferences.getInstance()).setString(
          _key,
          await CryptoService.encrypt(jsonEncode([
            for (final e in all)
              {
                'at': e.at.toIso8601String(),
                'method': e.method.name,
                'ok': e.success,
              },
          ])),
        );
        if (!success) await _alertIfUnusual(all, at);
      } catch (_) {}
    });
  }

  static Future<void> _alertIfUnusual(
      List<UnlockEntry> all, DateTime now) async {
    // Échecs consécutifs (hors biométrie, qu'on annule souvent volontairement).
    final recent = all
        .where((e) => e.method != UnlockMethod.biometric)
        .takeWhile(
            (e) => !e.success && now.difference(e.at) <= alertWindow)
        .toList();
    if (recent.length < alertThreshold) return;
    await NotificationService.pushNew([
      BudgetNotification(
        // Une alerte par tranche de dix minutes, pas une par essai.
        id: 'securite_echecs_${now.millisecondsSinceEpoch ~/ 600000}',
        title: 'Tentatives de déverrouillage répétées',
        message:
            '${recent.length} codes incorrects en moins de ${alertWindow.inMinutes} minutes. '
            'Si ce n’est pas toi, change ton PIN.',
        severity: NotificationSeverity.critical,
        createdAt: now,
        pageIndex: NotificationService.pageNotifications,
      ),
    ]);
  }
}

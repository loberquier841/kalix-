import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform_info.dart';
import 'cloud_server_settings.dart';

/// Statistiques d'usage, coupées tant que la personne ne les active pas : le
/// nom des écrans ouverts et leur nombre, rien d'autre. Un envoi par jour au
/// plus, sans compte ni identifiant.
class UsageStats {
  UsageStats._();

  static const _kAllowed = 'kalix.usage.allowed';
  static const _kCounts = 'kalix.usage.counts';
  static const _kSent = 'kalix.usage.sent';

  static Future<bool> get allowed async =>
      (await SharedPreferences.getInstance()).getBool(_kAllowed) ?? false;

  static Future<void> setAllowed(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kAllowed, value);
    if (!value) await p.remove(_kCounts);
  }

  static Future<Map<String, int>> counts() async {
    final raw = (await SharedPreferences.getInstance()).getString(_kCounts);
    if (raw == null) return {};
    return (jsonDecode(raw) as Map<String, dynamic>).cast<String, int>();
  }

  static Future<void> screen(String title) async {
    if (!await allowed) return;
    final all = await counts();
    final key = 'ecran:$title';
    final n = (all[key] ?? 0) + 1;
    all[key] = n > 1000 ? 1000 : n;
    await (await SharedPreferences.getInstance())
        .setString(_kCounts, jsonEncode(all));
  }

  static Future<void> sendIfAllowed({http.Client? client, DateTime? now}) async {
    if (!await allowed) return;
    final p = await SharedPreferences.getInstance();
    final day = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    if (p.getString(_kSent) == day) return;
    final all = await counts();
    if (all.isEmpty) return;
    final platform = PlatformInfo.isWeb
        ? 'web'
        : PlatformInfo.isAndroid
            ? 'android'
            : PlatformInfo.isIOS
                ? 'ios'
                : PlatformInfo.isMacOS
                    ? 'mac'
                    : 'bureau';
    final url = CloudServerSettings.resolvedUrl(
        PlatformInfo.isWeb ? Uri.base.origin : '');
    final c = client ?? http.Client();
    try {
      final response = await c
          .post(Uri.parse('$url/api/usage'),
              headers: const {'content-type': 'application/json'},
              body: jsonEncode({
                'counts': {
                  ...Map.fromEntries(all.entries.take(59)),
                  'plateforme:$platform': 1,
                }
              }))
          .timeout(const Duration(seconds: 10));
      if (response.statusCode == 201) {
        await p.setString(_kSent, day);
        await p.remove(_kCounts);
      }
    } catch (_) {
      // Hors ligne : les compteurs partiront une autre fois.
    } finally {
      if (client == null) c.close();
    }
  }
}

import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Recherche d'une version plus récente, uniquement quand la personne le
/// demande. Rien n'est téléchargé ni installé.
class UpdateCheck {
  UpdateCheck._();

  static final Uri latest = Uri.parse(
      'https://api.github.com/repos/loberquier841/kalix-/releases/latest');

  /// Phrase à afficher.
  static Future<String> run(String current, {http.Client? client}) async {
    final c = client ?? http.Client();
    try {
      final r = await c.get(latest, headers: const {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'KALIX',
      }).timeout(const Duration(seconds: 15));
      if (r.statusCode == 404) return 'Aucune version n’est encore publiée.';
      if (r.statusCode != 200) return 'Vérification impossible pour le moment.';
      final tag = (jsonDecode(r.body) as Map)['tag_name'];
      if (tag is! String || !RegExp(r'^v?\d+(\.\d+)*').hasMatch(tag)) {
        return 'Vérification impossible pour le moment.';
      }
      return isNewer(tag, current)
          ? 'La version ${tag.replaceFirst('v', '')} est disponible.'
          : 'KALIX est à jour.';
    } catch (_) {
      return 'Pas de connexion : vérification impossible.';
    } finally {
      if (client == null) c.close();
    }
  }

  static const _dayKey = 'kalix_update_checked';

  /// Une fois par jour, sans rien demander : la version plus récente, sinon null.
  static Future<String?> daily(String current,
      {http.Client? client, DateTime? now}) async {
    final prefs = await SharedPreferences.getInstance();
    final today = (now ?? DateTime.now()).toIso8601String().substring(0, 10);
    if (prefs.getString(_dayKey) == today) return null;
    final answer = await run(current, client: client);
    const start = 'La version ', end = ' est disponible.';
    final found = answer.startsWith(start) && answer.endsWith(end);
    // Hors ligne : nouvel essai à la prochaine ouverture.
    if (found || answer == 'KALIX est à jour.') {
      await prefs.setString(_dayKey, today);
    }
    return found
        ? answer.substring(start.length, answer.length - end.length)
        : null;
  }

  static final Uri releases =
      Uri.parse('https://github.com/loberquier841/kalix-/releases/latest');

  static bool isNewer(String remote, String current) {
    List<int> parts(String v) => v
        .replaceFirst('v', '')
        .split(RegExp(r'[+\-]'))
        .first
        .split('.')
        .map((p) => int.tryParse(p) ?? 0)
        .toList();
    final a = parts(remote), b = parts(current);
    for (var i = 0; i < a.length || i < b.length; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }
}

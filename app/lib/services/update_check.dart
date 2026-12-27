import 'dart:convert';

import 'package:http/http.dart' as http;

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

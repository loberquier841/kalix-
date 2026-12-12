import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform_info.dart';

/// Adresse du serveur KALIX Web (comptes chiffrés de bout en bout).
///
/// Sur le web, l'app et l'API partagent la même origine (`Uri.base.origin`) :
/// aucune adresse à retenir. Sur Mac/Linux/Windows, l'app n'a pas d'origine
/// web : sans ceci, le compte KALIX était injoignable sur ces plateformes
/// (c'est ce qui permet de retrouver le même compte entre portable et PC).
class CloudServerSettings {
  static const String _key = 'kalix.cloud.server_url';

  /// Adresse par défaut du serveur KALIX Web officiel.
  static const String defaultUrl = 'https://kalix-app.loberquier.workers.dev';

  static String? _cached;

  /// À appeler une fois au démarrage, avant tout accès à [resolvedUrl].
  static Future<void> load() async {
    if (PlatformInfo.isWeb) return;
    final prefs = await SharedPreferences.getInstance();
    _cached = prefs.getString(_key);
  }

  /// URL effective à utiliser pour joindre le compte KALIX.
  static String resolvedUrl(String webOrigin) {
    if (PlatformInfo.isWeb) return webOrigin;
    final custom = _cached;
    return (custom == null || custom.trim().isEmpty) ? defaultUrl : custom.trim();
  }

  static String? get customUrl => PlatformInfo.isWeb ? null : _cached;

  static String? validate(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null; // vide = valeur par défaut
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || !uri.isAbsolute || !uri.scheme.startsWith('http')) {
      return 'Adresse invalide (ex. https://kalix-app.loberquier.workers.dev).';
    }
    return null;
  }

  static Future<void> setCustomUrl(String? raw) async {
    final prefs = await SharedPreferences.getInstance();
    final trimmed = raw?.trim() ?? '';
    if (trimmed.isEmpty) {
      await prefs.remove(_key);
      _cached = null;
    } else {
      await prefs.setString(_key, trimmed);
      _cached = trimmed;
    }
  }
}

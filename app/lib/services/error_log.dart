import 'package:shared_preferences/shared_preferences.dart';

/// Journal technique gardé sur l'appareil. Rien n'est envoyé : la personne le
/// copie elle-même pour le support. Le message de l'erreur n'est pas gardé,
/// il pourrait contenir un montant ou un nom.
class ErrorLog {
  static const _key = 'kalix_error_log';
  static const max = 10;

  static String entry(Object error, StackTrace? stack, DateTime now) {
    final frames = (stack?.toString() ?? '')
        .split('\n')
        // Les chemins de la machine contiennent le nom de la personne.
        .map((l) => l.replaceAll(RegExp(r'(file://)?(/|[A-Z]:\\)[^ )]*[/\\]'), ''))
        .where((l) => l.trim().isNotEmpty)
        .take(8)
        .join('\n');
    return '${now.toUtc().toIso8601String()} ${error.runtimeType}\n$frames';
  }

  static Future<void> record(Object error, StackTrace? stack) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final list = [
        entry(error, stack, DateTime.now()),
        ...?prefs.getStringList(_key)
      ];
      await prefs.setStringList(_key, list.take(max).toList());
    } catch (_) {
      // Le journal ne doit jamais provoquer une autre erreur.
    }
  }

  static Future<String> report() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? const []).join('\n\n');
  }
}

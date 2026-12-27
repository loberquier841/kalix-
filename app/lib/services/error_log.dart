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

  static const _sendKey = 'kalix_error_send';
  static const _sentKey = 'kalix_error_sent';

  static Future<bool> get sendAllowed async =>
      (await SharedPreferences.getInstance()).getBool(_sendKey) ?? false;

  static Future<void> setSendAllowed(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_sendKey, value);

  /// Envoie la dernière erreur pas encore partie, sans compte ni adresse.
  static Future<void> sendIfAllowed(
      Future<void> Function(String text) send) async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_sendKey) ?? false)) return;
    final last = prefs.getStringList(_key)?.firstOrNull;
    if (last == null || last == prefs.getString(_sentKey)) return;
    await send('plantage ${last.length > 1900 ? last.substring(0, 1900) : last}');
    await prefs.setString(_sentKey, last);
  }

  static Future<String> report() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_key) ?? const []).join('\n\n');
  }
}

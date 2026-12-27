import 'package:shared_preferences/shared_preferences.dart';

import '../models/money.dart';

/// Widget Android « solde » : désactivé par défaut. Seul le total est écrit,
/// jamais un nom de compte ni un numéro.
class BalanceWidget {
  static const enabledKey = 'kalix_widget_show_balance';
  static const _valueKey = 'kalix_widget_balance';

  static Future<bool> get enabled async =>
      (await SharedPreferences.getInstance()).getBool(enabledKey) ?? false;

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(enabledKey, value);
    if (!value) await prefs.remove(_valueKey);
  }

  /// `null` : aucun compte, rien à afficher.
  static Future<void> update(int? cents) async {
    final prefs = await SharedPreferences.getInstance();
    if (cents == null || !(prefs.getBool(enabledKey) ?? false)) {
      await prefs.remove(_valueKey);
    } else {
      await prefs.setString(_valueKey,
          Money.fromCents(cents).format(symbol: true, group: true));
    }
  }
}

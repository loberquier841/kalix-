import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';

/// Préférence « masquer les montants », propre à chaque profil.
///
/// Ne concerne que l'affichage : les données, les exports et les sauvegardes ne
/// sont jamais masqués.
class PrivacyService extends ChangeNotifier {
  PrivacyService._();
  static final PrivacyService instance = PrivacyService._();

  static const hidden = '•••• €';
  static final _amount = RegExp(
      r'[+\-−]?\d(?:[\d \u00A0\u202F.,]*\d)?[ \u00A0\u202F]?[kM]?[ \u00A0\u202F]?€');

  bool _hideAmounts = false;
  bool _revealed = false;

  static const _autoLockKey = 'kalix_autolock_minutes';
  int _autoLockMinutes = 5;

  /// Délai d'inactivité avant verrouillage ; zéro = jamais.
  Duration get autoLock => Duration(minutes: _autoLockMinutes);

  Future<void> setAutoLockMinutes(int minutes) async {
    await (await SharedPreferences.getInstance())
        .setInt(_autoLockKey, minutes);
    _autoLockMinutes = minutes;
    notifyListeners();
  }

  bool get hideAmounts => _hideAmounts;
  bool get masked => _hideAmounts && !_revealed;

  /// Remplace les montants en euros d'un texte quand le masquage est actif.
  static String mask(String text) =>
      instance.masked ? text.replaceAll(_amount, hidden) : text;

  static String _key(String userId) => 'kalix_hide_amounts_$userId';

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    _hideAmounts = prefs.getBool(_key(AppScope.activeUserId)) ?? false;
    _revealed = false;
    _autoLockMinutes = prefs.getInt(_autoLockKey) ?? 5;
    notifyListeners();
  }

  Future<void> setHideAmounts(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_key(AppScope.activeUserId), value);
    _hideAmounts = value;
    _revealed = false;
    notifyListeners();
  }

  void toggleReveal() {
    _revealed = !_revealed;
    notifyListeners();
  }

  /// Au verrouillage : les montants redeviennent masqués.
  void conceal() => _revealed = false;
}

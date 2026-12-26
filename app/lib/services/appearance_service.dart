import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/date_text.dart';
import '../models/money.dart';
import '../theme/tena_theme.dart';

/// Préférences d'apparence/personnalisation (LOT 9.1/9.2) — local uniquement.
/// Aucune donnée transmise ; SharedPreferences (stockage local app).
class AppearanceService extends ChangeNotifier {
  AppearanceService._();
  static final AppearanceService instance = AppearanceService._();

  static const _kTheme = 'tena_appearance_theme_mode'; // system|light|dark
  static const _kTextScale = 'tena_appearance_text_scale'; // 0.9..1.3
  static const _kReduceMotion = 'tena_appearance_reduce_motion';
  static const _kDateFormat = 'tena_appearance_date_format'; // fr|iso
  static const _kCurrency = 'tena_appearance_currency'; // EUR|CHF|...

  static const _kAccent = 'tena_appearance_accent';
  static const _kSimple = 'tena_appearance_simple';
  static const _kSunday = 'tena_appearance_week_sunday';

  int? _accent;
  bool _simple = false;
  bool _sundayFirst = false;

  /// Couleur choisie ; absente, l'application garde son doré d'origine.
  int? get accent => _accent;

  /// Affichage épuré : les modules avancés quittent le menu, sans être bloqués.
  bool get simple => _simple;
  bool get sundayFirst => _sundayFirst;

  ThemeMode _themeMode = ThemeMode.dark; // défaut historique premium sombre
  double _textScale = 1.0;
  bool _reduceMotion = false;
  String _dateFormat = 'fr';
  String _currency = 'EUR';
  bool _loaded = false;

  ThemeMode get themeMode => _themeMode;
  double get textScale => _textScale;
  bool get reduceMotion => _reduceMotion;
  String get dateFormat => _dateFormat;
  String get currency => _currency;
  bool get loaded => _loaded;

  Future<void> load() async {
    final p = await SharedPreferences.getInstance();
    _themeMode = _parseMode(p.getString(_kTheme));
    _textScale = (p.getDouble(_kTextScale) ?? 1.0).clamp(0.85, 1.35);
    _reduceMotion = p.getBool(_kReduceMotion) ?? false;
    _dateFormat = p.getString(_kDateFormat) ?? 'fr';
    _currency = p.getString(_kCurrency) ?? 'EUR';
    _accent = p.getInt(_kAccent);
    _simple = p.getBool(_kSimple) ?? false;
    _sundayFirst = p.getBool(_kSunday) ?? false;
    _publish();
    _loaded = true;
    notifyListeners();
  }

  /// Recopie les choix lus par le code qui n'a pas accès au service.
  void _publish() {
    TenaColors.accent = _accent == null ? null : Color(_accent!);
    Money.symbol = switch (_currency) {
      'USD' => r'$',
      'GBP' => '£',
      'CHF' => 'CHF',
      _ => '€',
    };
    DateText.iso = _dateFormat == 'iso';
    DateText.sundayFirst = _sundayFirst;
  }

  Future<void> setAccent(int? value) async {
    _accent = value;
    _publish();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    if (value == null) {
      await p.remove(_kAccent);
    } else {
      await p.setInt(_kAccent, value);
    }
  }

  Future<void> setSimple(bool v) async {
    _simple = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kSimple, v);
  }

  Future<void> setSundayFirst(bool v) async {
    _sundayFirst = v;
    _publish();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kSunday, v);
  }

  ThemeMode _parseMode(String? v) {
    switch (v) {
      case 'light':
        return ThemeMode.light;
      case 'system':
        return ThemeMode.system;
      case 'dark':
      default:
        return ThemeMode.dark;
    }
  }

  String _modeToString(ThemeMode m) {
    switch (m) {
      case ThemeMode.light:
        return 'light';
      case ThemeMode.system:
        return 'system';
      case ThemeMode.dark:
        return 'dark';
    }
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    _themeMode = mode;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kTheme, _modeToString(mode));
  }

  Future<void> setTextScale(double v) async {
    _textScale = v.clamp(0.85, 1.35);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setDouble(_kTextScale, _textScale);
  }

  Future<void> setReduceMotion(bool v) async {
    _reduceMotion = v;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kReduceMotion, v);
  }

  Future<void> setDateFormat(String v) async {
    _dateFormat = v;
    _publish();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kDateFormat, v);
  }

  Future<void> setCurrency(String v) async {
    _currency = v;
    _publish();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kCurrency, v);
  }
}

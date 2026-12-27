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

  static const _kHidden = 'tena_appearance_hidden_modules';

  /// Modules qu'on peut retirer du menu. Leurs données restent intactes.
  /// Tout sauf l'accueil, les transactions, les réglages et la sécurité, qu'on
  /// ne peut pas perdre de vue.
  static const optionalModules = [
    'Budget',
    'Catégories',
    'Comptes',
    'Récurrences',
    'Objectifs',
    'Prévisions',
    'Patrimoine',
    'IA KALIX (analyse locale)',
    'Rapports',
    'Statistiques',
    'Documents',
    'Notifications',
    'Autopilot',
    'Portefeuille',
    'Ma banque',
    'Compte KALIX',
    'Sauvegardes',
    'Centre de Santé',
    'Comparateur',
    'Entre amis',
    'Voyage',
    'Pro',
    'Famille',
    'Crypto',
    'Mon profil',
  ];

  /// Modules que le mode « Simple » garde hors du menu.
  static const advancedModules = {
    'Prévisions', 'Patrimoine', 'Statistiques', 'Ma banque',
    'Portefeuille', 'Centre de Santé',
  };

  bool isShown(String module) =>
      !_hidden.contains(module) &&
      !(simple && advancedModules.contains(module));

  /// Applique un choix explicite : il l'emporte sur le mode « Simple ».
  Future<void> chooseModules(Set<String> shown) async {
    await setSimple(false);
    for (final module in optionalModules) {
      await setModuleShown(module, shown.contains(module));
    }
  }

  Set<String> _hidden = {};

  /// 'simple', 'detail' ou 'envelopes' : trois lectures des mêmes données.
  String budgetMode = 'detail';
  static const _kBudgetMode = 'tena_appearance_budget_mode';

  Future<void> setBudgetMode(String mode) async {
    budgetMode = mode;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kBudgetMode, mode);
  }
  bool isHidden(String module) => _hidden.contains(module);

  Future<void> setModuleShown(String module, bool shown) async {
    shown ? _hidden.remove(module) : _hidden.add(module);
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_kHidden, _hidden.toList());
  }

  static const _kBlocks = 'tena_appearance_home_order';

  /// Blocs de l'accueil, dans l'ordre d'origine, avec leur nom affiché.
  static const homeBlocks = <String, String>{
    'alerts': 'Alertes',
    'stats': 'Chiffres du mois',
    'spending': 'Graphique des dépenses',
    'forecast': 'Prévision',
    'activity': 'Objectifs et derniers mouvements',
    'assistant': 'Assistant',
  };

  List<String> _homeOrder = const [];

  /// Choix enregistré, complété par les blocs apparus depuis.
  List<String> get homeOrder => [
        ..._homeOrder.where(homeBlocks.containsKey),
        ...homeBlocks.keys.where((k) => !_homeOrder.contains(k)),
      ];

  /// Déplace le bloc de [from] vers sa position finale [to].
  Future<void> moveHomeBlock(int from, int to) async {
    final order = homeOrder;
    order.insert(to, order.removeAt(from));
    _homeOrder = order;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setStringList(_kBlocks, order);
  }

  int? _accent;
  int? _accent2;
  String _chart = 'pie';
  static const _kAccent2 = 'tena_appearance_accent2';
  static const _kChart = 'tena_appearance_chart';

  /// Seconde couleur, facultative (notes et courbes).
  int? get accent2 => _accent2;

  /// 'pie' ou 'bars' : forme des répartitions dans les statistiques.
  String get chart => _chart;

  Future<void> setAccent2(int? value) async {
    _accent2 = value;
    _publish();
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    value == null ? await p.remove(_kAccent2) : await p.setInt(_kAccent2, value);
  }

  Future<void> setChart(String value) async {
    _chart = value;
    notifyListeners();
    final p = await SharedPreferences.getInstance();
    await p.setString(_kChart, value);
  }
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
    final mode = p.getString(_kBudgetMode);
    budgetMode =
        const ['simple', 'envelopes'].contains(mode) ? mode! : 'detail';
    _themeMode = _parseMode(p.getString(_kTheme));
    _textScale = (p.getDouble(_kTextScale) ?? 1.0).clamp(0.85, 1.35);
    _reduceMotion = p.getBool(_kReduceMotion) ?? false;
    _dateFormat = p.getString(_kDateFormat) ?? 'fr';
    _currency = p.getString(_kCurrency) ?? 'EUR';
    _accent = p.getInt(_kAccent);
    _accent2 = p.getInt(_kAccent2);
    _chart = p.getString(_kChart) == 'bars' ? 'bars' : 'pie';
    _simple = p.getBool(_kSimple) ?? false;
    _homeOrder = p.getStringList(_kBlocks) ?? const [];
    _hidden = (p.getStringList(_kHidden) ?? const []).toSet();
    _sundayFirst = p.getBool(_kSunday) ?? false;
    _publish();
    _loaded = true;
    notifyListeners();
  }

  /// Recopie les choix lus par le code qui n'a pas accès au service.
  void _publish() {
    TenaColors.accent = _accent == null ? null : Color(_accent!);
    TenaColors.accent2 = _accent2 == null ? null : Color(_accent2!);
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

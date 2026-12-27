import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';

/// Identité visuelle TENΛ Budget.
///
/// Les valeurs étaient jusqu'ici recopiées dans chaque page (et parfois dans
/// chaque composant), ce qui rendait l'harmonisation impossible : modifier un
/// arrondi ou une nuance obligait à tout relire. Ce fichier est la source
/// unique de vérité, les pages ne font plus que s'y référer.
class TenaColors {
  /// Couleur choisie dans les réglages ; `null` = doré d'origine.
  static Color? accent;
  static Color? accent2;

  /// Vrai quand le thème clair est affiché : fonds et textes s'inversent.
  static bool light = false;

  const TenaColors._();

  /// Or principal : couleur d'accent, réservée aux éléments qui méritent
  /// l'attention (sélection, action principale, solde positif).
  static Color get gold => accent ?? const Color(0xFFD4AF37);

  /// Or éclairci, utilisé sur fond sombre pour rester lisible.
  static Color get goldLight => light
      ? Color.lerp(gold, Colors.black, 0.35)!
      : Color.lerp(gold, Colors.white, 0.35)!;

  /// Or discret, pour les fonds et bordures sans trop de poids visuel.
  static Color get goldMuted => accent == null ? const Color(0xFF8A7434) : Color.lerp(accent, Colors.black, 0.4)!;

  /// Fond le plus profond (écrans, app bar).
  static Color get background => Color(light ? 0xFFF7F7F8 : 0xFF09090B);

  /// Fond de carte.
  static Color get surface => Color(light ? 0xFFFFFFFF : 0xFF141416);

  /// Fond légèrement élevé (champs, tuiles).
  static Color get surfaceRaised => Color(light ? 0xFFF0F0F2 : 0xFF1C1C20);

  /// Bordure standard.
  static Color get border => Color(light ? 0xFFE1E1E6 : 0xFF2A2A30);

  /// Texte principal.
  static Color get textPrimary => Color(light ? 0xFF17171B : 0xFFF5F5F7);

  /// Texte secondaire.
  static Color get textSecondary => Color(light ? 0xFF5A5A66 : 0xFFA0A0AB);

  /// Texte discret (légendes, axes).
  static Color get textTertiary => Color(light ? 0xFF62626E : 0xFF9898A4);

  /// Revenus et validations.
  static Color get success => Color(light ? 0xFF176B3C : 0xFF4ADE80);

  /// Dépenses et points d'attention.
  static Color get danger => Color(light ? 0xFFB3261E : 0xFFFA8585);

  /// Avertissement (préparation / statut intermédiaire).
  static const Color warning = Color(0xFFFBBF24);

  /// Information neutre.
  static const Color info = Color(0xFF60A5FA);

  /// Or dégradé des cartes mises en avant (solde, bouton IA).
  static List<Color> get goldGradient => light
      ? [
          Color.lerp(gold, Colors.white, 0.82)!,
          Color.lerp(gold, Colors.white, 0.92)!
        ]
      : const [Color(0xFF3A2F12), Color(0xFF241C08)];

  static const LinearGradient goldSheen = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [Color(0x33D4AF37), Color(0x0DD4AF37)],
  );
}

/// Échelle d'espacement unique.
///
/// Les pages mélangeaient 4, 6, 8, 10, 12, 14, 16, 18, 20 et 24 px sans
/// logique, ce qui produit des alignements imparfaits. Seules ces valeurs sont
/// désormais utilisées.
class TenaSpacing {
  const TenaSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 28;

  /// Marge latérale des écrans, réduite sur petit écran.
  static double gutter(double width) {
    if (width >= 1200) return 32;
    if (width >= 700) return 24;
    return 16;
  }
}

/// Arrondis cohérents : moins de valeurs distinctes, plus de régularité.
class TenaRadius {
  const TenaRadius._();

  static const BorderRadius sm = BorderRadius.all(Radius.circular(10));
  static const BorderRadius md = BorderRadius.all(Radius.circular(14));
  static const BorderRadius lg = BorderRadius.all(Radius.circular(18));
  static const BorderRadius xl = BorderRadius.all(Radius.circular(24));
}

/// Ombres douces, à utiliser avec parcimonie (Flutter interdit d'en mettre
/// plusieurs sur un même axe sans les cumuler).
class TenaShadows {
  const TenaShadows._();

  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x66000000),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];

  static const List<BoxShadow> gold = [
    BoxShadow(
      color: Color(0x40D4AF37),
      blurRadius: 20,
      offset: Offset(0, 6),
    ),
  ];
}

/// Étiquettes en petites capitales, pour les titres de section.
class TenaLabels {
  const TenaLabels._();

  static TextStyle get overline => TextStyle(
    fontSize: 11,
    letterSpacing: 1.3,
    fontWeight: FontWeight.w700,
    color: TenaColors.textTertiary,
  );

  static TextStyle get title => TextStyle(
    fontSize: 19,
    fontWeight: FontWeight.w700,
    color: TenaColors.textPrimary,
    letterSpacing: -0.2,
  );

  /// Titre de section de second niveau (sous-titres d'écran).
  static TextStyle get titleLarge => TextStyle(
    fontSize: 17,
    fontWeight: FontWeight.w700,
    color: TenaColors.textPrimary,
    letterSpacing: -0.2,
  );

  static TextStyle get subtitle => TextStyle(
    fontSize: 13.5,
    color: TenaColors.textSecondary,
    height: 1.35,
  );

  static TextStyle get body => TextStyle(
    fontSize: 13,
    color: TenaColors.textPrimary,
    height: 1.35,
  );
}

/// Formatage monétaire français, centralisé pour que toutes les pages
/// affichent exactement le même rendu.
String tenaMoney(double value, {bool showSign = false}) {
  final sign = value < 0 ? '-' : (showSign ? '+' : '');

  // `toStringAsFixed` utilise toujours le point comme séparateur : on le
  // remplace pour obtenir la virgule française.
  final fixed = value.abs().toStringAsFixed(2);
  final parts = fixed.split('.');
  // Milliers séparés par une espace insécable : 12 345,67 €.
  final integer = parts.first.replaceAllMapped(
    RegExp(r'\B(?=(\d{3})+$)'),
    (_) => '\u00A0',
  );
  final decimals = parts.length > 1 ? parts.last : '00';

  /// Espace insécable devant le symbole pour éviter une coupure de ligne
  /// entre le montant et la devise.
  return PrivacyService.mask('$sign$integer,$decimals €');
}

/// Formatage compact pour les grands nombres dans les graphiques.
String tenaMoneyCompact(double value) {
  final abs = value.abs();

  if (abs >= 1000000) {
    return PrivacyService.mask('${(value / 1000000).toStringAsFixed(1)}M €');
  }

  if (abs >= 1000) {
    return PrivacyService.mask('${(value / 1000).toStringAsFixed(abs >= 10000 ? 0 : 1)}k €');
  }

  return PrivacyService.mask('${value.toStringAsFixed(0)} €');
}

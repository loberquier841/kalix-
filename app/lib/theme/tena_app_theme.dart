import 'package:flutter/material.dart';

import 'kalix_motion.dart';
import 'tena_theme.dart';

/// Couleurs sémantiques de TENΛ Budget, adaptées à chaque thème.
///
/// Les couleurs fixes de [TenaColors] sont définies pour le thème sombre
/// (noir, blanc, or). En thème clair, un vert « succès » ou un rouge
/// « danger » calculés sur fond noir deviennent illisibles : ces deux
/// couleurs sont donc portées par une extension de thème, qui fournit la
/// variante claire ou sombre selon le thème actif.
@immutable
class TenaSemanticColors extends ThemeExtension<TenaSemanticColors> {
  /// Revenus, validations, évolutions positives.
  final Color success;

  /// Dépenses, dépassements, erreurs.
  final Color danger;

  /// Informations, solde neutre.
  final Color info;

  /// Accent doré (sélection, solde positif mis en avant).
  final Color gold;

  const TenaSemanticColors({
    required this.success,
    required this.danger,
    required this.info,
    required this.gold,
  });

  /// Variante sombre : couleurs de marque historiques, très lumineuses.
  static TenaSemanticColors dark = TenaSemanticColors(
    success: Color(0xFF4ADE80),
    danger: Color(0xFFFA8585),
    info: TenaColors.info,
    gold: TenaColors.gold,
  );

  /// Variante claire : teintes assombries pour garder le contraste sur fond
  /// blanc (ratio WCAG AA sur le texte et sur les aplats).
  static const TenaSemanticColors light = TenaSemanticColors(
    success: Color(0xFF1B7A45),
    danger: Color(0xFFB3261E),
    info: Color(0xFF1B5FBF),
    gold: Color(0xFF8A6D12),
  );

  @override
  TenaSemanticColors copyWith({
    Color? success,
    Color? danger,
    Color? info,
    Color? gold,
  }) {
    return TenaSemanticColors(
      success: success ?? this.success,
      danger: danger ?? this.danger,
      info: info ?? this.info,
      gold: gold ?? this.gold,
    );
  }

  @override
  TenaSemanticColors lerp(covariant TenaSemanticColors? other, double t) {
    if (other == null) return this;
    return TenaSemanticColors(
      success: Color.lerp(success, other.success, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      info: Color.lerp(info, other.info, t)!,
      gold: Color.lerp(gold, other.gold, t)!,
    );
  }
}

/// Couleurs sémantiques du thème actif.
///
/// Ne jamais utiliser directement : passer par `Theme.of(context)`. Le
/// repli sur la variante sombre garantit qu'un widget rendu hors d'un
/// `MaterialApp` (tests, aperçus) reste lisible.
extension TenaSemanticColorsContext on BuildContext {
  TenaSemanticColors get semanticColors =>
      Theme.of(this).extension<TenaSemanticColors>() ?? TenaSemanticColors.dark;
}

/// Ombres et effets premium pour les composants KALIX.
class TenaPremiumShadows {
  const TenaPremiumShadows._();

  /// Ombre douce pour les cartes flottantes.
  static const List<BoxShadow> cardFloating = [
    BoxShadow(
      color: Color(0x4D000000),
      blurRadius: 32,
      offset: Offset(0, 12),
    ),
  ];

  /// Ombre dorée discrète pour les cartes mises en avant.
  static const List<BoxShadow> goldGlow = [
    BoxShadow(
      color: Color(0x33D4AF37),
      blurRadius: 24,
      offset: Offset(0, 8),
    ),
  ];

  /// Ombre très légère pour les lignes de tableau.
  static const List<BoxShadow> rowHover = [
    BoxShadow(
      color: Color(0x1A000000),
      blurRadius: 8,
      offset: Offset(0, 2),
    ),
  ];
}

/// Dégradés premium réutilisables.
class TenaPremiumGradients {
  const TenaPremiumGradients._();

  /// Dégradé or subtil pour les actions principales.
  static const LinearGradient goldPrimary = LinearGradient(
    colors: [Color(0xFFD4AF37), Color(0xFFB8860B)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé sombre pour les fonds de carte premium.
  static const LinearGradient darkCard = LinearGradient(
    colors: [Color(0xFF141416), Color(0xFF0D0D10)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Dégradé de surface pour les cartes en survol.
  static const LinearGradient surfaceSheen = LinearGradient(
    colors: [Color(0x1FFFFFFF), Color(0x00FFFFFF)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

/// Seuil d'arrondi pour les composants premium.
class TenaPremiumRadius {
  const TenaPremiumRadius._();

  static const BorderRadius xs = BorderRadius.all(Radius.circular(6));
  static const BorderRadius sm = BorderRadius.all(Radius.circular(10));
  static const BorderRadius md = BorderRadius.all(Radius.circular(14));
  static const BorderRadius lg = BorderRadius.all(Radius.circular(18));
  static const BorderRadius xl = BorderRadius.all(Radius.circular(24));
  static const BorderRadius circle = BorderRadius.all(Radius.circular(36));
}

/// Thème sombre Material 3 (existant, préservé) — noir/blanc/or subtil.
ThemeData buildTenaTheme() => buildTenaDarkTheme();

ThemeData buildTenaDarkTheme() {
  final scheme = ColorScheme.dark(
    primary: TenaColors.gold,
    onPrimary: Colors.black,
    primaryContainer: Color(0xFF3A2F12),
    onPrimaryContainer: TenaColors.goldLight,
    secondary: TenaColors.accent2 ?? TenaColors.goldMuted,
    onSecondary: Colors.white,
    surface: TenaColors.surface,
    onSurface: TenaColors.textPrimary,
    surfaceContainerHighest: TenaColors.surfaceRaised,
    onSurfaceVariant: TenaColors.textSecondary,
    outline: TenaColors.textTertiary,
    outlineVariant: TenaColors.border,
    error: TenaColors.danger,
    onError: Colors.black,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    colorScheme: scheme,
    scaffoldBackgroundColor: TenaColors.background,
    extensions: <ThemeExtension<dynamic>>[TenaSemanticColors.dark],
  );

  return _applyComponents(base, scheme,
      appBarBg: TenaColors.background,
      cardColor: TenaColors.surface,
      dialogBg: TenaColors.surface,
      inputFill: TenaColors.surfaceRaised,
      popupBg: TenaColors.surfaceRaised,
      snackBg: TenaColors.surfaceRaised,
      track: TenaColors.surfaceRaised,
      border: TenaColors.border,
      textPrimary: TenaColors.textPrimary,
      textSecondary: TenaColors.textSecondary,
      textTertiary: TenaColors.textTertiary);
}

/// Thème clair Material 3 (LOT 9.1) — premium sobre, or subtil conservé.
ThemeData buildTenaLightTheme() {
  final gold = TenaColors.gold; // #D4AF37 accent conservé
  const bg = Color(0xFFF7F7F8);
  const surface = Colors.white;
  const raised = Color(0xFFF0F0F2);
  const border = Color(0xFFE1E1E6);
  const textPrimary = Color(0xFF17171B);
  const textSecondary = Color(0xFF5A5A66);
  const textTertiary = Color(0xFF62626E);
  final scheme = ColorScheme.light(
    // Accent assombri : lisible sur fond clair.
    primary: TenaColors.accent == null
        ? const Color(0xFF75601A)
        : Color.lerp(TenaColors.accent, Colors.black, 0.45)!,
    onPrimary: Colors.white,
    primaryContainer: Color(0xFFF3E6B8),
    onPrimaryContainer: Color(0xFF2A2108),
    secondary: TenaColors.accent2 ?? TenaColors.goldMuted,
    onSecondary: Colors.white,
    surface: surface,
    onSurface: textPrimary,
    surfaceContainerHighest: raised,
    onSurfaceVariant: textSecondary,
    outline: textTertiary,
    outlineVariant: border,
    error: TenaColors.danger,
    onError: Colors.white,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: Brightness.light,
    colorScheme: scheme,
    scaffoldBackgroundColor: bg,
    extensions: const <ThemeExtension<dynamic>>[TenaSemanticColors.light],
  );

  return _applyComponents(base, scheme,
      appBarBg: bg,
      cardColor: surface,
      dialogBg: surface,
      inputFill: raised,
      popupBg: surface,
      snackBg: const Color(0xFF1C1C20),
      snackText: TenaColors.textPrimary,
      track: raised,
      border: border,
      textPrimary: textPrimary,
      textSecondary: textSecondary,
      textTertiary: textTertiary,
      focusPrimary: gold);
}

ThemeData _applyComponents(ThemeData base, ColorScheme scheme,
    {required Color appBarBg,
    required Color cardColor,
    required Color dialogBg,
    required Color inputFill,
    required Color popupBg,
    required Color snackBg,
    Color? snackText,
    required Color track,
    required Color border,
    required Color textPrimary,
    required Color textSecondary,
    required Color textTertiary,
    Color? focusPrimary}) {
  final focus = focusPrimary ?? scheme.primary;
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: appBarBg,
      surfaceTintColor: Colors.transparent,
      foregroundColor: textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: KalixPageTransitions(),
      TargetPlatform.iOS: KalixPageTransitions(),
      TargetPlatform.macOS: KalixPageTransitions(),
      TargetPlatform.windows: KalixPageTransitions(),
      TargetPlatform.linux: KalixPageTransitions(),
      TargetPlatform.fuchsia: KalixPageTransitions(),
    }),
    cardTheme: CardThemeData(
      color: cardColor,
      elevation: 0,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: TenaRadius.lg, side: BorderSide(color: border)),
      margin: EdgeInsets.zero,
    ),
    dividerTheme: DividerThemeData(color: border, thickness: 1, space: 1),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: TenaColors.gold,
        foregroundColor: Colors.black,
        elevation: 0,
        padding: const EdgeInsets.symmetric(
            horizontal: TenaSpacing.xl, vertical: 14),
        shape: const RoundedRectangleBorder(borderRadius: TenaRadius.md),
        textStyle: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        // Texte : la couleur primaire, lisible en clair comme en sombre.
        foregroundColor: scheme.primary,
        side: BorderSide(color: focus.withValues(alpha: 0.7)),
        padding: const EdgeInsets.symmetric(
            horizontal: TenaSpacing.xl, vertical: 14),
        shape: const RoundedRectangleBorder(borderRadius: TenaRadius.md),
        textStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
          foregroundColor: scheme.primary,
          textStyle: const TextStyle(fontWeight: FontWeight.w600)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: inputFill,
      contentPadding: const EdgeInsets.symmetric(
          horizontal: TenaSpacing.lg, vertical: TenaSpacing.lg),
      border: OutlineInputBorder(
          borderRadius: TenaRadius.md, borderSide: BorderSide(color: border)),
      enabledBorder: OutlineInputBorder(
          borderRadius: TenaRadius.md, borderSide: BorderSide(color: border)),
      focusedBorder: OutlineInputBorder(
          borderRadius: TenaRadius.md,
          borderSide: BorderSide(color: focus, width: 1.5)),
      errorBorder: OutlineInputBorder(
          borderRadius: TenaRadius.md,
          borderSide: BorderSide(color: TenaColors.danger)),
      focusedErrorBorder: OutlineInputBorder(
          borderRadius: TenaRadius.md,
          borderSide: BorderSide(color: TenaColors.danger, width: 1.5)),
      labelStyle: TextStyle(color: textSecondary),
      floatingLabelStyle: TextStyle(color: scheme.primary),
      hintStyle: TextStyle(color: textTertiary),
      prefixIconColor: textSecondary,
      suffixIconColor: textSecondary,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: border)),
      titleTextStyle:
          TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: textPrimary),
      contentTextStyle:
          TextStyle(fontSize: 14, color: textSecondary, height: 1.4),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: dialogBg,
      surfaceTintColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: snackBg,
      contentTextStyle:
          TextStyle(color: snackText ?? textPrimary, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    ),
    listTileTheme:
        ListTileThemeData(iconColor: textSecondary, textColor: textPrimary),
    popupMenuTheme: PopupMenuThemeData(
      color: popupBg,
      surfaceTintColor: Colors.transparent,
      elevation: 8,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: border)),
      textStyle: TextStyle(color: textPrimary, fontSize: 14),
    ),
    floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: TenaColors.gold,
        foregroundColor: Colors.black,
        elevation: 4),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(
          color: popupBg,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: border)),
      textStyle: TextStyle(color: textSecondary, fontSize: 12),
    ),
    progressIndicatorTheme:
        ProgressIndicatorThemeData(color: focus, linearTrackColor: track),
    textTheme: base.textTheme.merge(TextTheme(
      headlineSmall: TextStyle(
          fontWeight: FontWeight.w700,
          letterSpacing: -0.3,
          color: textPrimary),
      titleLarge:
          TextStyle(fontWeight: FontWeight.w700, color: textPrimary),
      titleMedium:
          TextStyle(fontWeight: FontWeight.w600, color: textPrimary),
      bodyMedium: TextStyle(color: textSecondary, height: 1.4),
      bodySmall: TextStyle(color: textTertiary),
      labelLarge: const TextStyle(fontWeight: FontWeight.w600),
    )),
  );
}

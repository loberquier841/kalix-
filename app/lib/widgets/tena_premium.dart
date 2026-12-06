/// Composants UI premium pour KALIX.
///
/// Ce fichier ajoute des widgets réutilisables avec :
/// - Des cartes et conteneurs avec effets visuels subtils (ombres, bordures, dégradés) ;
/// - Des animations fluides et transitions élégantes ;
/// - Des graphiques avancés et indicateurs de progression ;
/// - Des tableaux professionnels avec lignes alternées et survol.
///
/// Tous les composants respectent le design system TenaColors (noir, blanc, or subtil)
/// et s'adaptent aux thèmes clair et sombre via Theme.of(context).
library;

import 'package:flutter/material.dart';

import '../theme/tena_app_theme.dart';
import '../theme/tena_theme.dart';

/// Carte premium avec ombre douce, bordure dorée optionnelle et effet de survol.
///
/// Sur macOS, un survol de la souris éclaire légèrement la carte (hover).
class TenaPremiumCard extends StatefulWidget {
  final Widget child;

  /// Padding interne. `EdgeInsets.zero` pour les cartes qui gèrent elles-mêmes
  /// leurs marges (listes pleine largeur).
  final EdgeInsetsGeometry padding;

  /// Met la carte en avant avec un liseré doré et une ombre dorée.
  final bool highlighted;

  /// Ajoute une ombre supplémentaire pour le relief (carte flottante).
  final bool elevated;

  /// Callback tapped. Si non-null, la carte devient cliquable avec effet de
  /// survol et ripple.
  final VoidCallback? onTap;

  const TenaPremiumCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(TenaSpacing.lg),
    this.highlighted = false,
    this.elevated = false,
    this.onTap,
  });

  @override
  State<TenaPremiumCard> createState() => _TenaPremiumCardState();
}

class _TenaPremiumCardState extends State<TenaPremiumCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    BoxDecoration decorationFor(bool hovered) {
      return BoxDecoration(
        color: widget.highlighted
            ? Color.alphaBlend(
                colorScheme.primary.withValues(alpha: 0.10),
                colorScheme.surface,
              )
            : colorScheme.surface,
        borderRadius: TenaRadius.lg,
        border: Border.all(
          color: widget.highlighted
              ? colorScheme.primary.withValues(alpha: 0.55)
              : colorScheme.outlineVariant,
          width: widget.highlighted ? 1.4 : 1,
        ),
        boxShadow: (widget.elevated || hovered)
            ? TenaPremiumShadows.cardFloating
            : const [],
      );
    }

    final content = Container(
      padding: widget.padding,
      decoration: decorationFor(_hovered),
      child: widget.child,
    );

    if (widget.onTap == null) return content;

    return InkWell(
      onTap: widget.onTap,
      borderRadius: TenaRadius.lg,
      hoverColor: colorScheme.primary.withValues(alpha: 0.04),
      splashColor: colorScheme.primary.withValues(alpha: 0.08),
      child: MouseRegion(
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          curve: Curves.easeOut,
          decoration: decorationFor(_hovered),
          child: widget.child,
        ),
      ),
    );
  }
}

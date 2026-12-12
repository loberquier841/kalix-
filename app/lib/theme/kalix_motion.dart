import 'package:flutter/material.dart';

/// Mouvement KALIX : transitions de page (fondu + glissement + léger zoom) et apparition des cartes.
/// Tout est coupé si l'appareil demande « réduire les animations ».
bool kalixReduceMotion(BuildContext context) => MediaQuery.maybeOf(context)?.disableAnimations ?? false;

class KalixPageTransitions extends PageTransitionsBuilder {
  const KalixPageTransitions();

  @override
  Widget buildTransitions<T>(PageRoute<T> route, BuildContext context, Animation<double> animation,
      Animation<double> secondaryAnimation, Widget child) {
    if (kalixReduceMotion(context)) return child;
    final curve = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    final out = CurvedAnimation(parent: secondaryAnimation, curve: Curves.easeInCubic);
    return FadeTransition(
      opacity: Tween<double>(begin: 0, end: 1).animate(curve),
      child: SlideTransition(
        position: Tween<Offset>(begin: const Offset(0, 0.045), end: Offset.zero).animate(curve),
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.975, end: 1).animate(curve),
          // la page qui s'efface recule légèrement
          child: FadeTransition(opacity: Tween<double>(begin: 1, end: 0.6).animate(out), child: child),
        ),
      ),
    );
  }
}

/// Apparition douce (fondu + montée) à la première construction, avec décalage optionnel pour les listes.
class KalixReveal extends StatelessWidget {
  const KalixReveal({super.key, required this.child, this.delay = Duration.zero});
  final Widget child;
  final Duration delay;

  @override
  Widget build(BuildContext context) {
    if (kalixReduceMotion(context)) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 520) + delay,
      curve: Interval(delay.inMilliseconds / (520 + delay.inMilliseconds), 1, curve: Curves.easeOutCubic),
      builder: (_, t, c) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, (1 - t) * 18), child: c)),
      child: child,
    );
  }
}

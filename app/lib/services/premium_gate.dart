/// Fonctions qui pourraient un jour faire partie d'une version payante.
enum PremiumFeature {
  cloudSync,
  cloudBackup,
  advancedAi,
  unlimitedAccounts,
  fullHistory,
  styledExports,
  multiBank,
}

/// Point de contrôle unique. Aucun palier n'est décidé : [paid] est vide, donc
/// rien n'est bloqué. Le drapeau [premium] vient du compte, sur le serveur.
class PremiumGate {
  PremiumGate._();

  static Set<PremiumFeature> paid = const {};
  static bool premium = false;

  static bool allows(PremiumFeature feature) =>
      premium || !paid.contains(feature);
}

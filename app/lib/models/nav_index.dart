/// Ordre des pages de la navigation principale (voir `main.dart`).
/// Un test vérifie que les deux listes restent identiques.
const navTitles = [
  'Accueil',
  'Budget',
  'Transactions',
  'Catégories',
  'Objectifs',
  'Prévisions',
  'Patrimoine',
  'IA KALIX (analyse locale)',
  'Rapports',
  'Statistiques',
  'Documents',
  'Notifications',
  'Comparateur',
  'Autopilot',
  'Compte KALIX',
  'Sauvegardes',
  'Paramètres',
  'Préférences',
  'Mon profil',
  'Sécurité',
  'Récurrences',
  'Comptes',
  'Ma banque',
  'Portefeuille',
  'Centre de Santé',
  'Entre amis',
  'Voyage',
  'Pro',
];

int navIndex(String title) => navTitles.indexOf(title);

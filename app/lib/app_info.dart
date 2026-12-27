/// Métadonnées de l'application.
///
/// La version est dupliquée ici uniquement parce que Flutter n'expose pas le
/// contenu de `pubspec.yaml` à l'exécution sans plugin supplémentaire. Un test
/// (`test/settings/app_info_test.dart`) vérifie que ces constantes restent
/// synchronisées avec le `pubspec.yaml` : aucune divergence silencieuse.
library;

const String tenaAppName = 'KALIX';

/// Version affichée dans Paramètres → À propos.
const String tenaAppVersion = '1.0.0';

/// Numéro de build (suffixe `+N` du pubspec).
const int tenaAppBuild = 1;

/// Adresse de support publique. Vide tant qu'elle n'est pas choisie.
const String tenaSupportEmail = '';

String get tenaVersionLabel => '$tenaAppVersion+$tenaAppBuild';

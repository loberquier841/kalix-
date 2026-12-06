# Guide de développement

## Environnement
- macOS (M2), Flutter stable 3.47.7 / Dart 3.13.5 dans `/Users/loisberquier/flutter`.
- Android : SDK 36, JDK 17, appareil Redmi Note 14 5G (activer le débogage USB ; HyperOS peut exiger « Installer via USB » et « Débogage USB (paramètres de sécurité) »).
- macOS : Xcode 27.2, licence acceptée ; entitlements réseau déjà présents.
- SQLite fourni par le système (hook `sqlite3: source: system`).

## Démarrage
```bash
cd app   # depuis la racine du dépôt
flutter pub get
flutter analyze
flutter test
flutter run -d macos
flutter run -d <id-android>
```

## Conventions
- Code et commentaires en français pour la documentation métier ; identifiants Dart en anglais.
- Montants : entiers en centimes (`Money`), jamais `double` pour stocker.
- Toute donnée sensible passe par `CryptoService` ; aucune nouvelle clé hors `SecretKeyStore`.
- Erreurs : exceptions typées (`CryptoException`…) remontées à l'UI via `ui/error_dialog.dart` ; pas de `catch (_) {}` silencieux sur un chemin de sécurité.
- Migrations : incrémenter `_schemaVersion`, ajouter `_migrateToVn`, test de migration depuis la version n-1 **avec données chiffrées**.
- Nouvelles fonctionnalités : déclarées comme module (`KalixModule`) une fois le registre branché ; statut honnête (`TenaModuleStatus`).
- Pas de nouvelle dépendance sans évaluer maintenance, licence, sécurité, taille.
- Ne pas créer de fichiers `.backup` dans `lib/` ; utiliser Git (après transfert) ou un dossier `_archives/` hors `lib/`.

## Libellés validés
« KALIX », « IA KALIX (analyse locale) », « Banque KALIX (préparation) ».

## Fin de session
Mettre à jour `CHANGELOG.md`, `docs/KNOWN_ISSUES.md`, `docs/TESTING.md` et `docs/DECISIONS.md` (voir le tableau de CLAUDE.md).

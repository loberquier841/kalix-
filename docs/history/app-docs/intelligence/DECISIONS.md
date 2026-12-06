# DECISIONS.md

## Renommage du projet
- Le projet a été renommé de **TENΛ Budget** à **KALIX**.
- Tous les identifiants publics (Android package, iOS bundle ID, Linux GTK ID, Windows resource names) ont été mis à jour pour refléter `fr.kalix.kalix` et le nom d'exécutable `kalix`.

## Gestion des identifiants
- **Android**: `applicationId "fr.kalix.kalix"` (gradle).  
- **iOS**: `PRODUCT_BUNDLE_IDENTIFIER = fr.kalix.kalix` (Xcode).  
- **Linux**: `APPLICATION_ID` dans `linux/CMakeLists.txt` est `fr.kalix.kalix`.
- **Windows**: Ressource `.rc` a maintenant `InternalName` et `OriginalFilename` à `KALIX`.

## Base de données
- SQLite locale chiffrée avec **SQLCipher** (prévue, pas encore activée dans le code).
- Montants stockés en **centimes entiers** (int64) – toutes les futures tables utilisent ce type.

## Architecture Flutter
- **UI** (`lib/pages/*`, `lib/widgets/*`).
- **Services** (`lib/services/*`) – entrée unique vers la couche de persistance.
- **Models** (`lib/models/*`).
- **Repositories** (à créer) – abstraction sur l’accès aux données.
- **State management** – utilisation de `Provider` (déjà présent) pour le partage de `AppState`.

## Design System
- Couleurs, typographies et composants seront centralisés dans `lib/theme/kalix_theme.dart` (à créer).
- Le thème doit supporter **dark** et **light** avec les couleurs décrites dans la vision produit.

## Responsabilités agents
- Voir `AGENTS.md` pour le découpage des rôles.

## Gestion de la documentation
- Tous les documents de la mémoire permanente sont dans `docs/intelligence/`.
- Chaque session doit mettre à jour `SESSION_HANDOFF.md`.

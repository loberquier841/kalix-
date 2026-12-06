# Processus de publication

Aucune publication sans accord explicite de Loïs pour la version concernée.

## Pré-requis (non remplis au 2026-12-06)
- Compilation et tests verts (TESTING.md).
- Clé de signature Android de release créée, stockée hors Git, sauvegardée (perdre la clé = impossibilité de mettre à jour l'app).
- `applicationId` final décidé (`fr.kalix.kalix`).
- Signature et notarisation macOS (compte Apple Developer) si distribution hors App Store.

## Étapes
1. Numéro de version dans `pubspec.yaml` (`x.y.z+build`), entrée `CHANGELOG.md`.
2. `flutter analyze` + `flutter test` ; tests manuels sur Redmi Note 14 et Mac M2 (checklist : création compte, transaction, budget, import CSV, sauvegarde **puis restauration**, verrouillage PIN).
3. Builds : `flutter build apk --release` / `appbundle`, `flutter build macos --release`.
4. Nommage : `KALIX-<version>-android.apk`, `KALIX-<version>-macos-arm64.dmg`.
5. `shasum -a 256` de chaque fichier, publié avec la version.
6. Archive des artefacts dans `release/<version>/` (hors Git) et GitHub Releases (après accord).
7. Mise à jour de la page Téléchargement du site.
8. Retour arrière : conserver la version précédente publiée ; ne jamais réutiliser un numéro de build.

## Artefacts existants
`/Users/loisberquier/KALIX/release/` (22 nov. 2026) : builds « TENA Budget » issus de `tena_app/`, release Android signée avec la clé debug. À conserver comme archive, **à ne pas publier** sous le nom KALIX.

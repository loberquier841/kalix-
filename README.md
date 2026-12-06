# KALIX

KALIX est un environnement personnel **local-first** : les données restent sur l'appareil, l'application fonctionne hors ligne et aucun compte central n'est requis. La gestion financière personnelle est le premier domaine ; l'organisation, les documents, une IA locale et la synchronisation entre appareils viendront progressivement.

> **État : en développement — aucune version publique.** Le détail vérifié est dans [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) et [docs/SPECIFICATIONS.md](docs/SPECIFICATIONS.md).

## Contenu du dépôt
| Dossier | Rôle |
|---|---|
| `app/` | Application Flutter (Android prioritaire, macOS, puis iOS, Windows, Linux) |
| `connector/` | Connecteur Dart expérimental pour l'API GoCardless (non utilisé par l'application) |
| `installer/` | Packaging Windows |
| `website/` | Site officiel (à construire) |
| `docs/` | Documentation de référence |

## Démarrer
```bash
cd app
flutter pub get
flutter analyze
flutter test
flutter run -d macos
```
Flutter stable 3.47.x / Dart 3.13.x. Voir [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md).

## Pour reprendre le projet
Commencer par [CLAUDE.md](CLAUDE.md).

## Licence
Non définie (tous droits réservés tant que le propriétaire n'en a pas choisi une).

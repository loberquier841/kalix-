# TENΛ Budget — Documentation Officielle

## Vue d'ensemble

TENΛ Budget est une application de gestion financière personnelle conçue pour fonctionner entièrement sur votre appareil. Aucun serveur central, aucune synchronisation cloud obligatoire : vos données restent sur votre machine, chiffrées avec AES-256-GCM.

## Philosophie du projet

- **Local-first** : tout fonctionne hors ligne
- **Souverain** : aucun abonnement obligatoire
- **Transparent** : aucune revente de données
- **Sécurisé** : chiffrement AES-256-GCM au niveau applicatif
- **Indépendant** : l'application continue de fonctionner si le développement s'arrête

## Plateformes supportées

| Plateforme | Statut | Format |
|---|---|---|
| macOS 12+ (Apple Silicon & Intel) | Opérationnel | .app, .dmg |
| Windows 10/11 | Opérationnel | .exe, .msi |
| Linux (Ubuntu, Debian, Fedora, Mint, Pop!_OS, Arch) | Opérationnel | AppImage, Flatpak, .deb, .rpm |
| Android 8+ | Opérationnel | APK, AAB |
| iOS 15+ / iPadOS 15+ | Opérationnel | IPA (TestFlight) |

## Fonctionnalités principales

### Cœur métier
- Transactions (revenus, dépenses, virements) avec catégorisation automatique
- Budgets global et par catégorie avec alertes
- Objectifs d'épargne avec suivi de progression
- Prévisions de trésorerie basées sur l'historique
- Import/export CSV
- Sauvegardes chiffrées (local ou portable par phrase de passe)
- Documents et justificatifs par transaction

### Sécurité
- Chiffrement AES-256-GCM des données sensibles
- Stockage des clés dans le keystore système (Keychain macOS, Keystore Android, DPAPI Windows, libsecret Linux)
- Aucune donnée financière n'est envoyée sur Internet
- Sauvegardes avec authentification forte (Argon2id)

## Architecture

Voir [ARCHITECTURE.md](./ARCHITECTURE.md) pour les détails techniques.

## Installation

Consultez les guides par plateforme :
- [macOS](./INSTALL_MACOS.md)
- [Windows](./INSTALL_WINDOWS.md)
- [Linux](./INSTALL_LINUX.md)
- [Android](./INSTALL_ANDROID.md)
- [iOS](./INSTALL_IOS.md)

## Développement

Voir [CONTRIBUTING.md](./CONTRIBUTING.md) pour contribuer au projet.

## Support

- [Contact](./SUPPORT.md)
- [FAQ](./FAQ.md)
- [Signaler un problème](./ISSUES.md)

---

© 2026 TENΛ Budget. Tous droits réservés.
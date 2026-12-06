# Installation macOS

## Configuration minimale

- macOS 12 (Monterey) ou version ultérieure
- Processeur Apple Silicon (M1/M2/M3) ou Intel
- 200 Mo d'espace libre minimum

## Méthode 1 : Téléchargement direct (recommandé)

1. Téléchargez le fichier `.dmg` depuis la [page de téléchargement](./COMPATIBILITE.md)
2. Ouvrez le fichier `.dmg`
3. Glissez l'icône TENΛ Budget dans le dossier Applications
4. La première fois que vous l'ouvrez, macOS peut demander une confirmation
   (l'application n'est pas encore signée/notarisée — voir section Signature ci-dessous)

## Méthode 2 : Installation via Homebrew (si disponible)

```bash
brew install --cask tena-budget
```

## Méthode 3 : Build depuis le source

```bash
# Installer Flutter
./install_flutter.sh

# Aller dans le répertoire de l'application
cd tena_app

# Obtenir les dépendances
flutter pub get

# Build pour macOS
flutter build macos --release
```

L'exécutable sera disponible dans `tena_app/build/macos/Build/Products/Release/TENΛ Budget.app`.

## Configuration initiale

1. Lancez TENΛ Budget depuis le dossier Applications
2. Répondez au questionnaire de premier lancement (6 étapes)
3. Créez une phrase de passe pour le coffre local
4. Commencez à enregistrer vos transactions

## Signature et notarisation

**Important** : L'application n'est actuellement ni signée ni notarisée.
Pour une distribution officielle, vous devrez :

1. Obtenir un certificat de développeur Apple
2. Signer l'application avec `codesign`
3. Soumettre pour notarisation avec `notarytool`
4. Créer un ticket d'adhésion

Consultez [APPLE_DISTRIBUTION.md](./APPLE_DISTRIBUTION.md) pour les étapes détaillées.

## Désinstallation

1. Ouvrez le dossier Applications
2. Glissez l'icône TENΛ Budget vers la corbeille
3. Videz la corbeille

Les données locales sont stockées dans le dossier de l'application et sont
supprimées automatiquement. Les sauvegardes externes ne sont pas touchées.

## Mise à jour

Les mises à jour se font par :
- Téléchargement d'une nouvelle version sur le site officiel
- Ou via un système de mise à jour intégré (à implémenter)

Aucune mise à jour automatique n'est configurée pour le moment.
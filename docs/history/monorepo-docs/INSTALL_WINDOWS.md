# Installation Windows

## Important : aucun installeur préconstruit

Ce dépôt contient le code et les scripts de packaging, mais **aucun binaire
Windows n'a été compilé dans l'environnement de développement macOS**. Il n'y a
donc ni `.exe` prêt à installer, ni MSIX, ni installeur signé dans le dépôt.

Pour obtenir un exécutable Windows, construisez-le sur Windows 10/11 x64 :
voir [`WINDOWS_BUILD.md`](./WINDOWS_BUILD.md).

## Configuration requise

- Windows 10 build 19041+ ou Windows 11, x64
- 200 Mo d'espace libre minimum
- `winsqlite3.dll`, fourni par Windows dans `System32`

Aucun runtime .NET, aucun serveur et aucune connexion Internet ne sont requis
pour utiliser l'application.

## Méthode 1 : installeur (recommandé après build)

1. Sur Windows, exécutez `installer\windows\build_windows.ps1`.
2. Lancez le fichier produit `release\windows\TENA-Budget-<version>-x64-setup.exe`.
3. Suivez l'assistant, puis démarrez TENΛ Budget depuis le menu Démarrer.

L'installeur :

- s'installe dans le profil de l'utilisateur, sans privilèges administrateur ;
- crée un raccourci dans le menu Démarrer (bureau en option) ;
- ajoute un désinstalleur dans « Applications et fonctionnalités » ;
- ne supprime pas les données utilisateur à la désinstallation.

Il n'est pas signé numériquement : Windows SmartScreen peut afficher un
avertissement. Ne le contournez que si vous avez vous-même construit le
binaire.

## Méthode 2 : version portable

1. Sur Windows, exécutez le script de build.
2. Décompressez `release\windows\TENA-Budget-<version>-x64-portable.zip`.
3. Lancez `tena_budget.exe`.

Aucune installation système n'est nécessaire.

## Méthode 3 : MSIX (non signé)

Le MSIX produit par le script n'est pas signé. Il ne s'installe pas par simple
double-clic sur une machine standard.

- en mode développeur : `Add-AppxPackage -Path <fichier>.msix` ;
- en distribution : signer le paquet avec un certificat de code-signing dont le
  sujet correspond à `Publisher` dans `installer\windows\msix\AppxManifest.xml`.

## Premier lancement

1. Lancez TENΛ Budget.
2. Répondez au questionnaire de premier lancement.
3. Configurez éventuellement un code PIN ou la biométrie depuis
   **Paramètres → Sécurité**.
4. Enregistrez vos transactions, budgets et objectifs.

Aucun compte en ligne n'est créé et aucune donnée n'est envoyée à un serveur.

## Signature

L'application n'est **pas signée**. Pour une distribution officielle, un
certificat de code-signing Windows (Authenticode) est nécessaire. Ce dépôt ne
contient ni certificat ni secret.

## Désinstallation

1. Ouvrez **Paramètres Windows → Applications → Applications et
   fonctionnalités**.
2. Sélectionnez **TENΛ Budget**, puis **Désinstaller**.

La base chiffrée, les documents et les sauvegardes restent dans le profil de
l'utilisateur. Pour les supprimer, faites d'abord une sauvegarde, puis utilisez
les fonctions prévues par l'application ; ne supprimez pas les fichiers à
l'aveugle.

Le chemin exact de la base et du dossier de support est affiché dans
**Paramètres → Données et sauvegardes**.

## Mise à jour

Aucune mise à jour automatique n'est active. Pour mettre à jour, reconstruisez
ou installez une version plus récente par-dessus l'ancienne ; les données du
profil sont conservées.

## Limites connues

- Pas de notifications système Windows pour l'instant ; les alertes sont
  visibles dans le module Notifications de l'application.
- Pas d'association de fichiers dans l'Explorateur : les imports s'effectuent
  via les sélecteurs de fichiers de l'application.
- Pas de publication Microsoft Store.

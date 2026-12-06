# Build Windows x64 — TENΛ Budget

## État réel

Le build Windows **doit être produit sur une machine Windows**. Ce dépôt a été
développé et testé sur macOS : aucun binaire Windows (`tena_budget.exe`,
installeur, MSIX) n'a été compilé ni validé dans cet environnement. Les scripts
de ce dossier sont prêts, mais leur exécution reste à faire sur Windows 10/11
x64.

Aucun artefact n'est signé numériquement. Sans certificat de code-signing,
Windows SmartScreen affichera un avertissement et un MSIX non signé ne
s'installera pas sans mode développeur ou certificat approuvé.

## Prérequis

| Outil | Version / remarque |
|---|---|
| Windows | 10 build 19041+ ou Windows 11, x64 |
| Flutter | 3.47.7 stable (Dart 3.13.5) |
| Visual Studio 2022 | charge de travail « Développement Desktop en C++ » |
| CMake | fourni avec Visual Studio |
| SDK Windows 10/11 | nécessaire à `makeappx.exe` pour le MSIX |
| Inno Setup 6 | facultatif, pour l'installeur `.exe` |

SQLite n'est pas téléchargé au build : le projet utilise `winsqlite3.dll`,
fourni par Windows 10/11 dans `System32` (configuration `hooks` du
`pubspec.yaml`). Aucun binaire SQLite tiers n'est donc embarqué.

## Construction

Depuis la racine du dépôt, dans PowerShell :

```powershell
powershell -ExecutionPolicy Bypass -File installer\windows\build_windows.ps1
```

Le script :

1. lit la version du `pubspec.yaml` ;
2. exécute `flutter pub get` puis `flutter build windows --release` ;
3. copie le build Release dans `release\windows\TENA-Budget-<version>-x64-portable\` ;
4. crée `TENA-Budget-<version>-x64-portable.zip` ;
5. compile l'installeur Inno Setup si `ISCC.exe` est présent ;
6. crée le MSIX si `makeappx.exe` est présent ;
7. écrit `release\windows\SHA256SUMS.txt`.

Options utiles :

```powershell
# Sans installeur ni MSIX
powershell -ExecutionPolicy Bypass -File installer\windows\build_windows.ps1 -SkipInstaller -SkipMsix

# Uniquement le build et le ZIP portable
powershell -ExecutionPolicy Bypass -File installer\windows\build_windows.ps1 -SkipInstaller -SkipMsix
```

Le script échoue explicitement si le build Flutter ou une étape demandée
échoue. Il n'essaie jamais de signer.

## Sortie attendue

```
release\windows\
  TENA-Budget-1.0.0-x64-portable\
  TENA-Budget-1.0.0-x64-portable.zip
  TENA-Budget-1.0.0-x64-setup.exe     (si Inno Setup)
  TENA-Budget-1.0.0-x64.msix          (si MakeAppx, non signé)
  SHA256SUMS.txt
```

Le nom du dossier de build Flutter peut varier selon la version de Flutter
(`build\windows\x64\runner\Release` ou `build\windows\runner\Release`) ; le
script teste les deux emplacements.

## Installeur Inno Setup

Le script `tena_budget.iss` :

- installe par utilisateur (`PrivilegesRequired=lowest`), sans élévation ;
- crée un raccourci dans le menu Démarrer et, sur demande, sur le bureau ;
- ajoute un désinstalleur visible dans « Applications et fonctionnalités » ;
- **ne supprime aucune donnée utilisateur** à la désinstallation.

Compilation manuelle :

```powershell
iscc installer\windows\tena_budget.iss
```

## MSIX

Le manifeste `msix/AppxManifest.xml` et les logos `msix/Assets/` sont fournis.
Le paquet produit n'est pas signé.

Avant toute distribution :

1. remplacer `Publisher="CN=TENA Budget"` par le sujet exact du certificat ;
2. vérifier que `Identity Name` correspond au nom réservé ;
3. signer avec `signtool sign /fd SHA256 /a /f certificat.pfx paquet.msix` ;
4. tester l'installation sur une machine Windows vierge.

Sans certificat, l'installation en mode développeur se fait avec :

```powershell
Add-AppxPackage -Path release\windows\TENA-Budget-1.0.0-x64.msix
```

puis Windows demande d'activer le mode développeur ou d'installer le certificat
de confiance.

## Données utilisateur

La page **Paramètres → Données et sauvegardes** affiche les chemins réels :

- le fichier SQLite `tena_budget.db` effectivement ouvert ;
- le dossier de support utilisé pour les documents, exports et sauvegardes.

Sur Windows, l'objectif est de placer ces fichiers sous le profil utilisateur
(`%APPDATA%`), jamais dans `Program Files`. Tant que la migration de chemin de
la base n'est pas appliquée, **la page Paramètres fait foi** : ne déplacez pas
les fichiers manuellement.

La désinstallation n'efface ni la base ni les sauvegardes. Une remise à zéro
volontaire doit passer par les fonctions de l'application et une sauvegarde
préalable.

## Limites connues à ce stade

- Aucun binaire Windows n'a été compilé dans cet environnement macOS.
- Aucune signature Authenticode, aucun certificat de confiance.
- Pas de mise à jour automatique.
- Les notifications système Windows, l'association de fichiers au niveau de
  l'Explorateur et l'ouverture de documents par l'application par défaut ne
  sont pas encore branchées ; l'application ouvre les fichiers via ses propres
  sélecteurs.
- Le MSIX n'est pas publié au Microsoft Store.

Ces limites sont volontairement explicites : aucun de ces points ne doit être
présenté comme opérationnel tant qu'il n'a pas été testé sur Windows.

# Catalogue fonctionnel KALIX (8 000 identifiants)

Source : [reference/KALIX_Catalogue_8000_Fonctions_Integral.docx](reference/KALIX_Catalogue_8000_Fonctions_Integral.docx) (version 1.0, 22 novembre 2026). Le document `.docx` reste la référence des identifiants `KALIX-F00001` à `KALIX-F08000` ; ce fichier en donne la lecture et le suivi.

## Synthèse de l'état réel (revue du code, 2026-12-06)
Revue domaine par domaine de `app/lib/` et `app/test/` (copie de travail de `kalix-repo`, base publiée `d37daf7`). `flutter test` relancé pendant la revue : **389 réussis, 0 échec**, même résultat que celui consigné par la session qui a retiré `flutter_llama` au même moment (DEC-024, `CHANGELOG.md`). Aucun build natif n'a été lancé pour cette revue ; les builds macOS et Android réussis sont ceux de cette autre session (artefacts présents dans `app/build/`).

| Partie du catalogue | Domaines | FAIT | INCOMPLET | CASSÉ | ABSENT |
|---|---|---|---|---|---|
| Comptes, identité et accès (F00001–01000) | 20 | 2 | 7 | 0 | 11 |
| Plateformes et intégration système (F01001–03000) | 40 | 1 | 22 | 0 | 17 |
| Banque (F03001–05000) | 40 | 5 | 26 | 0 | 9 |
| Comptes et transactions (F05001–07000) | 40 | 14 | 12 | 0 | 14 |
| Budgets et catégories (F07001–08000) | 20 | 6 | 4 | 0 | 10 |
| **Total** | **160** | **28 (17,5 %)** | **71 (44,4 %)** | **0 (0 %)** | **61 (38,1 %)** |

À retenir :
- Le **socle local** fonctionne : profil, saisie/modification/suppression/restauration des transactions, transferts, récurrences, import CSV/XLSX/OFX/QIF/CAMT avec doublons, justificatifs, budgets mensuels et par catégorie, catégories personnalisées, alertes de dépassement internes.
- **Aucun domaine bancaire connecté n'est FAIT** : le parcours GoCardless existe en code mais n'a jamais été essayé en réel, et les opérations importées dans `bank_transactions` ne sont affichées par aucun écran.
- **Les 7 domaines CASSÉS ont été corrigés dans le code le 2026-12-06** (passés INCOMPLET : aucun n'a été essayé sur appareil ni construit pour Windows/Linux). Constat d'origine : biométrie Android (`FlutterActivity`), menu « Aller » macOS (index décalés), installeur Windows et menu Démarrer (chemins `tena_app`), paquets RPM et Flatpak, faux « Synchronisation déclenchée ».
- Les applications macOS et Android se construisent de nouveau (commit `59d601f`) mais n'ont pas été essayées en exécution : INCOMPLET.
- La gestion des comptes est bridée : modification/archivage existent dans `AccountService` mais seulement dans `accounts_page.dart`, qu'aucun écran n'ouvre.

Faits relevés pendant la revue, hors catalogue (à reporter dans `KNOWN_ISSUES.md` si Loïs le valide) : l'entrée de menu s'appelle encore « IA TENΛ » (libellé validé : « IA KALIX (analyse locale) ») ; Patrimoine (`finance_entries`) tient une seconde liste de comptes et de dettes, indépendante de `accounts`.

## Ce que contient réellement le catalogue
- **160 domaines × 50 actions types = 8 000 entrées.** Chaque domaine (ex. « Budgets mensuels ») est décliné avec les mêmes 50 actions (Créer, Consulter, Modifier, Archiver, Restaurer, Supprimer de façon contrôlée, Rechercher, Filtrer, Trier, Paginer, Exporter, Importer, Valider, Détecter les doublons, Gérer les conflits, Historique, Annuler, Confirmer une action sensible, Notifier, Préférences, État vide, Chargement, Erreurs, Hors ligne, Synchroniser, Permissions, Protéger les données, Accessibilité, Adapter l'interface, Localiser, Action rapide, Raccourci clavier, Glisser-déposer, Partager, Imprimer, Indicateurs, Comparer les périodes, Alertes, Automatiser, Tester les limites, Intégrité, Migrer, Documenter, Performance, Journaliser sans secret, Aide contextuelle, Versions, Compatibilité plateforme, Parcours complet, Preuve de recette).
- Les identifiants d'un domaine sont consécutifs : domaine *n* = `KALIX-F{50(n-1)+1}` à `KALIX-F{50n}`, l'action *k* (1–50) est à l'offset *k*.
- Beaucoup d'actions sont des **critères de qualité transverses** (accessibilité, erreurs, journalisation…) et non des fonctions à coder une par une ; certaines combinaisons n'ont pas de sens (ex. « Paginer » un code PIN). Le catalogue lui-même demande de fusionner les doublons après revue.
- Sections normatives utiles (§1–5, §7–11) : principes bancaires (lecture seule, jamais de mot de passe bancaire, consentement, révocation), identité et codes d'accès, matrice des plateformes, références CNIL, règles de livraison, format de suivi.

## Écarts avec le cahier des charges du 2026-12-06 (qui prévaut, DEC-013)
| Catalogue (22 nov.) | Référence actuelle |
|---|---|
| Priorité macOS, puis Android | **Android prioritaire**, puis macOS |
| Plan A–J centré sur la refonte visuelle macOS | Phases de `ROADMAP.md` |
| Finance, plateformes, banque, identité uniquement | Ajouter : documents, organisation personnelle, IA locale, modules, questionnaire, appareils (non couverts) |
| Profils enfant / famille / professionnel, passkeys, MFA de compte distant, paquets RPM/Flatpak | Hors périmètre immédiat (pas de compte central obligatoire, DEC-022) |

## Règles reprises
- Statuts autorisés : **EXISTANT VÉRIFIÉ**, **À CORRIGER**, **À DÉVELOPPER**, **OPTION FUTURE**, **BLOQUÉE PAR FOURNISSEUR**, **HORS PÉRIMÈTRE**, et **NON VÉRIFIÉ** tant qu'aucun test réel n'a été fait (statut initial de ce suivi, remplacé le 2026-12-06 par la revue ci-dessous).
- « EXISTANT VÉRIFIÉ » exige un test réel et reproductible, cité dans `TESTING.md`.
- Format de suivi détaillé (par identifiant, lorsqu'un lot est traité) : ID · Fonction · Statut · Plateforme · Preuve / test · Dépendance / risque.

## Suivi par domaine
Statuts de cette revue (demandés le 2026-12-06), au niveau du **domaine** et non des 50 actions types :
- **FAIT** : la fonction centrale du domaine est branchée à un écran accessible et opérationnelle ; preuve = code + test automatisé lorsqu'il existe. Les 50 actions transverses (accessibilité, hors ligne, journalisation…) ne sont pas toutes couvertes. Une fonction propre à une plateforme n'est FAIT que si un build de cette plateforme a été vérifié — aucun ne l'est à ce jour.
- **INCOMPLET** : code présent mais non câblé à l'UI, partiel, ou jamais vérifié en conditions réelles (connecteur bancaire, build natif).
- **CASSÉ** : présent mais ne fonctionne pas ou fait autre chose que ce qu'il annonce (preuve dans la note).
- **ABSENT** : aucun code utile.

Correspondance avec les statuts du catalogue : FAIT ≠ **EXISTANT VÉRIFIÉ** (qui exige un test réel reproductible consigné dans `TESTING.md`, par identifiant) ; INCOMPLET et CASSÉ → **À CORRIGER** ou **À DÉVELOPPER** ; ABSENT → **À DÉVELOPPER**, **OPTION FUTURE** ou **HORS PÉRIMÈTRE** selon la priorisation de Loïs.

Chemins relatifs à `app/` (`../` = racine du dépôt). « Preuves » = fichiers lus pendant la revue.

| # | Identifiants | Domaine | Statut | Preuves | Note |
|---|---|---|---|---|---|
| 1 | KALIX-F00001–00050 | Profil local et identité de l'utilisateur | **FAIT** | `lib/pages/onboarding_page.dart`, `lib/pages/profile_page.dart`, `lib/services/user_profile_service.dart`, `test/lot7_profile_scope_test.dart` | Questionnaire initial puis page « Mon profil » ; JSON chiffré AES-GCM en SQLite. Profil unique `primary`. |
| 2 | KALIX-F00051–00100 | Compte KALIX facultatif et synchronisation | **INCOMPLET** | `lib/main.dart` (`_triggerSync`), `macos/Runner/AppDelegate.swift` (menu Dock « Synchroniser »), `lib/services/local_sync_service.dart`, `lib/connect/` | Pas de compte (conforme DEC-022). Le menu Dock « Synchroniser » affiche « Synchronisation déclenchée » sans rien faire ; `LocalSyncService` n'a ni transport ni écran. **Corrigé 2026-12-06** : le menu Dock affiche désormais « Synchronisation pas encore disponible (en préparation) » au lieu d'un faux succès ; la synchronisation elle-même reste à développer. |
| 3 | KALIX-F00101–00150 | Gestion multi-profils sur un appareil | **INCOMPLET** | `lib/services/app_scope.dart`, `lib/pages/profile_page.dart`, `test/services/multi_profile_test.dart` | **Corrigé le 2026-12-13** : créer un profil local, basculer entre profils, isolation stricte testée (comptes, transactions, budgets). Reste incomplet : pas de suppression de profil, pas d'avatar/icône distinctive, pas de verrouillage par profil. |
| 4 | KALIX-F00151–00200 | Profil enfant supervisé et limites adaptées | **ABSENT** | — | Aucun code. Hors périmètre immédiat (DEC-022). |
| 5 | KALIX-F00201–00250 | Profil familial et espaces séparés | **ABSENT** | `lib/main.dart` (entrée « Famille » → `AppModulePage`) | Entrée de menu affichée comme « prévu, non disponible ». |
| 6 | KALIX-F00251–00300 | Profil professionnel individuel | **ABSENT** | `lib/main.dart` (entrée « Entreprise » → `AppModulePage`) | Entrée de menu affichée comme « prévu, non branché ». Seul le type de compte `business` existe. |
| 7 | KALIX-F00301–00350 | Création et modification de profil | **FAIT** | `lib/pages/onboarding_page.dart`, `lib/pages/profile_page.dart` (`_save`) | Création au premier lancement, modification dans « Mon profil ». |
| 8 | KALIX-F00351–00400 | Préférences de confidentialité du profil | **INCOMPLET** | `lib/pages/ai_page.dart` (consentement IA), `lib/pages/security_page.dart` | Seul le consentement à l'IA distante est réglable ; aucune préférence de confidentialité propre au profil (masquage des montants, etc.). |
| 9 | KALIX-F00401–00450 | Code PIN local | **INCOMPLET** | `lib/services/security_service.dart`, `lib/pages/lock_screen.dart`, `lib/pages/security_page.dart`, `test/security_flow_test.dart` | PIN 4–8 chiffres, haché PBKDF2 (120 000 itérations), écran de verrouillage. Temporisation après 5 échecs gardée en mémoire du widget : un redémarrage la remet à zéro. |
| 10 | KALIX-F00451–00500 | Mot de passe maître local | **ABSENT** | — | Aucun mot de passe maître ; la phrase de passe ne sert qu'aux sauvegardes portables (`lib/pages/backups_page.dart`). |
| 11 | KALIX-F00501–00550 | Déverrouillage biométrique macOS | **INCOMPLET** | `lib/services/security_service.dart` (`local_auth`), `lib/pages/lock_screen.dart`, `test/security_flow_test.dart` | Code branché et testé avec simulation ; jamais essayé sur l'app macOS construite. |
| 12 | KALIX-F00551–00600 | Déverrouillage biométrique Android | **INCOMPLET** | `android/app/src/main/kotlin/fr/tena/tena_budget/MainActivity.kt`, `android/app/src/main/AndroidManifest.xml` | `MainActivity` hérite de `FlutterActivity` alors que `local_auth` exige `FlutterFragmentActivity` : l'authentification échouera. Constat de lecture de code, non essayé sur appareil. **Corrigé 2026-12-06** : `MainActivity` hérite de `FlutterFragmentActivity` ; non essayé sur appareil. |
| 13 | KALIX-F00601–00650 | Passkeys et clés de sécurité | **ABSENT** | — | Aucun code. Hors périmètre immédiat. |
| 14 | KALIX-F00651–00700 | Authentification multifacteur du compte distant | **ABSENT** | — | Pas de compte distant (DEC-022). |
| 15 | KALIX-F00701–00750 | Gestion des appareils de confiance | **INCOMPLET** | `lib/services/local_sync_service.dart`, `lib/services/crypto_pairing_service.dart`, `lib/connect/pairing/secure_pairing_service.dart`, `test/services/local_sync_service_test.dart` | Appairage Ed25519 et liste d'appareils en service, testés, mais `lib/connect/` n'est importé par aucun écran. |
| 16 | KALIX-F00751–00800 | Historique des connexions | **ABSENT** | — | Aucun journal des déverrouillages. |
| 17 | KALIX-F00801–00850 | Alertes de connexion inhabituelle | **ABSENT** | — | Aucun code. |
| 18 | KALIX-F00851–00900 | Sessions et déconnexion à distance | **ABSENT** | — | Aucun code (pas de compte distant). |
| 19 | KALIX-F00901–00950 | Récupération et clé de secours | **INCOMPLET** | `lib/services/security_service.dart` (`setBackupCode`, `verifyBackupCode`), `lib/pages/lock_screen.dart` (`_unlockWithBackupCode`) | Code de secours fonctionnel mais sans limitation de tentatives. Pas de clé de récupération des données : seule la sauvegarde portable chiffrée protège contre la perte du trousseau. |
| 20 | KALIX-F00951–01000 | Gestion des autorisations par profil | **ABSENT** | — | Aucun code (profil unique). |
| 21 | KALIX-F01001–01050 | Application macOS native | **INCOMPLET** | `macos/`, `build/macos/Build/Products/Release/` (15:12), `../CHANGELOG.md` (« Builds natifs débloqués ») | `flutter build macos --release` réussi après retrait de `flutter_llama` (copie de travail non commitée, autre session, DEC-024) ; échouait au commit publié. Application non vérifiée en exécution ; non signée ni notarisée. |
| 22 | KALIX-F01051–01100 | Application Windows native | **INCOMPLET** | `windows/` (binaire `tena_budget`) | Projet présent, jamais construit depuis ce dépôt ; exécutable encore nommé `tena_budget.exe`. |
| 23 | KALIX-F01101–01150 | Application Linux native | **INCOMPLET** | `linux/` (binaire `kalix`, id `fr.kalix.kalix`) | Projet présent, jamais construit ni testé. |
| 24 | KALIX-F01151–01200 | Application Android native | **INCOMPLET** | `android/`, `build/app/outputs/flutter-apk/app-release.apk` (15:11), `../CHANGELOG.md` (« Builds natifs débloqués ») | `flutter build apk --release` réussi après retrait de `flutter_llama` (copie de travail non commitée, autre session) ; échouait au commit publié. Non vérifiée sur appareil ; `applicationId` = `fr.tena.tena_budget` (DEC-025) ; signée avec la clé de débogage. |
| 25 | KALIX-F01201–01250 | Application iOS native | **INCOMPLET** | `ios/` | Projet présent, jamais construit ni testé. |
| 26 | KALIX-F01251–01300 | Installation macOS | **ABSENT** | — | Aucun DMG/pkg, ni signature ni notarisation. |
| 27 | KALIX-F01301–01350 | Installation Windows | **INCOMPLET** | `../installer/windows/build_windows.ps1`, `../installer/windows/tena_budget.iss` | Les scripts pointent vers `tena_app\` (absent de ce dépôt) pour le build et l'icône : le paquet ne peut pas être produit en l'état. **Corrigé 2026-12-06** : chemins `tena_app` → `app` dans `build_windows.ps1` et `tena_budget.iss` ; script non exécuté (nécessite Windows). |
| 28 | KALIX-F01351–01400 | Installation Linux DEB | **INCOMPLET** | `linux/metadata/deb/` (`control`, `postinst`, `postrm`) | Métadonnées seules, aucun script de construction du `.deb`. `Homepage`/`Maintainer` sur `kalix.app` et `README.Debian` vers `tena.budget` : domaines non décidés (DEC-020). |
| 29 | KALIX-F01401–01450 | Installation Linux RPM | **INCOMPLET** | `linux/metadata/rpm/kalix.spec` | Le `.spec` n'installe que l'exécutable dans `/usr/bin`, sans `lib/` ni `data/` du bundle Flutter : l'application installée ne démarrerait pas. **Corrigé 2026-12-06** : le `.spec` installe le bundle complet (binaire, `lib/`, `data/`) sous `%{_libdir}/kalix` avec un lanceur ; paquet non construit. |
| 30 | KALIX-F01451–01500 | Installation Linux Flatpak | **INCOMPLET** | `linux/metadata/flatpak/org.kalix.Kalix.yml` | Manifeste invalide : `commands` lance `kalix` pendant la construction, clé `install` inconnue de flatpak-builder, chemin `build/linux-x64-release` inexistant. **Corrigé 2026-12-06** : `commands`/`install` remplacés par `build-commands`, chemins relatifs au manifeste, bundle `build/linux/x64/release/bundle` ; non construit avec flatpak-builder. |
| 31 | KALIX-F01501–01550 | Installation Linux AppImage | **INCOMPLET** | `linux/metadata/appimage/build_appimage.sh` | Script plausible (linuxdeploy), jamais exécuté. |
| 32 | KALIX-F01551–01600 | Mise à jour macOS | **ABSENT** | — | Aucun mécanisme de mise à jour. |
| 33 | KALIX-F01601–01650 | Mise à jour Windows | **ABSENT** | — | Aucun mécanisme de mise à jour. |
| 34 | KALIX-F01651–01700 | Mise à jour Linux | **ABSENT** | — | Aucun mécanisme de mise à jour. |
| 35 | KALIX-F01701–01750 | Mise à jour Android | **ABSENT** | — | Aucun mécanisme de mise à jour. |
| 36 | KALIX-F01751–01800 | Mise à jour iOS | **ABSENT** | — | Aucun mécanisme de mise à jour. |
| 37 | KALIX-F01801–01850 | Fenêtres et redimensionnement macOS | **INCOMPLET** | `macos/Runner/MainFlutterWindow.swift` (`minSize` 1000×650), `lib/main.dart` (seuil 1080 px) | Code présent ; non essayé sur l'app construite. |
| 38 | KALIX-F01851–01900 | Barre de menus macOS | **INCOMPLET** | `macos/Runner/AppDelegate.swift` (menu « Aller », tags 9, 10, 15–18), `lib/main.dart` (liste `pages`) | Index décalés : « Documents » ouvre Statistiques, « Notifications » ouvre Documents, « Sauvegardes » ouvre Autopilot, « Paramètres » ouvre Sauvegardes, « Mon profil » ouvre Paramètres, « Sécurité » ouvre Préférences. « Annuler/Rétablir » sans effet (TODO). **Corrigé 2026-12-06** : tags du menu « Aller » et du menu Fichier alignés sur `pages` (Documents 10, Notifications 11, Sauvegardes 16, Paramètres 17, Mon profil 19, Sécurité 20) ; « Annuler/Rétablir » désactivés (aucune pile d'annulation) ; non essayé en exécution. |
| 39 | KALIX-F01901–01950 | Dock macOS et raccourcis | **INCOMPLET** | `macos/Runner/AppDelegate.swift` (`setupDockMenu`) | Menu Dock branché (nouvelle transaction, modules, sauvegarde, verrouillage) ; « Synchroniser » factice et ligne « Solde: — » jamais mise à jour. |
| 40 | KALIX-F01951–02000 | Notifications système macOS | **ABSENT** | `lib/services/notification_service.dart` | Alertes internes à l'app uniquement ; aucun plugin de notification système. |
| 41 | KALIX-F02001–02050 | Menu contextuel macOS | **INCOMPLET** | `lib/widgets/tena_sidebar.dart` (« Aller à », « Copier le titre ») | Menu contextuel limité à la barre latérale ; rien sur les transactions. |
| 42 | KALIX-F02051–02100 | Glisser-déposer macOS | **INCOMPLET** | `macos/Runner/AppDelegate.swift` (`open_file`), `macos/Runner/Info.plist` (`CFBundleDocumentTypes`), `pubspec.yaml` (`desktop_drop`) | Ouverture d'un fichier déposé sur l'icône ou « Ouvrir avec » ; aucun dépôt dans la fenêtre (`desktop_drop` déclaré mais jamais utilisé). |
| 43 | KALIX-F02101–02150 | Plein écran macOS | **INCOMPLET** | `macos/Runner/AppDelegate.swift` (`toggleFullScreen`) | Commande native ⌃⌘F présente ; non essayée sur l'app construite. |
| 44 | KALIX-F02151–02200 | Raccourcis clavier macOS | **INCOMPLET** | `lib/main.dart` (`Shortcuts` ⌘N, ⌘F, ⌘1–⌘0…), `macos/Runner/AppDelegate.swift` | Raccourcis branchés ; annuler/rétablir non implémentés ; ⌘0 ouvre Statistiques côté Flutter mais Documents dans le menu natif. |
| 45 | KALIX-F02201–02250 | Gestionnaire de fenêtres Windows | **INCOMPLET** | `windows/runner/` | Code du runner par défaut ; jamais construit. |
| 46 | KALIX-F02251–02300 | Menu Démarrer Windows | **INCOMPLET** | `../installer/windows/tena_budget.iss` (`[Icons]`) | Raccourci prévu par l'installeur, qui ne peut pas être construit (voir Installation Windows). **Corrigé 2026-12-06** avec l'installeur Windows (même cause) ; non construit. |
| 47 | KALIX-F02301–02350 | Notifications Windows | **ABSENT** | — | Aucun plugin de notification système. |
| 48 | KALIX-F02351–02400 | Démarrage automatique Windows | **ABSENT** | — | Aucun code. |
| 49 | KALIX-F02401–02450 | Intégration Linux desktop | **INCOMPLET** | `linux/kalix.desktop`, `linux/data/fr.kalix.kalix.gschema.xml`, icônes `linux/runner/icons/` | Fichiers présents, jamais installés ; `Comment` du `.desktop` contient des entités HTML (`&#232;`) qui s'afficheront telles quelles. |
| 50 | KALIX-F02451–02500 | Notifications Linux | **ABSENT** | — | Aucun plugin de notification système. |
| 51 | KALIX-F02501–02550 | XDG et chemins Linux | **INCOMPLET** | `lib/services/backup_service.dart` (`XDG_DOCUMENTS_DIR`), `lib/services/secure_key_store.dart` (branches Linux), `lib/services/database_service.dart` | Code présent, jamais exécuté sous Linux. |
| 52 | KALIX-F02551–02600 | Gestionnaire de paquets Linux | **ABSENT** | — | Aucun dépôt APT/DNF ni publication. |
| 53 | KALIX-F02601–02650 | Android intents et partage | **ABSENT** | `android/app/src/main/AndroidManifest.xml` | Seul l'intent `MAIN` ; aucun partage entrant ou sortant. |
| 54 | KALIX-F02651–02700 | Widgets Android | **ABSENT** | — | Aucun code. |
| 55 | KALIX-F02701–02750 | Notifications Android | **ABSENT** | — | Aucun plugin de notification système. |
| 56 | KALIX-F02751–02800 | iOS share sheet | **ABSENT** | — | Aucun code (`share_plus` absent). |
| 57 | KALIX-F02801–02850 | Widgets iOS | **ABSENT** | — | Aucun code. |
| 58 | KALIX-F02851–02900 | Continuité multiplateforme | **INCOMPLET** | `lib/services/backup_service.dart`, `lib/pages/backups_page.dart` (mode « Portable ») | Transfert manuel possible par sauvegarde portable chiffrée ; aucune synchronisation. |
| 59 | KALIX-F02901–02950 | Détection de plateforme | **FAIT** | `lib/main.dart` (`Platform.isMacOS`, `isLinux`), `lib/services/database_service.dart`, `lib/services/secure_key_store.dart` | Branches par plateforme utilisées pour les raccourcis, le canal macOS, la base et le trousseau. |
| 60 | KALIX-F02951–03000 | Parité des fonctionnalités | **ABSENT** | — | Aucune matrice ni test de parité ; seules macOS et Linux ont des raccourcis clavier. |
| 61 | KALIX-F03001–03050 | Répertoire des banques compatibles | **INCOMPLET** | `lib/pages/banking_page.dart` (`_loadInstitutions`), `lib/services/banking/remote_bank_service.dart` | Liste des banques FR obtenue via un connecteur GoCardless que l'utilisateur doit héberger ; jamais vérifiée avec l'API réelle. Table locale `bank_institutions` inutilisée par l'UI. |
| 62 | KALIX-F03051–03100 | Recherche de banque | **INCOMPLET** | `lib/pages/banking_page.dart` (`_BankAuthorizationDialog`) | Simple liste déroulante, sans recherche. |
| 63 | KALIX-F03101–03150 | Connexion bancaire lecture seule | **INCOMPLET** | `lib/pages/banking_page.dart`, `lib/pages/bank_provider_page.dart`, `lib/services/banking/remote_bank_service.dart`, `test/services/remote_bank_connector_test.dart` | Parcours complet en code (connecteur → session → lien → vérification) et testé avec un faux client HTTP ; aucun essai réel. `lib/pages/bank_provider_page.dart` affirme « Déjà testé et opérationnel avec GoCardless sandbox » sans preuve. |
| 64 | KALIX-F03151–03200 | Autorisation bancaire OAuth/redirection | **INCOMPLET** | `lib/pages/banking_page.dart` (`_launch`, `_BankSessionDialog`) | Lien ouvert dans le navigateur, retour vérifié par un bouton « Vérifier » ; aucun lien de retour (deep link). |
| 65 | KALIX-F03201–03250 | Consentement bancaire | **INCOMPLET** | `lib/pages/banking_page.dart` (`_BankAuthorizationDialog`) | Case de consentement et rappel que les identifiants restent chez la banque ; ni durée ni périmètre du consentement affichés. |
| 66 | KALIX-F03251–03300 | Révocation du consentement bancaire | **INCOMPLET** | `lib/pages/banking_page.dart` (`_BankDisconnectDialog`), `lib/services/banking/remote_bank_service.dart` (`disconnect`) | Révocation de la session côté connecteur et suppression locale ; jamais vérifiée avec l'API réelle. |
| 67 | KALIX-F03301–03350 | Renouvellement du consentement | **ABSENT** | `lib/services/banking/remote_bank_service.dart` (`refreshSession`) | L'expiration est détectée (statut `EX`), mais aucun parcours de renouvellement. |
| 68 | KALIX-F03351–03400 | État de connexion bancaire | **INCOMPLET** | `lib/services/banking/remote_bank_service.dart` (`_mapStatus`), `lib/pages/banking_page.dart` | Statut affiché par connexion ; dépend d'un connecteur jamais essayé en réel. |
| 69 | KALIX-F03401–03450 | Synchronisation des comptes bancaires | **INCOMPLET** | `lib/pages/banking_page.dart` (`_AccountPickerDialog`, `_syncConnection`) | Rattachement manuel à un compte local ; seul le premier compte distant est utilisé. |
| 70 | KALIX-F03451–03500 | Synchronisation des soldes | **INCOMPLET** | `lib/pages/banking_page.dart` (`_BankOverviewDialog`), `lib/services/banking/remote_bank_service.dart` (`getOverview`) | Soldes distants affichés à la demande, ni enregistrés ni comparés au solde local. |
| 71 | KALIX-F03501–03550 | Synchronisation des transactions | **INCOMPLET** | `lib/services/banking/remote_bank_service.dart` (`importTransactions`), `lib/services/database_service.dart` (`getBankTransactions`) | Opérations importées dans `bank_transactions` mais **aucun écran ne les lit** (`getBankTransactions` n'est appelé nulle part dans `lib/pages`). |
| 72 | KALIX-F03551–03600 | Transactions en attente bancaires | **INCOMPLET** | `lib/models/banking/bank_transaction.dart` (`BankTransactionStatus.pending`), `lib/services/banking/remote_bank_service.dart` | Statut « en attente » enregistré, jamais affiché ; pas de passage en « comptabilisée ». |
| 73 | KALIX-F03601–03650 | Historique bancaire paginé | **INCOMPLET** | `lib/pages/bank_transactions_review_page.dart` | Corrigé le 2026-12-13 : les opérations importées sont enfin affichées (accepter/ignorer). Pas de pagination : tout l'historique du compte est chargé d'un coup. |
| 74 | KALIX-F03651–03700 | Rapprochement des opérations | **INCOMPLET** | `lib/pages/transactions_page.dart` (case « Rapprochement »), `lib/services/account_service.dart` (`setReconciled`) | Pointage manuel ligne par ligne ; aucun rapprochement relevé ↔ transactions. |
| 75 | KALIX-F03701–03750 | Détection de doublons bancaires | **FAIT** | `lib/services/import_service.dart`, `lib/pages/import_csv_page.dart`, `test/services/import_pipeline_test.dart`, `test/services/csv_edge_cases_test.dart` | Empreintes et « doublons probables » à l'import de fichiers, avec choix de l'utilisateur. Pour GoCardless, empreinte date + montant + libellé (pas d'écran). |
| 76 | KALIX-F03751–03800 | Détection des opérations annulées | **ABSENT** | — | Aucun code. |
| 77 | KALIX-F03801–03850 | Gestion des libellés bancaires | **INCOMPLET** | `lib/models/banking/bank_transaction.dart` (`originalLabel`) | Libellé d'origine conservé en base pour l'import GoCardless, jamais affiché ni modifiable. |
| 78 | KALIX-F03851–03900 | Normalisation des commerçants | **INCOMPLET** | `lib/services/transaction_rule_service.dart` (`normalizeMerchant`), `lib/services/recurring_expense_service.dart` | Normalisation interne, utilisée seulement pour détecter les dépenses récurrentes ; rien à l'écran. |
| 79 | KALIX-F03901–03950 | Gestion des comptes joints | **INCOMPLET** | `lib/models/account.dart` (`AccountType.joint`), `lib/pages/banking_page.dart` | Type « Compte joint » sélectionnable ; aucune notion de co-titulaire. |
| 80 | KALIX-F03951–04000 | Gestion des comptes épargne bancaires | **INCOMPLET** | `lib/models/account.dart` (`AccountType.savings`) | Type local seulement, sans lien bancaire opérationnel. |
| 81 | KALIX-F04001–04050 | Gestion des cartes bancaires | **INCOMPLET** | `lib/pages/wallet_page.dart`, `lib/services/wallet_service.dart`, `lib/models/banking/bank_card.dart` | Fiche « Moyen de paiement (suivi) » dans le Portefeuille ; table `bank_cards` inutilisée par l'UI ; aucun lien carte ↔ compte ↔ opérations. |
| 82 | KALIX-F04051–04100 | Gestion des comptes courants | **INCOMPLET** | `lib/pages/banking_page.dart` (`_addAccount`, bouton « Gérer les comptes »), `lib/pages/accounts_page.dart`, `lib/services/account_service.dart` | Création, consultation, modification, archivage et restauration accessibles depuis l'écran Comptes (**corrigé le 2026-12-13**, testé : `banking_page_test.dart`) ; reste incomplet par rapport à une vraie gestion bancaire (pas de co-titulaire, pas de lien temps réel avec la banque). |
| 83 | KALIX-F04101–04150 | Gestion des comptes à terme | **ABSENT** | — | Aucun type de compte à terme. |
| 84 | KALIX-F04151–04200 | Gestion des crédits bancaires | **INCOMPLET** | `lib/models/account.dart` (`loan`, `creditCard`), `lib/pages/patrimoine_page.dart` (passifs « Prêt », « Crédit ») | Saisie d'un encours ; aucun échéancier, taux ni capital restant dû. |
| 85 | KALIX-F04201–04250 | Gestion des prêts immobiliers | **INCOMPLET** | `lib/pages/patrimoine_page.dart` (passif « Prêt ») | Uniquement un montant de dette générique ; aucun tableau d'amortissement. |
| 86 | KALIX-F04251–04300 | Gestion des découverts | **INCOMPLET** | `lib/services/notification_service.dart` (`checkNegativeBalance`) | La règle d'alerte de solde négatif existe mais n'est appelée nulle part ; pas d'autorisation de découvert par compte. |
| 87 | KALIX-F04301–04350 | Frais bancaires et commissions | **ABSENT** | — | Aucune catégorie ni détection dédiée. |
| 88 | KALIX-F04351–04400 | Intérêts et rémunérations | **ABSENT** | — | Aucun code. |
| 89 | KALIX-F04401–04450 | Relevés bancaires importés | **INCOMPLET** | `lib/pages/import_csv_page.dart`, `lib/services/database_service.dart` (`bank_imports`) | L'import de relevés fonctionne, mais aucun historique des relevés importés (table `bank_imports` jamais lue). |
| 90 | KALIX-F04451–04500 | État de santé des connecteurs | **INCOMPLET** | `lib/pages/bank_provider_page.dart` (« Configurer et tester »), `lib/services/banking/remote_bank_service.dart` (`checkHealth`) | Test de joignabilité ponctuel. Le « Centre de Santé » (`lib/pages/health_center_page.dart`) contrôle les données locales, pas les connecteurs. |
| 91 | KALIX-F04501–04550 | Historique de synchronisation | **INCOMPLET** | `lib/models/banking/bank_connection.dart` (`lastSyncAt`) | Seule la date de dernière synchronisation est conservée. |
| 92 | KALIX-F04551–04600 | Alertes d'indisponibilité bancaire | **ABSENT** | — | Aucun code. |
| 93 | KALIX-F04601–04650 | Comparaison des soldes importés | **ABSENT** | — | Aucun code. |
| 94 | KALIX-F04651–04700 | Import de relevé bancaire CSV | **FAIT** | `lib/pages/import_csv_page.dart`, `lib/services/import_service.dart`, `lib/services/csv_file_service.dart`, `test/services/import_pipeline_test.dart`, `test/services/csv_edge_cases_test.dart` | Sélection de fichier, détection du séparateur, correspondance des colonnes, aperçu, doublons, import chiffré. XLSX également (`lib/services/xlsx_import_service.dart`). |
| 95 | KALIX-F04701–04750 | Import de relevé bancaire OFX | **FAIT** | `lib/services/statement_import_service.dart`, `lib/pages/import_csv_page.dart`, `test/services/statement_import_service_test.dart` | OFX/QFX converti puis même parcours de validation que le CSV. |
| 96 | KALIX-F04751–04800 | Import de relevé bancaire QIF | **FAIT** | `lib/services/statement_import_service.dart`, `test/services/statement_import_service_test.dart` | Même parcours que l'OFX. |
| 97 | KALIX-F04801–04850 | Import de relevé bancaire CAMT | **FAIT** | `lib/services/statement_import_service.dart`, `test/services/statement_import_service_test.dart` | CAMT.053 ; même parcours que l'OFX. |
| 98 | KALIX-F04851–04900 | Import de relevé bancaire PDF avec validation | **ABSENT** | `lib/services/document_service.dart` | Un PDF ne peut être joint que comme justificatif ; aucune extraction d'opérations. |
| 99 | KALIX-F04901–04950 | Export des données bancaires | **INCOMPLET** | `lib/pages/transactions_page.dart` (`_exportCsv`), `lib/services/backup_service.dart` | Export CSV des transactions et sauvegarde complète ; les données bancaires (`bank_transactions`, connexions) ne sont pas incluses dans la sauvegarde. |
| 100 | KALIX-F04951–05000 | Mode multi-banques | **INCOMPLET** | `lib/services/banking/remote_bank_service.dart` (`getConnections`) | Plusieurs connexions possibles en code, un seul connecteur configuré ; jamais essayé en réel. |
| 101 | KALIX-F05001–05050 | Vue consolidée multi-banques | **INCOMPLET** | `lib/services/account_service.dart` (`totalsByCurrency`), `lib/pages/banking_page.dart` | Totaux par devise des comptes locaux ; les données bancaires importées n'y figurent pas. |
| 102 | KALIX-F05051–05100 | Comptes de trésorerie | **INCOMPLET** | `lib/pages/banking_page.dart`, `lib/services/account_service.dart`, `test/services/account_service_test.dart` | Création, liste, recherche, filtre par type, solde calculé ; modification et archivage non accessibles (voir Comptes courants). |
| 103 | KALIX-F05101–05150 | Comptes espèces | **INCOMPLET** | `lib/models/account.dart` (`AccountType.cash`) | Même limite que les comptes de trésorerie. |
| 104 | KALIX-F05151–05200 | Comptes épargne | **INCOMPLET** | `lib/models/account.dart` (`AccountType.savings`), `lib/pages/patrimoine_page.dart` | Même limite ; l'épargne existe aussi en double dans Patrimoine (`finance_entries`), sans lien avec les comptes. |
| 105 | KALIX-F05201–05250 | Comptes de paiement | **ABSENT** | — | Aucun type dédié. |
| 106 | KALIX-F05251–05300 | Comptes virtuels | **ABSENT** | — | Aucun code. |
| 107 | KALIX-F05301–05350 | Cartes de paiement suivies | **INCOMPLET** | `lib/pages/wallet_page.dart`, `lib/models/wallet_card.dart`, `test/services/wallet_service_test.dart` | Fiche de carte (numéro masqué) dans le Portefeuille, sans lien avec les comptes ni les opérations. |
| 108 | KALIX-F05351–05400 | Portefeuilles de liquidités | **INCOMPLET** | `lib/models/account.dart` (`AccountType.cash`) | Couvert seulement par le type « Espèces ». |
| 109 | KALIX-F05401–05450 | Soldes initiaux | **FAIT** | `lib/pages/accounts_page.dart` (`_InitialBalanceDialog`, `_showAddAccountDialog(existing:)`) | Corrigé (doc obsolète) : depuis l'ouverture de `AccountsPage` (2026-12-12), modifier un compte permet de changer son solde initial. |
| 110 | KALIX-F05451–05500 | Ajustements de solde | **ABSENT** | — | Aucun parcours d'ajustement. |
| 111 | KALIX-F05501–05550 | Transferts internes | **FAIT** | `lib/pages/transactions_page.dart` (type « Transfert », compte destinataire), `lib/services/financial_rules.dart`, `test/services/financial_rules_test.dart` | Exclus des revenus et dépenses. |
| 112 | KALIX-F05551–05600 | Transferts planifiés | **INCOMPLET** | `lib/models/recurring_transaction.dart` (`transferAccountId`), `lib/pages/recurring_page.dart`, `lib/services/database_service.dart` (`generateDueRecurringTransactions`) | Constat approfondi le 2026-12-13 : le moteur de génération gère déjà correctement `transferAccountId`, mais l'éditeur ne propose ni Transfert, ni même de **choix du compte source** (`accountId` n'a aucun champ dans `recurring_page.dart`) — un chantier plus large qu'un simple ajout de type. |
| 113 | KALIX-F05601–05650 | Transactions manuelles | **FAIT** | `lib/pages/transactions_page.dart`, `lib/widgets/transaction_quick_sheet.dart`, `lib/services/database_service.dart` | Saisie complète et saisie rapide (⌘N). |
| 114 | KALIX-F05651–05700 | Transactions récurrentes | **FAIT** | `lib/pages/recurring_page.dart`, `lib/services/recurring_rule_service.dart` (`generateDue`), `test/v13_categories_recurring_test.dart` | Règles hebdomadaires/mensuelles/annuelles, génération des échéances à l'ouverture. |
| 115 | KALIX-F05701–05750 | Transactions fractionnées | **ABSENT** | — | Aucun code. |
| 116 | KALIX-F05751–05800 | Transactions remboursées | **FAIT** | `lib/models/transaction.dart` (`TransactionType.refund`), `lib/pages/transactions_page.dart`, `test/pages/transactions_page_refund_test.dart` | Corrigé le 2026-12-13 : l'éditeur propose « Remboursement », affiché comme un revenu (icône, couleur, totaux). |
| 117 | KALIX-F05801–05850 | Remboursements partiels | **ABSENT** | — | Aucun code. |
| 118 | KALIX-F05851–05900 | Dépenses partagées | **ABSENT** | — | Aucun code. |
| 119 | KALIX-F05901–05950 | Remboursements entre personnes | **ABSENT** | — | Aucun code. |
| 120 | KALIX-F05951–06000 | Avances et dettes personnelles | **INCOMPLET** | `lib/pages/patrimoine_page.dart` (passif « Autre dette ») | Montant de dette saisi à la main ; aucun suivi des remboursements. |
| 121 | KALIX-F06001–06050 | Créances personnelles | **ABSENT** | — | Aucun suivi dédié (au mieux un « Autre actif » dans Patrimoine). |
| 122 | KALIX-F06051–06100 | Création de transaction | **FAIT** | `lib/pages/transactions_page.dart` (`_addTransaction`), `test/services/database_service_test.dart` | Montants en centimes, chiffrés au repos. |
| 123 | KALIX-F06101–06150 | Modification de transaction | **FAIT** | `lib/pages/transactions_page.dart` (`_editTransaction`) | — |
| 124 | KALIX-F06151–06200 | Suppression logique de transaction | **FAIT** | `lib/pages/transactions_page.dart` (`_deleteTransaction`), `lib/services/database_service.dart` | Confirmation, corbeille « Supprimées », purge définitive confirmée. |
| 125 | KALIX-F06201–06250 | Restauration de transaction | **FAIT** | `lib/pages/transactions_page.dart` (`_restoreTransaction`) | Depuis le filtre « Supprimées ». |
| 126 | KALIX-F06251–06300 | Duplication de transaction | **FAIT** | `lib/pages/transactions_page.dart` (`_duplicateTransaction`), `test/pages/transactions_page_duplicate_test.dart` | Ajouté le 2026-12-13 : action « Dupliquer » dans le menu de chaque transaction. |
| 127 | KALIX-F06301–06350 | Fractionnement de transaction | **ABSENT** | — | Aucun code. |
| 128 | KALIX-F06351–06400 | Fusion de transactions en doublon | **ABSENT** | — | Les doublons sont seulement écartés à l'import ; aucune fusion. |
| 129 | KALIX-F06401–06450 | Étiquettes de transaction | **ABSENT** | — | Aucun champ étiquette. |
| 130 | KALIX-F06451–06500 | Notes de transaction | **FAIT** | `lib/pages/transactions_page.dart` (champ « Note »), `lib/models/transaction.dart` | Note affichée dans la liste ; peut être rendue obligatoire par catégorie. |
| 131 | KALIX-F06501–06550 | Pièces jointes de transaction | **FAIT** | `lib/pages/transaction_documents_page.dart`, `lib/pages/documents_page.dart`, `lib/services/document_service.dart`, `test/services/document_service_test.dart` | Ajout, aperçu, ouverture, métadonnées, suppression/restauration, SHA-256. Fichiers copiés **en clair** dans le dossier Documents. |
| 132 | KALIX-F06551–06600 | Recherche de transaction | **FAIT** | `lib/pages/transactions_page.dart`, `lib/services/transaction_filter_service.dart`, `test/services/transaction_filter_service_test.dart` | Recherche locale et recherche globale (⌘F). |
| 133 | KALIX-F06601–06650 | Filtres de transaction | **FAIT** | `lib/pages/transactions_page.dart` (`_openAdvancedFilters`), `test/services/transaction_filter_service_test.dart` | Type, catégories, comptes, montant, période. |
| 134 | KALIX-F06651–06700 | Tri des transactions | **FAIT** | `lib/pages/transactions_page.dart` (`TransactionSortField`, `_filteredTransactions`), `test/pages/transactions_page_sort_test.dart` | Corrigé le 2026-12-13 : tri par date, montant ou catégorie (menu « Trier par »), direction inversable. |
| 135 | KALIX-F06701–06750 | Historique des modifications | **ABSENT** | — | Aucun journal des modifications. |
| 136 | KALIX-F06751–06800 | Validation des transactions importées | **FAIT** | `lib/pages/import_csv_page.dart` (aperçu, exclusion de lignes, doublons probables), `lib/services/database_service.dart` (`commitImportPlan`), `test/services/import_pipeline_test.dart` | Rapport final après import. |
| 137 | KALIX-F06801–06850 | Règles automatiques de transaction | **INCOMPLET** | `lib/services/transaction_rule_service.dart`, `lib/pages/import_csv_page.dart` | 5 règles par mots-clés codées en dur, appliquées seulement à l'import ; aucun écran de gestion ; `learnFromCorrection` jamais appelé. |
| 138 | KALIX-F06851–06900 | Détection des abonnements | **FAIT** | `lib/services/recurring_expense_service.dart`, `lib/pages/reports_page.dart`, `lib/pages/ai_page.dart`, `test/services/recurring_expense_service_test.dart` | Dépenses récurrentes détectées à partir des données réelles, affichées dans Rapports et IA. |
| 139 | KALIX-F06901–06950 | Détection des frais récurrents | **FAIT** | `lib/services/recurring_expense_service.dart`, `lib/pages/reports_page.dart` | Même mécanisme que la détection des abonnements. |
| 140 | KALIX-F06951–07000 | Gestion des transactions en attente | **ABSENT** | — | Les transactions locales n'ont pas d'état « en attente ». |
| 141 | KALIX-F07001–07050 | Gestion des transactions annulées | **ABSENT** | — | Aucun code. |
| 142 | KALIX-F07051–07100 | Budgets mensuels | **FAIT** | `lib/pages/budget_page.dart`, `lib/services/budget_service.dart`, `lib/main.dart` (`PeriodState`) | Budget global mensuel appliqué au mois choisi. Montant unique pour tous les mois (pas d'historique par mois). Pas de test dédié à `BudgetService`. |
| 143 | KALIX-F07101–07150 | Budgets hebdomadaires | **ABSENT** | — | Aucun code. |
| 144 | KALIX-F07151–07200 | Budgets annuels | **ABSENT** | — | Aucun code. |
| 145 | KALIX-F07201–07250 | Budgets personnalisés | **ABSENT** | — | Aucune période libre. |
| 146 | KALIX-F07251–07300 | Budgets par catégorie | **FAIT** | `lib/pages/budget_page.dart` (`_editCategoryBudget`), `lib/services/database_service.dart` (`setCategoryBudget`) | Même limite : un montant permanent par catégorie. |
| 147 | KALIX-F07301–07350 | Budgets par compte | **ABSENT** | — | Aucun code. |
| 148 | KALIX-F07351–07400 | Budgets par projet | **ABSENT** | — | Aucun code. |
| 149 | KALIX-F07401–07450 | Budgets partagés | **ABSENT** | — | Aucun code. |
| 150 | KALIX-F07451–07500 | Enveloppes budgétaires | **INCOMPLET** | `lib/pages/budget_page.dart` | Les budgets par catégorie servent d'enveloppes indicatives, sans affectation de fonds ni report. |
| 151 | KALIX-F07501–07550 | Plafonds de dépenses | **INCOMPLET** | `lib/pages/budget_page.dart`, `lib/models/category.dart` (`maxAmountCents`) | Dépassement signalé visuellement ; montant maximal par transaction réglable par catégorie ; aucun plafond bloquant. |
| 152 | KALIX-F07551–07600 | Reports de budget | **ABSENT** | — | Aucun report d'un mois sur l'autre. |
| 153 | KALIX-F07601–07650 | Alertes de dépassement | **FAIT** | `lib/pages/notifications_page.dart`, `lib/services/notification_service.dart` (`checkBudgets`), `lib/pages/budget_page.dart`, `test/services/analysis_services_test.dart` | Alertes dans l'app, calculées à l'ouverture de « Notifications » ; aucune notification système. |
| 154 | KALIX-F07651–07700 | Prévision de fin de mois | **FAIT** | `lib/pages/statistics_page.dart`, `lib/services/statistics_service.dart` (`projectMonth`) | Extrapolation linéaire du mois en cours (Statistiques) ; ignore les récurrences à venir ; aucun test de `projectMonth`. `ForecastService` (page Prévisions) projette le mois suivant par moyenne. |
| 155 | KALIX-F07701–07750 | Catégories principales | **FAIT** | `lib/pages/categories_page.dart`, `lib/services/category_repository.dart`, `test/services/category_service_test.dart` | Catégories par défaut plus création. |
| 156 | KALIX-F07751–07800 | Sous-catégories | **ABSENT** | `lib/models/category.dart` | Aucun champ parent. |
| 157 | KALIX-F07801–07850 | Catégories personnalisées | **FAIT** | `lib/pages/categories_page.dart` (`_addCategory`, `_editCategory`, `_deleteCategory`) | Couleur, icône, règles de validation (montant min/max, note obligatoire, types autorisés). |
| 158 | KALIX-F07851–07900 | Règles de catégorisation | **INCOMPLET** | `lib/services/transaction_rule_service.dart` | Voir Règles automatiques : règles fixes, non modifiables par l'utilisateur. |
| 159 | KALIX-F07901–07950 | Catégorisation assistée | **INCOMPLET** | `lib/services/transaction_rule_service.dart` (`suggestCategory`, `explain`), `lib/pages/import_csv_page.dart` | Suggestion par mots-clés à l'import seulement ; pas d'apprentissage des corrections. |
| 160 | KALIX-F07951–08000 | Historique des catégories | **ABSENT** | — | Aucun code. |

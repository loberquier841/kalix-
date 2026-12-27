# Tests KALIX

## 2026-12-27 — Bridge, bac à sable

- Serveur en ligne : clés acceptées par Bridge (session créée).
- Parcours complet fait par Loïs sur le site avec la banque de test : comptes et opérations de test affichés (constat de Loïs, non revérifié à l'écran par Claude).
- **Non testé** : banque réelle (application Bridge de production requise).

## 2026-12-27 — mise en ligne

- En ligne : inscription, envoi, lecture depuis un second appareil et suppression d'un compte d'essai réussis ; base vide ensuite ; entêtes de sécurité présents.
- `node deploy/web-worker/test/api.test.mjs` : 78 réussis.

## 2026-12-27 (16 h 15) — famille, banque automatique, crypto, automatisations

- `flutter test -j 1` : 757 réussis, 2 ignorés (dont l'essai famille de bout en bout, qui demande le serveur d'essai ; lancé à part : réussi).
- `node deploy/web-worker/test/api.test.mjs` : 76 réussis.
- Constructions réussies : web, APK, Mac (DMG), simulateur iOS, Linux ARM64.
- **Non testé** : vrai Bridge, photo réelle de facture, widgets sur téléphone, flux GitHub `publier.yml`, installation des fichiers.

## 2026-12-27 (15 h) — banque via le serveur, comparateur, factures, widgets

- `flutter test -j 1` : 746 réussis, 1 ignoré. `node deploy/web-worker/test/api.test.mjs` : 65 réussis (dont 5 sur la banque, avec un faux Bridge).
- Constructions réussies : web, APK, Mac (DMG), Linux ARM64 (.deb, .rpm) ; empreintes vérifiées avec `shasum -c`.
- Depuis un navigateur : Open Food Facts, Open Prices et Frankfurter répondent (CORS accepté).
- **Non testé** : vrai Bridge, widgets sur un téléphone, vraie facture PDF d'un fournisseur, installation des fichiers, déploiement du serveur.

## 2026-12-27 — jours 12 à 15, modules au choix

- `flutter analyze` : 0 erreur. `flutter test -j 1` : 735 réussis, 1 ignoré. `node deploy/web-worker/test/api.test.mjs` : 60 réussis.
- Constructions réussies : web, APK, Mac (DMG), simulateur iOS, Linux ARM64 (.deb et .rpm, dans une VM).
- Version web vue dans un navigateur : question d'âge et étape des modules.
- **Non testé** : installation des nouveaux fichiers, vrais appareils, banque réelle, Windows, Linux Intel ou AMD.

## 2026-12-26 — comptes, identité et accès

- `flutter analyze` : 0 erreur. `flutter test` : 611 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- **Non testé sur appareil réel** : biométrie, blocage des captures Android, verrouillage par inactivité, nouveaux écrans au clic.

## 2026-12-16 (suite 3) — trousseau, questionnaire, revue des écrans

- `flutter analyze` : 0 erreur. `flutter test` : 604 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- Sur le Mac réel : après correctif, la clé est dans le trousseau, retirée des préférences, profil et 2 transactions présents en base.
- Écrans principaux rendus en image (test jetable, données de test) et relus.
- **Non testé** : questionnaire au clic dans l'app réelle, synchro entre deux appareils, installation Android.

## 2026-12-16 (suite 2) — sauvegarde automatique, notifications, synchro

- `flutter analyze` : 0 erreur. `flutter test` : 594 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- Le bug « Tout effacer » a été reproduit par un test en échec avant correction. Une sauvegarde automatique a été restaurée en test.
- **Non testé** : au clic (interrupteur, bouton « Annuler »), et entre deux vrais appareils.

## 2026-12-16 (suite) — QIF, abonnements, plafond bloquant

- `flutter analyze` : 0 erreur. `flutter test` : 584 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` relancés.
- Le bug des dates QIF a été reproduit par deux tests en échec avant correction.
- **Non testé** : ces trois écrans au clic ; aucun vrai fichier QIF du Crédit Agricole.

## 2026-12-16 (nuit) — synchro complétée, alertes, étiquettes

- `flutter analyze` : 0 erreur (43 avertissements/infos). `flutter test` : 574 réussis, 1 ignoré. Migration v23 → v24 testée avec un plafond existant.
- Le bug du compte principal a été reproduit par deux tests en échec avant correction.
- **Non testé** : synchro entre deux vrais appareils ; message d'alerte à l'ouverture vu à l'écran.

## 2026-12-16 (soir) — synchro, Ollama, plafonds, accueil

- `flutter analyze` : 0 erreur (43 avertissements/infos). `flutter test` : 565 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- Ollama : un essai réel du fournisseur contre `gemma4:12b` sur le Mac (réponse correcte), test jetable non conservé dans la suite.
- **Non testé** : synchro entre deux vrais appareils (testée en boucle locale et entre deux bases de test), carte de réglage de la synchro au clic, choix du modèle dans l'écran IA au clic.

## 2026-12-16 — remboursements liés, filtre par étiquette, plafonds semaine et année
- `flutter analyze` : 43 signalements, aucune erreur. `flutter test` : 547 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- Migration v17 → v22 testée sur une base contenant des données. `phone_layout_test.dart` étendu à 26 écrans.
- Non fait : essai manuel, essai sur appareils.

## 2026-12-16 — relecture avant essais sur appareils
- `flutter analyze` : 43 signalements, aucune erreur. `flutter test` : 522 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- Nouveaux : `import_update_keeps_tags_test.dart`, `phone_layout_test.dart` (9 écrans + formulaire de transaction, 360×780, police Roboto, débordements), un test de transfert des règles apprises.
- `phone_layout_test.dart` détecte les débordements seulement : il ne remplace pas un essai sur le téléphone.

## 2026-12-16 — budgets automatiques, catégorisation des imports, déchiffrement parallèle
- `flutter analyze` : 43 signalements, aucune erreur. `flutter test` : 510 réussis, 1 ignoré. `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- Nouveaux : `budget_page_auto_create_test.dart`, `import_auto_categorisation_test.dart`, `database_parallel_decode_test.dart` (mêmes transactions en séquentiel et en parallèle).
- Non fait : mesure sur Android, build web, essai manuel.

## 2026-12-16 — remboursement d'une dépense, alertes dans les réglages, soldes
- `flutter analyze` : 43 signalements, aucune erreur. `flutter test` : 502 réussis, 1 ignoré.
- Nouveaux : `transactions_page_partial_refund_test.dart` (3 tests), `settings_page_alerts_test.dart`.
- Performance : sonde ponctuelle non conservée dans la suite (10 000 transactions, Mac, debug), soldes ~2,5 s avant / ~1,0 s après. `getTransactions` complet reste entre 2,5 et 4 s selon les passages : non optimisé.

## 2026-12-16 — compte à terme, conversations IA chiffrées, scénario d'un an
- `flutter analyze` : 43 signalements, aucune erreur. `flutter test` : 498 réussis, 1 ignoré.
- Migration v17 → v20 testée sur une base contenant des données (`database_migration_v17_to_v19_test.dart`).
- Non fait : essai manuel des nouveaux écrans, essai sur appareils.

## 2026-12-16 — transfert Wi-Fi et notifications chiffrées
- `flutter analyze` : 43 signalements, aucune erreur. `flutter test` : 495 réussis, 1 ignoré.
- `flutter build macos --debug` et `flutter build apk --debug` : réussis.
- Non fait : essai entre un vrai Mac et un vrai Android.

## 2026-12-16 — étiquettes, sous-catégories, notifications, questionnaire, appairage, comptes
- `flutter analyze` : 43 signalements, aucune erreur.
- `flutter test` : 487 réussis, 1 ignoré, trois passages complets consécutifs.
- Aucun essai manuel dans l'application, ni sur appareil.

## État de référence mesuré le 2026-12-06
Environnement : Flutter 3.47.7, Dart 3.13.5, macOS 27.2, M2.

| Commit | Commande | Résultat |
|---|---|---|
| `8b39e8d` (HEAD), dans `KALIX/kalix` | `flutter analyze --no-pub` | 335 problèmes, **265 erreurs** |
| `8b39e8d` | `flutter test --no-pub` | **193 réussis, 29 échoués** (27 fichiers ne compilent pas ; 2 échecs `crypto_pairing_service_audit_test`) |
| `b8f688c` (extrait via `git archive` dans un dossier temporaire) | `flutter analyze` | 0 erreur dans `lib/` et `test/` ; 239 erreurs dans `connector/` (sous-paquet sans `pub get`) |
| `b8f688c` | `flutter test` | **322 réussis, 7 échoués** — tous dus à l'extraction partielle : `windows_packaging_test` (×4, `installer/` absent), `backup_interop_test` (×2) et `financial_rules_test` (fixture `../packages/core/...` absente) |

| Copie de travail après correction (2026-12-06, non commitée) | `flutter analyze --no-pub` | **0 erreur, 0 avertissement**, 59 infos |
| Copie de travail après correction | `flutter test --no-pub` | **391 réussis, 0 échec** (fixtures externes présentes car exécuté dans `KALIX/kalix`) |

| Copie `kalix-repo/app` (structure du dépôt GitHub, `flutter pub get` à neuf) | `flutter analyze` / `flutter test` | 0 erreur (59 infos) / **391 réussis, 0 échec** |

| `connector/` (paquet Dart séparé) | `dart analyze` / `dart test` | Aucun problème / **19 réussis** |

| `kalix-repo/app` après retrait de `flutter_llama` (DEC-024) | `flutter analyze` / `flutter test` | 0 erreur / **389 réussis, 0 échec** (les 2 tests du fichier d'inférence réelle sont archivés) |
| `kalix-repo/app` | `flutter build apk --release` / `flutter build macos --release` | réussis : APK 64,9 Mo, KALIX.app 58,1 Mo |

**Référence actuelle : 389 tests verts** (391 avant le retrait de `flutter_llama`). Ancienne référence : 391 tests verts, identique dans `KALIX/kalix` et dans `kalix-repo/app`. Les chiffres historiques (181, 331, 363, 212) proviennent d'états antérieurs et ne sont pas des références.

## Mesure du 2026-12-15 (website-src, assistant IA embarqué — DEC-038)
- Commande : `cd website-src && node build-all.mjs && node tests/verify.mjs`, puis essai réel dans un navigateur avec WebGPU (serveur statique local sur `website/`, pas de serveur Cloudflare donc la CSP réelle n'était pas appliquée dans cet essai — à revérifier une fois déployé).
- `build-all.mjs` / `tests/verify.mjs` : identique à la mesure précédente, **138 pages, 0 erreur**.
- **Testé réellement, de bout en bout** : clic sur « Essayer la recherche intelligente (bêta) » → téléchargement effectif du modèle `SmolLM2-360M-Instruct` depuis `esm.run`/Hugging Face, mis en cache par le navigateur (rechargement de page : réactivation quasi instantanée). Question réelle (« Est-ce que mes données bancaires sont sécurisées ? ») → réponse correcte sur le fond, ancrée dans le vrai contenu de la page Confidentialité et sécurité, source citée. Question hors sujet (« Quel temps fait-il à Paris ? ») → **bloquée plus de 40 s sans réponse avant correctif** (bug, voir `docs/KNOWN_ISSUES.md`) ; après ajout d'un délai de 20 s, la même question bascule proprement sur la recherche classique.
- **Non testé** : comportement réel sur un navigateur sans WebGPU (doit rester invisible/retomber sur la recherche classique — vérifié dans le code, pas en conditions réelles faute d'un tel navigateur ici), le poids exact téléchargé (non mesuré en octets), la CSP réelle une fois servie par Cloudflare Pages (le serveur de test local n'envoie aucun en-tête CSP).

## Mesure du 2026-12-15 (website-src, site statique)
- Commande : `cd website-src && node build-all.mjs && node tests/verify.mjs`.
- Résultat : `build-all.mjs` → 18 pages générées dans `dist/`, overlay v2 appliqué, 7 pages modifiées / 166 entrées d'index, `faq-index.json` 295 entrées (9 langues), 80 simulateurs / 1188 exécutions (8 « PROBLÈMES » signalés — ce sont des garde-fous attendus sur des valeurs limites : capital/prix à 0, âges incohérents, pas des bugs). `tests/verify.mjs` : **138 pages vérifiées, 163 fichiers, 0 erreur** (liens, ancres, marque, ids, images, boutons, CSP inline).
- Vérifié en direct dans le navigateur (serveur statique local sur `website/`) : curseur personnalisé (étirement selon la vitesse, pulse au clic), indicateur de saisie de l'assistant, réponse alternative affichée, aperçu du tableau de bord d'accueil (compact, sans débordement de texte).

## Mesure du 2026-12-12 (phase 2, KALIX Web, non commité)
- `flutter analyze` : 0 erreur. `flutter test` : **399 réussis, 0 échec** (+1 : feuille de saisie rapide).
- Essai réel dans le navigateur intégré (Chromium, bureau, https non requis en local) : démarrage, onboarding 6 étapes, tableau de bord, ouverture du formulaire d'ajout, persistance du profil après rechargement ; entêtes CSP strictes appliquées (aucune ressource externe).
- **Non testé** : enregistrement d'une opération jusqu'au bout, téléphone/tablette/Safari/Firefox, hors ligne, import CSV, déploiement Workers réel (`wrangler dev` ne démarre pas dans l'environnement d'essai : logique du Worker vérifiée par simulation seulement), service worker Flutter.

## Mesure du 2026-12-12 (phase 1 sécurité, copie de travail non commitée)
- `flutter analyze` (dans `app/`) : 0 erreur (58 avertissements/infos préexistants).
- `flutter test` : **398 réussis, 0 échec** (389 avant + 9 de `security_fail_closed_test.dart`). Premier passage : 19 échecs `KEYSTORE_NOT_CONFIGURED` dans 4 fichiers qui dépendaient de l'ancienne clé éphémère (S2) ; corrigés en installant `MemoryKeyStore`.
- Non testé : comportement réel sur appareil (Keychain/Keystore en panne), builds natifs.
- Essai Flutter Web sur copie : `flutter build web --release` réussi (24 s) ; démarrage navigateur en échec (page blanche). Voir `docs/WEB_APP_STUDY.md` §10.

## Organisation
57 fichiers dans `kalix/test/` : services (crypto, sécurité, sauvegarde, import CSV/XLSX/relevés, règles financières, budgets, objectifs, prévisions, IA, banque, synchro), migrations (v13, money, legacy), isolation des données, pages (sécurité, banque), packaging Windows.
`local_ai_real_inference_test.dart` est sauté sans fichier GGUF.

## Dépendances des tests
- Fixtures de parité et de sauvegarde copiées depuis l'ancien Core TypeScript dans `app/test/fixtures/` (2026-12-06).
- `test/packaging/windows_packaging_test.dart` lit `../installer/windows/` et `../docs/INSTALL_WINDOWS.md`, `../docs/WINDOWS_BUILD.md` : lancer les tests depuis `app/`.
- `test/services/ai/local_ai_real_inference_test.dart` est sauté sans fichier GGUF local.

## Règles
- Toute correction ajoute ou ajuste un test.
- Avant de déclarer une tâche terminée : `flutter analyze` (0 erreur) et `flutter test` (tout vert), résultats consignés ici.
- Les tests manuels sur appareil (Redmi Note 14, Mac M2) sont consignés avec date et version.

## API de comptes (2026-12-12)
`SQLITE_FROM=<dossier avec better-sqlite3> node deploy/web-worker/test/api.test.mjs` → **28/28 réussis** (inscription, connexion, limitation des tentatives, conflit de synchro, révocation, clé de secours, suppression, 503 sans base). Non testé : D1 réel Cloudflare, runtime Workers, client Flutter.

## Client de compte (2026-12-12)
`flutter analyze` : 0 erreur ; `flutter test` : 401 réussis (dont chiffrement et clé de secours). Essai complet **client Dart ↔ vraie API (Node + SQLite)** réussi avec `KALIX_CLOUD_TEST_URL=http://localhost:8787` (inscription, doublon refusé, envoi/récupération, conflit, appareils, mot de passe perdu via clé de secours, suppression). **Non vérifié** : affichage de la page « Compte KALIX » dans le navigateur (clics sur le canevas Flutter non fiables dans l'outil d'essai), D1 réel, téléphone réel.

## Jour 1 — reprise (2026-12-26)
- `flutter analyze` : **0 erreur** (infos seulement + 1 warning préexistant `_rollback` dans `lib/core/module_registry.dart`, fichier non touché).
- `flutter test -j 1` : **616 réussis, 1 ignoré, 0 échec.**
- `flutter test` (parallèle par défaut) : fait apparaître une course connue de `sqflite_common_ffi` (isolate FFI de base partagé par le processus) — quelques tests widget tombent par intermittence avec « This database has already been closed ». Reproductible avec des fichiers de test non modifiés aujourd'hui et aux bases pourtant isolées ; ce n'est pas un défaut du code applicatif. **Lancer la suite en série : `flutter test -j 1`.**
- Couvre : questionnaire d'accueil (Lot 4), PIN/mot de passe Argon2id (Lot 21, `security_service_test.dart`), justificatifs chiffrés au repos + effacement des tickets temporaires (Lot 23, `document_service_test.dart`).
- **Non testé sur appareil** : biométrie, blocage de capture Android, verrouillage par inactivité, rendu du questionnaire sur mobile/desktop réels.

## Linux (2026-12-26) — Ubuntu 24.04 arm64 en machine virtuelle, Flutter 3.47.7
- `flutter build linux --debug` : échouait (le runner appelait des fonctions GTK 4) ; corrigé, **réussi** (`build/linux/arm64/debug/bundle/kalix`). Le déplacement de fenêtre par le fond et la mémorisation de sa taille, écrits en GTK 4, sont retirés.
- `flutter test -j 1` : 618 réussis, 1 ignoré, 4 échecs dus à la copie partielle du dépôt (dossiers `installer/`, `docs/` absents) ; `flutter test test/packaging` avec ces dossiers : 6/6 réussis.
- Essai à l'écran virtuel (Xvfb + trousseau temporaire) : questionnaire d'accueil avec PIN, tableau de bord, redémarrage → écran verrouillé, déverrouillage par PIN : réussi.
- **Non testé** : PC Linux réel, x86_64, biométrie, paquets DEB/RPM/Flatpak/AppImage.

## Deux appareils (2026-12-26)
Deux clients `KalixCloudService` contre `deploy/web-worker/src/api.js` lancé en local (SQLite) : la connexion du 2e déclenche « Nouvel appareil connecté » sur le 1er ; après déconnexion à distance, sa synchro est refusée. Réussi. Non testé : deux appareils physiques.

## 2026-12-27 — toutes plateformes (émulateurs, simulateurs, machine virtuelle)
| Plateforme | Essai | Résultat |
|---|---|---|
| iOS (simulateur iPhone 18 Pro) | verrou, Face ID simulé, menu, Compte KALIX | réussi |
| Android (émulateur) | tableau de bord, Compte KALIX, Sécurité, création PIN, redémarrage, déverrouillage | réussi |
| Web (servi en local) | accueil avec mot de passe, rechargement, déverrouillage | réussi |
| macOS | build release, DMG vérifié, lancement 20 s | démarre ; demande système affichée, écran non vérifié |
| Linux (Ubuntu virtuel arm64) | paquet .deb installé, PIN, tableau de bord | réussi |
| Windows | — | non testé (pas de PC) |

Constat : le serveur par défaut `kalix-app.loberquier.workers.dev` répond « comptes non installés » : la connexion au compte ne marche pas tant que la version « App + comptes » n'est pas déployée.
Aucun appareil physique.

## 2026-12-27 (suite)
- APK release obfusqué (émulateur) : lancement, création du PIN, verrouillage, déverrouillage, capture d'écran noire (bloquée). Délai de reverrouillage, presse-papiers et biométrie Android non essayés.
- Trouvé et corrigé : « Retirer le PIN » ne redemandait pas le code (correctif non rejoué sur appareil).
- Ajouts : dépôt d'un relevé sur la zone centrale de la fenêtre (desktop, geste non essayé à la main) ; rien ne s'ouvre app verrouillée ; clic droit sur une opération (test widget).

## 2026-12-27 — app Mac à l'écran (build release)
- Trouvé et corrigé : une exception au lancement (`super.applicationDidFinishLaunching`) supprimait les menus français, le menu du Dock et le canal natif vers Flutter. Après correction : aucune exception, menu « Aller » présent avec ses 16 entrées.
- Trouvé et corrigé : les boutons de fenêtre recouvraient le logo de la barre latérale (correctif non revu à l'écran).
- Non vérifié : navigation par le menu, Dock, plein écran, raccourcis (app en attente d'une demande système).

## 2026-12-27 — derniers correctifs
- Mac (build release, à l'écran) : accueil, logo dégagé, menu « Aller » (Documents, Sécurité, Compte KALIX), « Fichier > Nouvelle transaction » : réussi. Dock, plein écran et dépôt à la souris non essayés.
- Messages d'erreur rendus lisibles (43 endroits) et textes sans jargon.
- Paquets reconstruits : DMG, APK, web, iOS simulateur, .deb et .rpm (arm64). Les paquets Linux reconstruits n'ont pas été relancés.
- « Ouvrir avec KALIX » sur un CSV (Mac, app déjà ouverte) : l'aperçu d'import s'ouvre. Fichier ouvert alors que l'app est fermée : non traité.
- Android (émulateur, APK release reconstruit) : lancement et accueil, aucune erreur fatale. Linux (.deb reconstruit) : lancement, écran verrouillé. Connecteur Bridge : 13 tests unitaires passent ; parcours avec le bac à sable non fait (identifiants requis).
- Ouverture d'un CSV avec KALIX : Android (émulateur, app fermée) et Linux (argument au lancement, repris après le PIN) : aperçu d'import affiché. Suite : 640 réussis, 1 ignoré. Position de fenêtre Mac : non essayée.
- Android (émulateur) : relevé reçu par « Partager » et demande du widget (nouvelle dépense) affichés ; la demande d'autorisation de notification apparaît. Partage d'un export, ouverture sur iPhone, widget posé sur l'écran d'accueil et notification reçue : non essayés.

## 2026-12-27 — jours 3 à 6 (parties faisables sans matériel ni identifiants)
- `flutter analyze` : 0 erreur, 55 remarques déjà présentes. `flutter test -j 1` : 674 réussis, 1 ignoré.
- Migrations v24 → v25 → v26 testées sur des données existantes (tests automatiques).
- Paquets construits : APK, iOS simulateur, web, macOS + DMG (non lancé), Linux .deb et .rpm (arm64, non relancés).
- Émulateur Android : APK installé par-dessus l'ancienne version, lancement, page Comptes, total, fiche d'un compte (Ajuster le solde, découvert). Trouvé et corrigé : solde initial affiché en centimes bruts.
- Simulateur iOS : nouvelle version installée par-dessus, lancement jusqu'à l'écran verrouillé ; rien d'essayé après.
- Les nouveaux écrans (prêts, dettes, enveloppes, plafonds par compte ou projet, fusion, séparation, historiques) ne sont pas essayés à l'écran.

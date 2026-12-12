# Tests KALIX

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

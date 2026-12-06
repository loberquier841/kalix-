# KALIX — Rapport final d'audit et de modernisation

Date : 22 novembre 2026  
Dépôt : `/Users/loisberquier/KALIX`  
Application : `/Users/loisberquier/KALIX/kalix`  
Checkpoint Git : `b8f688c54bc2c71621f3feb4cad8325621cb7528` — inchangé. Aucun commit, push, tag, reset, clean, ni suppression de fichiers `.backup` / `*.before_*` / sauvegardes.

---

## 1. État réel avant intervention

- `flutter analyze --no-pub` : **18 erreurs**.
- `flutter test --no-pub` : **323 réussis, 3 échecs au chargement**.
- Page IA : sections analyses remplacées par `const SizedBox()` ; service déterministe présent mais non exposé.
- Import : pas de parser XLSX réel malgré la déclaration `xlsx` ; dédup sensible au contexte ; pas de rapport final explicite.
- Sauvegarde : format v3 avec `schemaVersion = 13` alors que la base est en 15 ; `finance_entries` absent ; restauration basée sur `ConflictAlgorithm.replace`.
- Banque : erreurs de compilation initiales ; connecteur self-hosté et statuts honnêtes à consolider.
- Config plateforme : `INTERNET` Android, `network.client` macOS et exception ATS iOS absents/incomplets.
- Aucun GUI/simulateur disponible : aucune vérification visuelle possible.

## 2. Problèmes constatés

1. Blocage compile initial et tests en échec.
2. Import non professionnel : absence de choix de feuille XLSX, aperçu insuffisant, pas de sélection/confirmation fiable.
3. Risque de données : restauration pouvant écraser silencieusement des ID existants.
4. Incohérence schéma sauvegarde/base et omission du patrimoine Finance 360.
5. Gemini sans validation d'endpoint ; risque d'envoi vers HTTP public.
6. IA(page) vide à l'écran malgré un moteur déterministe réel.
7. Navigation/startupincorrects : thème non chargé, index de pages erronés, chemin DB erroné dans les paramètres, recherche globale non câblée.
8. Grafique du tableau de bord : jours sans opération absents du graphe.
9. Documentations antérieures avec affirmations non vérifiées (builds, tests, IA locale, banque).

## 3. Fonctionnalités améliorées

- **Compilation/tests** : 0 erreur d'analyse ; 352 tests passent.
- **Sécurité plateforme** : permissions réseau ajoutées sur Android/macOS et exception ATS locale iOS.
- **Navigation** : `AppearanceService.instance.load()` au démarrage ; index corrigés ; recherche globale vers `TransactionsPage(initialQuery: ...)`.
- **Dashboard** : toutes les dates de la période sont présentes, avec zéro pour les jours sans mouvement.
- **Paramètres** : chemin de base affiché `kalix.db`.
- **IA** : page entièrement remplie avec analyses déterministes réelles et actions de navigation.
- **Banque** : flux existant consolidé, sans faux statut ; fournisseurs non implémentés refusés explicitement.

## 4. Nouveaux écrans

Aucun nouvel écran n'a été créé. Les écrans existants ont été améliorés :

- `lib/pages/ai_page.dart` : sections santé, statistiques/comparaison, budget, insights, catégories, récurrentes, simulateur d'épargne, notice « moteur local déterministe ».
- `lib/pages/import_csv_page.dart` : titre/interface CSV/XLSX, choix de feuille, source affichée, aperçu et confirmation renforcés.
- `lib/pages/backups_page.dart` : aperçu de restauration avec collisions et case « remplacer » désactivée par défaut.
- `lib/pages/banking_page.dart`, `lib/pages/bank_provider_page.dart` : flux bancaire existant maintenu et vérifié.
- `lib/main.dart` : startup, navigation, recherche, restauration avec aperçu/confirmation.

## 5. Animations et design

- Aucune nouvelle animation personnalisée n'a été ajoutée pendant ce lot.
- Les transitions Material existantes restent en place.
- Dette de design identifiée : appels dépréciés (`Radio.groupValue`, `withOpacity`, `TextFormField.value`), composants dupliqués, accessibilité à auditer.
- Aucune capture d'écran ni test visuel n'ayant été possibles, aucune amélioration visuelle n'est revendiquée au-delà de la structure des widgets.

## 6. Import / export

### Réellement implémenté
- `XlsxImportService` (nouveau) : lecture ZIP/XLSX avec `archive` + `xml`, liste des feuilles, conversion de la feuille choisie en CSV, gestion des chaînes partagées/inlines, colonnes de date détectées par en-tête, garde-fou 100 Mo après décompression.
- `CsvFileService` : sélecteur CSV/TXT/OFX/QIF/XML/XLSX, lecture des octets, conversion explicite ; refus d'une conversion silencieuse si plusieurs feuilles.
- `ImportCsvPage` : choix de feuille via dialogue, aperçu du mapping, sélection de lignes, confirmation, rapport final `ImportCommitResult`.
- `ImportService` : fingerprint canonique basé sur `amountCents`, contexte de dédup propagé après changement de mapping.
- Sauvegarde/export JSON `.tenabackup`, chiffrée (clé locale ou phrase de passe), avec checksum SHA-256.
- Export CSV existe dans `DatabaseService`.

### Limites
- Aucun export XLSX/PDF dédié vérifié dans ce lot.
- Les formats OFX/QIF/CAMT passent par `StatementImportService` et sont convertis avant analyse.

## 7. Banque

- Fournisseur choisi explicitement dans `BankProviderPage`.
- GoCardless seul fournisseur implémenté ; Powens et Enable Banking affichent « En préparation » et sont refusés à la configuration.
- Connecteur distant auto-hébergé, URL HTTPS validée ; health check sans donnée bancaire.
- Aucun mot de passe bancaire, secret fournisseur ou jeton API stocké dans Flutter.
- Consentement explicite dans l'application puis ouverture du lien officiel via le navigateur externe.
- Statut calculé depuis la réponse du connecteur (`LN`, `EX`, `SU`, `RJ`, `UA`) ; aucun faux « connecté ».
- Import des opérations dans le relevé bancaire local (`bank_transactions`) avec fingerprints, pas dans les transactions budgétaires.
- Renouvellement/actualisation (`refreshSession`), aperçu des soldes et révocation (`disconnect`) présents.
- Limite : retour deep-link automatique non implémenté ; la vérification est manuelle via le bouton d'actualisation.

## 8. IA

- Moteur déterministe (`AiAnalysisService`, `InsightService`, `ReportService`) source de vérité pour tous les chiffres.
- `AiPage` affiche uniquement des données calculées ; absence de données signalée sans invention.
- `NoOpAiProvider` et outils locaux déterministes conservés.
- Gemini optionnel, consent-based, `validateBaseUrl` refuse HTTP public et accepte uniquement HTTPS (sauf proxy local explicite) ; erreur dédiée `codeInsecureEndpoint`; la clé API n'apparaît jamais dans les messages d'erreur.
- Aucun runtime ONNX/TFLite/llama.cpp et aucun modèle Qwen/Gemma embarqué : `LocalAiService.installModel` ne marque pas un modèle « prêt » sans fichier réel.
- Aucune affirmation d'inférence locale réelle n'est faite.

## 9. Fichiers modifiés ou créés

### Code modifié pendant cette intervention
- `kalix/lib/main.dart`
- `kalix/lib/models/backup_models.dart`
- `kalix/lib/models/finance_entry.dart`
- `kalix/lib/pages/ai_page.dart`
- `kalix/lib/pages/backups_page.dart`
- `kalix/lib/pages/import_csv_page.dart`
- `kalix/lib/pages/settings_page.dart`
- `kalix/lib/pages/transactions_page.dart`
- `kalix/lib/services/ai_provider.dart`
- `kalix/lib/services/backup_service.dart`
- `kalix/lib/services/banking/remote_bank_connector.dart`
- `kalix/lib/services/banking/remote_bank_service.dart`
- `kalix/lib/services/csv_file_service.dart`
- `kalix/lib/services/database_service.dart`
- `kalix/lib/services/gemini_ai_provider.dart`
- `kalix/lib/services/import_service.dart`
- `kalix/android/app/src/main/AndroidManifest.xml`
- `kalix/ios/Runner/Info.plist`
- `kalix/macos/Runner/DebugProfile.entitlements`
- `kalix/macos/Runner/Release.entitlements`

### Nouveaux fichiers
- `kalix/lib/services/xlsx_import_service.dart`
- `kalix/test/services/xlsx_import_service_test.dart`

### Tests modifiés
- `kalix/test/services/backup_service_test.dart`
- `kalix/test/services/gemini_ai_provider_test.dart`
- `kalix/test/services/import_pipeline_test.dart`

### Documentation
- `docs/KALIX_COMPLETE_AUDIT.md` : réécriture complète sur la base du code réel.
- `docs/AI_BANKING_ARCHITECTURE.md` : corrections des affirmations IA/banque/import.
- `docs/KALIX_FINAL_REPORT.md` : présent rapport.

> D'autres fichiers (icônes, `apps/web/tsconfig.tsbuildinfo`, nombreux fichiers `.backup` / `*.before_*`, documents bureautiques, dossiers `release/`) étaient déjà modifiés ou non suivis dans l'arbre de travail. Ils n'ont pas été supprimés ni écrasés.

## 10. Tests réussis / échecs

### État initial
- `flutter analyze --no-pub` : 18 erreurs.
- `flutter test --no-pub` : 323 réussis, 3 échecs au chargement.

### État final
- `flutter analyze --no-pub` : **0 erreur**, 31 avertissements/informations (`EXIT=1` uniquement à cause des diagnostics noninhibants).
  - Log : `/private/var/folders/y1/v13p6yxd6cvd_86fdq11prk40000gp/T/opencode/kalix_analyze_final.log`
- `flutter test --no-pub` : **EXIT=0 — 352 All tests passed!**
  - Log : `/private/var/folders/y1/v13p6yxd6cvd_86fdq11prk40000gp/T/opencode/kalix_tests_after_batch2b.log`
- Tests ciblés notables :
  - import pipeline : 15 réussis ;
  - XLSX : 3 réussis ;
  - Gemini (dont validation endpoint) : réussis ;
  - sauvegarde/restauration : 27 réussis ;
  - v13 catégories/récurrences : 9 réussis.

Aucun test n'échoue à l'état final. Les échecs intermédiaires ont été corrigés (notamment collision de restauration sur données de seed identiques).

## 11. Builds et vérifications effectués

- Analyse statique Flutter : effectuée, 0 erreur.
- Suite de tests Flutter : effectuée, 352 réussis.
- Vérifications ciblées de logique : import, XLSX, sauvegarde, Gemini, IA.
- **Aucun build release** (`flutter build ...`) n'a été exécuté pendant cette intervention.
- **Aucun lancement GUI, simulateur ou appareil** n'a été effectué : pas de preuve visuelle, pas de validation platforme réelle.
- Aucun typecheck/test TypeScript relancé dans ce lot.

## 12. Tâches restantes

### P0
- Aucune bloquante connue. Préserver les invariants : pas d'écrasement silencieux, pas de secret dans le client, montants en centiers.

### P1
- Validation GUI/simulateur : navigation, import XLSX multi-feuilles, aperçu de restauration.
- Test de bout en bout du connecteur bancaire avec un serveur auto-hébergé réel : health, consentement, refresh, révocation.
- Finaliser/valider export PDF et notifications OS selon le cahier des charges.

### P2
- Refonte design system et animations cohérentes.
- Accessibilité : focus, contrastes, libellés, tailles dynamiques.
- Nettoyage progressif des avertissements de dépréciation.

### P3
- Intégrer un vrai runtime d'inférence local avant d'afficher un modèle prêt.
- Ajouter un retour deep-link bancaire optionnel ; ne pas brancher Powens/Enable Banking sans connecteurs réels.
- Builds release et tests appareils Android/iOS/macOS/web dans un environnement adapté.

---

**Conclusion** : l'application est compile-safe et test-stable, avec des flux critiques désormais fondés sur du code réel et vérifié. Les limites principales sont l'absence de validation visuelle/appareil et l'absence de runtime IA local réel, toutes deux explicitement documentées plutôt que simulées.

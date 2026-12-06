# KALIX — Audit complet, code-grounded

Date : 22 novembre 2026  
Périmètre : dépôt `/Users/loisberquier/KALIX`, application Flutter `kalix/`.  
État Git : checkpoint `b8f688c54bc2c71621f3feb4cad8325621cb7528` intact ; aucun commit, push, tag, reset, clean ni suppression de sauvegarde n'a été effectué.

> Ce document remplace une version antérieure inexacte qui annonçait « 0 erreur », « 311 tests réussis » et des builds macOS/web vérifiés. Les chiffres ci-dessous sont ceux réellement observés dans cet environnement.

## 1. État initial réel (avant corrections)

| Vérification | Résultat observé | Preuve |
|---|---|---|
| `flutter analyze --no-pub` | 18 erreurs | `kalix_analyze_initial.log` |
| `flutter test --no-pub` | 323 tests réussis, 3 échecs au chargement | `kalix_tests_initial.log` |
| IA | Page `ai_page.dart` avec sections `const SizedBox()` ; service déterministe présent mais peu/ pas exposé | code source |
| Import | CSV/OFX/QIF/CAMT partiells ; XLSX déclaré dans le modèle sans parser réel | `bank_import.dart`, absence de service XLSX |
| Sauvegarde | Format v3 mais `schemaVersion = 13` alors que la base est en 15 ; `finance_entries` absent ; restauration par `ConflictAlgorithm.replace` | `backup_models.dart`, `backup_service.dart`, `database_service.dart` |
| Banque | Erreurs de compilation initiales ; flux self-hosté partiellement présent mais à consolider | logs initiaux + code |
| Config plateforme | Permissions réseau absentes/incomplètes (Android INTERNET, macOS network client, ATS iOS local) | manifests/entitlements/Info.plist |

Aucune capture d'écran ni lancement GUI n'a été effectué : aucun simulateur/appareil n'était disponible. Toute affirmation visuelle serait fausse.

## 2. Inventaire des écrans Flutter

Légende : **Fonctionne** = le flux principal est réel et testé ou vérifié dans le code ; **Partiel** = existe mais incomplet ou non vérifié de bout en bout ; **Améliorable** = fonctionne mais dette de UX/design/accessibilité ; **Manquant** = pas d'implémentation réelle.

| Écran | Fichier | État | Observations |
|---|---|---|---|
| Accueil / tableau de bord | `lib/main.dart` | Fonctionne / Améliorable | Navigation corrigée, graphe journalier comble les jours manquants, recherche globale ouvre `TransactionsPage(initialQuery:)`. Personnalisation des widgets non faite. |
| Comptes | `pages/accounts_page.dart` | Fonctionne | CRUD local via services. |
| Banque / comptes bancaires | `pages/banking_page.dart` | Fonctionne / Partiel | Comptes locaux + connecteur GoCardless optionnel, consentement, refresh, overview, import dans le relevé bancaire, révocation. Retour deep-link automatique absent. |
| Fournisseur bancaire | `pages/bank_provider_page.dart` | Fonctionne | Choix explicite ; GoCardless disponible, Powens/Enable Banking « En préparation » et refusés à la configuration. |
| Transactions | `pages/transactions_page.dart` | Fonctionne / Améliorable | Recherche, filtres, édition. Quelques avertissements de dépréciation Widget (`value`). |
| Budgets | `pages/budget_page.dart` | Fonctionne | Budgets catégoriels et global. Alertes non implémentées. |
| Catégories | `pages/categories_page.dart` | Fonctionne | Catégories enrichies chiffrées. Fusion/sous-catégories absentes. |
| Objectifs | `pages/goals_page.dart` | Fonctionne | Objectifs locaux. Contributions automatiques non faites. |
| Prévisions | `pages/forecast_page.dart` | Partiel | Service de prévision présent ; scénarios utilisateur limités. |
| Patrimoine | `pages/patrimoine_page.dart` | Fonctionne | Finance 360 locale, centimes entiers, désormais couverte par la sauvegarde. |
| Documents | `pages/documents_page.dart`, `pages/transaction_documents_page.dart` | Fonctionne | Pièces jointes locales, export/import dans sauvegarde. Aperçu PDF avancé non vérifié. |
| Notifications | `pages/notifications_page.dart` | Partiel | Notifications locales ; notifications OS natives non vérifiées. |
| Rapports | `pages/reports_page.dart` | Partiel | Rapports locaux ; export PDF à confirmer/finaliser. |
| Statistiques | `pages/statistics_page.dart` | Fonctionne / Améliorable | Graphiques réels ; appels `withOpacity` dépréciés. |
| Sauvegardes | `pages/backups_page.dart` | Fonctionne | Aperçu avant restauration, collisions visibles, remplacement explicite, sauvegarde de secours avant écriture. |
| Paramètres | `pages/settings_page.dart` | Fonctionne | Chemin DB corrigé (`kalix.db`). |
| Préférences | `pages/preferences_page.dart` | Fonctionne | Préférences locales sûres. |
| Sécurité | `pages/security_page.dart`, `pages/lock_screen.dart` | Fonctionne | PIN, biométrie (quand disponible), verrouillage. SQLCipher absent (chiffrement applicatif présent). |
| IA | `pages/ai_page.dart` | Fonctionne | Sections réelles : santé, comparaison, budget, insights, catégories, récurrentes, simulateur, notice moteur local. Aucun LLM local exécutable. |
| Import CSV/XLSX | `pages/import_csv_page.dart` | Fonctionne | Sélection de fichier, feuille XLSX explicite, aperçu, mapping, sélection de lignes, confirmation, rapport final. |
| Onboarding | `pages/onboarding_page.dart` | Fonctionne | Parcours guidé ; avertissements Radio dépréciés. |
| Profil | `pages/profile_page.dart` | Partiel | Profil local ; multi-profils complet non vérifié. |
| Récurrences | `pages/recurring_page.dart` | Fonctionne | Génération déterministe, sans doublon. |
| Paywall | `pages/paywall_page.dart` | Partiel | Écran présent ; offres/abonnement réels non vérifiés. |
| Modules | `pages/app_module_page.dart` | Améliorable | Registre de modules ; personnalisation limitée. |

## 3. Inventaire des services

| Service / domaine | État | Observations |
|---|---|---|
| `DatabaseService` | Fonctionne | SQLite local, schéma 15, migrations, montants entiers en centimes, scope `userId`, chiffrement applicatif. |
| `ImportService` | Fonctionne | Fingerprint canonique `amountCents`, propagation du contexte de dédup, rapport d'import. |
| `StatementImportService` | Fonctionne | OFX/QIF/CAMT et relevés texte convertis en CSV avant analyse. |
| `XlsxImportService` | Fonctionne (nouveau) | ZIP/XLSX lu via `archive`/`xml`, feuilles listées, conversion CSV, dates converties uniquement sur colonnes intitulées « date », garde-fou 100 Mo. |
| `CsvFileService` | Fonctionne | Sélecteur CSV/TXT/OFX/QIF/XML/XLSX, décodage UTF-8, conversion déléguée. |
| `BackupService` | Fonctionne | v3, SHA-256, chiffrement local ou phrase de passe, validation avant écriture, aperçu collisions, restauration non destructive par défaut, couverture schéma 15 + `finance_entries`. |
| `CryptoService` / `SecureKeyStore` | Fonctionne | Clé locale, AES-GCM ; SQLCipher non implémenté. |
| `SecurityService` | Fonctionne | PIN/biométrie. |
| `AppearanceService` | Fonctionne | Chargé au démarrage (`load()`), thème clair/sombre/système. |
| Services financiers (account, budget, goal, category, recurring, finance360, report, statistics, forecast) | Fonctionne | Sources déterministes, pas de données inventées. |
| `AiAnalysisService` / `InsightService` | Fonctionne | Chiffres calculés depuis la base ; absence de données signalée. |
| `AiProviderFactory` / `GeminiAiProvider` | Fonctionne / Partiel | Gemini optionnel, consent-based, validation HTTPS (HTTP local autorisé seulement), erreurs sans clé API. OpenAI/Claude non implémentés. |
| `LocalAiService` / `ai_tools.dart` | Partiel / Manquant | Contrat local et outils déterministes présents ; aucun runtime ONNX/TFLite/llama.cpp ni modèle intégré. `installModel` ne marque pas « prêt » sans fichier réel. |
| `RemoteBankConnector` / `RemoteBankService` | Fonctionne | GoCardless self-hosté, URL HTTPS validée, health check, sessions, statut issu du connecteur, import relevé bancaire, refresh, révocation. Aucun secret fournisseur dans Flutter. |
| `BankProviderRegistry` | Fonctionne | Statut réel des fournisseurs ; Powens/Enable Banking non implémentés. |
| `NotificationService`, `PaymentService` | Partiel | Présents ; intégration OS/paiement non vérifiée. |

## 4. Problèmes corrigés (P0)

1. **Compilation** : erreurs initiales `analyze` résolues ; état final : 0 erreur, 31 avertissements/informations noninhibants.
2. **Tests** : 3 échecs de chargement corrigés ; 352 tests passent.
3. **Sécurité réseau/platform** : Android `INTERNET`, macOS `network.client` (Debug/Release), iOS ATS local ajoutés.
4. **Navigation / démarrage** : `AppearanceService.load()` au lancement ; index de navigation corrigés ; chemin DB `kalix.db` ; recherche globale fonctionnelle.
5. **Import** : fingerprint unique basé sur centiers, contexte de dédup conservé après mapping, sélection lignes, confirmation, rapport final ; XLSX réel implémenté.
6. **Sauvegarde** : schéma 15, `finance_entries` inclus, aperçu collisions, conservation des données existantes par défaut, remplacement uniquement explicite.
7. **Gemini** : endpoint HTTPS validé, erreur dédiée, clé jamais exposée dans les messages d'erreur.
8. **IA** : page deterministe réelle à la place des `SizedBox()`.

## 5. Étapes restantes par priorité

### P0 — restant
- Aucun bloquant fonctionnel identifié dans les flux testés. Maintenir les garde-fous suivants : ne jamais rétablir un `ConflictAlgorithm.replace` silencieux dans la restauration ; ne jamais exposer de clé API dans les messages d'erreur.

### P1
- Tests GUI/simulateur (non disponibles ici) pour valider visuellement navigation, import XLSX multi-feuilles et aperçu de restauration.
- Tester la révocation/renouvellement bancaire de bout en bout avec un connecteur réel auto-hébergé.
- Finaliser export PDF/rapports et notifications OS si requis par le cahier des charges.

### P2
- Refonte design system progressive : remplacer les appels dépréciés (`Radio.groupValue`, `withOpacity`, `TextFormField.value`), harmoniser les composants dupliqués.
- Accessibilité : libellés, contraste, focus clavier, tailles de police dynamiques.
- Micro-interactions/animations cohérentes avec le thème TENΛ.

### P3
- Intégrer un vrai runtime local (ONNX/TFLite/llama.cpp) avant d'afficher un modèle « prêt » ; tests de qualité français.
- Retour deep-link bancaire optionnel ; Powens/Enable Banking seulement avec connecteurs réels.
- Validation release Android/iOS/macOS/web sur machines/appareils adaptés (non effectuée ici).

## 6. Risques et limites

- **Aucune vérification visuelle** : pas de GUI/simulateur ; les tests widget couvrent la logique mais pas le rendu réel.
- **IA locale** : les modèles Qwen/Gemma cités dans l'étude ne sont pas embarqués. Aucun statut « prêt » ne doit être affiché sans fichier modèle réel.
- **Banque** : dépend d'un connecteur auto-hébergé ; le flux est read-only et consent-based. Pas de secret bancaire dans Flutter. Powens/Enable Banking restent hors périmètre.
- **Performance** : aucun profilage CPU/mémoire sur gros historique ; la limite XLSX de 100 Mo est un garde-fou, pas une mesure de performance.
- **Chiffrement** : chiffrement applicatif présent ; SQLCipher absent.
- **Plateformes** : configuration statique vérifiée ; builds release et tests appareil non exécutés.

## 7. Validation réelle après interventions

```
cd /Users/loisberquier/KALIX/kalix
flutter analyze --no-pub
# 31 issues found (0 error), EXIT=1 uniquement dû aux avertissements/informations
# log: kalix_analyze_final.log

flutter test --no-pub
# EXIT=0 — 352 All tests passed!
# log: kalix_tests_after_batch2b.log
```

Tests ciblés notables : import pipeline (15 tests), XLSX (3), Gemini (dont validation URL), sauvegarde/restauration (27), v13 categories/recurring (9).

## 8. Conclusion

L'application est dans un état compile-safe et test-stable. Les flux financiers critiques (import, centimes, sauvegarde, restauration, IA déterministe, banque optionnelle read-only) sont désormais appuyés sur du code réel et des tests. Les éléments restants sont principalement de la validation matérielle/GUI, de la dette de design/accessibilité et des intégrations futures explicitement déclarées comme non implémentées.

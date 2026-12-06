# Architecture de l'application KALIX (Flutter)

Description de l'existant au commit `8b39e8d`, puis de la cible.

## Arborescence `kalix/lib`
```
main.dart            Démarrage, navigation (sidebar desktop / NavigationBar mobile), raccourcis, tableau de bord (2 745 l.)
app_info.dart        Version, nom
core/                KalixModule, ModuleRegistry, EventBus, ModuleState — NON BRANCHÉS
models/              Account, AccountBalance, AccountType, Transaction, Money, Category, RecurringTransaction,
                     UserPreferences, UserProfile, BackupModels, banking/*, ai/*, Peer, WalletCard…
services/            Logique métier et accès aux données (≈ 50 services, majoritairement statiques/singletons)
  database_service   SQLite (sqflite + sqflite_common_ffi desktop), schéma v15, migrations v2→v15 (2 776 l.)
  crypto_service     AES-GCM par champ ; secure_key_store (Keychain/Keystore)
  security_service   PIN, biométrie, code de secours
  backup_service     Sauvegardes locales et portables chiffrées
  import_service, csv_file_service, xlsx_import_service, statement_import_service   Import CSV/XLSX/OFX/CAMT
  finance_service, budget_service, goal_service, recurring_*, forecast_service, report_service,
  statistics_service, insight_service, finance360_service, financial_rules         Calculs
  ai/local_ai_service, ai/ai_tools, ai_provider, gemini_ai_provider                 IA
  banking/*          Interfaces fournisseurs (Powens, Enable Banking) — incomplet
  local_sync_service, crypto_pairing_service                                         Synchro — sans transport
  configuration_service                                                               NON BRANCHÉ
  app_scope          Utilisateur actif (isolation multi-profil par colonne userId)
pages/               29 écrans
widgets/, theme/, ui/  Composants « tena_* », thème doré clair/sombre
connect/             Découverte mDNS et appairage — NE COMPILE PAS, non utilisé
state/               PeriodState, QuestionnaireState
```

## Données
- SQLite local, `version: 15`. Tables : `transactions`, `accounts`, `categories`, `recurring_transactions`, `budgets`, `goals`, `documents`, `finance_entries`, `user_profile`, `ai_conversations`, `ai_messages` (FK + CASCADE), `bank_institutions`, `bank_cards`, `bank_transactions`, `bank_imports`, `bank_connections`.
- Suppression logique (`is_deleted`), isolation par `userId`, index sur date/utilisateur/compte.
- Montants en centimes ; champs sensibles chiffrés (`tena1:`).
- Contrôle d'intégrité `PRAGMA quick_check` à l'ouverture.
- Préférences diverses dans `SharedPreferences` (apparence, IA, appareils appairés).

## Dépendances principales (`pubspec.yaml`)
sqflite 2.4, sqflite_common_ffi 2.4, cryptography 2.9, crypto 3, flutter_secure_storage 11.2, local_auth 2.3, shared_preferences 2.5, fl_chart 1.2, csv 6, archive 4.3, xml 6.6, intl 0.19, file_selector 1.1, desktop_drop 0.8, url_launcher 6.3, http 1.6. Retirés le 2026-12-06 : permission_handler (incompatible), flutter_llama (DEC-024). Override : `path_provider_foundation 2.5.1`. SQLite système (hook `sqlite3: source: system`).

## Constats d'architecture
1. Services statiques/singletons appelés directement depuis les pages : couplage fort UI ↔ données, testabilité limitée.
2. `main.dart` mélange navigation, raccourcis clavier, tableau de bord et graphiques.
3. Deux systèmes de modules parallèles : `TenaNavItem`/`TenaModuleStatus` (utilisé) et `KalixModule`/`ModuleRegistry` (non utilisé).
4. Deux questionnaires : `OnboardingPage` (utilisé) et `ConfigurationService`/`QuestionnaireState` (non utilisé).

## Cible (évolution progressive, pas de réécriture)
```
lib/
  app/        démarrage, routage, coque adaptative (mobile / desktop)
  core/       modules, événements typés, erreurs, résultat
  data/       database (schéma, migrations), crypto, key store, repositories
  domain/     règles financières pures (testables sans Flutter)
  features/   accounts, transactions, budgets, savings, stats, documents, ai, banking, sync, settings, onboarding
  ui/         design system KALIX
```
Étapes : (1) rétablir la compilation, (2) brancher `ModuleRegistry` sur la navigation existante (un module par espace, activé par défaut), (3) relier `ConfigurationService` à `OnboardingPage`, (4) extraire le tableau de bord de `main.dart`, (5) introduire des repositories devant `DatabaseService`, feature par feature.
Pas de gestionnaire d'état supplémentaire tant que `ChangeNotifier` suffit.

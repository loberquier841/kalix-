# FEATURES.md — Fonctionnalités détaillées KALIX

## Statuts
- ✅ **Implémenté & Testé** — Code compilé, tests passants, validé device réel
- 🔄 **En cours** — Développement actif
- 📋 **Planifié** — Spécifié, prêt à développer
- 🔬 **À étudier** — Idée, nécessite analyse faisabilité/coût
- ❌ **Non prévu** — Hors scope v1

---

## 1. Gestion financière fondamentale

| ID | Fonctionnalité | Statut | Plateformes | Notes |
|----|----------------|--------|-------------|-------|
| F-001 | Comptes multiples (courant, épargne, espèces, investissement, crypto, autre) | 📋 | Toutes | CRUD complet, archivage, ordre affichage |
| F-002 | Solde initial + solde courant dénormalisé | 📋 | Toutes | Mise à jour auto transaction |
| F-003 | Multi-devises par compte | 🔬 | Toutes | Taux manuels v1, auto v2 |
| F-004 | Transactions : Revenus/Dépenses/Transferts | 📋 | Toutes | Montants centimes, signés |
| F-005 | Transactions récurrentes (RRULE) | 📋 | Toutes | Génération auto + notification |
| F-006 | Transferts détection auto | 📋 | Toutes | Même montant, dates ±1j, comptes opposés |
| F-007 | Catégories hiérachiques (2 niveaux) | 📋 | Toutes | Système + perso, couleurs, icônes, règles auto |
| F-008 | Pièces jointes (photos, PDF) | 📋 | Toutes | Stockage fichiers + métadonnées DB, chemins relatifs |
| F-009 | Recherche full-text + filtres combinables (8+) | 📋 | Toutes | Période, comptes, catégories, montants, type, personne, tags, libellé |
| F-010 | Tri multi-critères + pagination | 📋 | Toutes | Date, montant, catégorie, libellé |
| F-011 | Soft delete + corbeille 30j | 📋 | Toutes | Restauration, suppression définitive encadrée |
| F-012 | Import CSV (multi-encodage) | 📋 | Toutes | Pipeline 11 étapes |
| F-013 | Import Excel (.xlsx multi-feuilles) | 📋 | Toutes | Archive + xml parsing |
| F-014 | Import OFX / CAMT.053 | 🔬 | Toutes | xml parsing, mapping standard |
| F-015 | Détection doublons import (hash exact + fuzzy) | 📋 | Toutes | Hash SHA-256 date|montant|label + similarité |
| F-016 | Export CSV | 📋 | Toutes | Sélection champs, filtres appliqués |
| F-017 | Export Excel (multi-onglets) | 📋 | Toutes | Transactions, Budgets, Objectifs, Résumé |
| F-018 | Export PDF (rapports formatés) | 📋 | Toutes | jsPDF (Web) / pdf (Flutter) |
| F-019 | Vérification totaux export (somme centimes) | 📋 | Toutes | `verifyExportTotals()` |

---

## 2. Pilotage financier

| ID | Fonctionnalité | Statut | Plateformes | Notes |
|----|----------------|--------|-------------|-------|
| F-020 | Dashboard personnalisable (widgets) | 📋 | Toutes | Grille responsive, états vides explicites |
| F-021 | Widget: Solde total + par compte | 📋 | Toutes | Temps réel, pull-to-refresh |
| F-022 | Widget: Budget du mois (barres progression) | 📋 | Toutes | Alertes seuils visuelles |
| F-023 | Widget: Objectifs d'épargne (anneaux progression) | 📋 | Toutes | Projection date atteinte |
| F-024 | Widget: Prévisions trésorerie (30/90/180/365j) | 📋 | Toutes | 3 scénarios |
| F-025 | Widget: Graphiques (évolution, répartition) | 📋 | Toutes | fl_chart / Recharts |
| F-026 | Widget: Alertes récentes | 📋 | Toutes | Non lues en priorité |
| F-027 | Widget: Transactions récentes (5-10) | 📋 | Toutes | Lien vers liste complète |
| F-028 | Budgets mensuels/annuels/personnalisés | 📋 | Toutes | Par catégorie, compte, personne |
| F-029 | Alertes seuils budget (50/75/90/100%+) | 📋 | Toutes | Notification in-app + push |
| F-030 | Report solde non utilisé (optionnel) | 🔬 | Toutes | Config par budget |
| F-031 | Objectifs d'épargne (cible, date, compte lié) | 📋 | Toutes | Versements programmés/libres |
| F-032 | Projection objectif (date atteinte estimée) | 📋 | Toutes | Basé versements + taux |
| F-033 | Simulation "Et si j'augmente de X€/mois" | 📋 | Toutes | Recalcul projection temps réel |
| F-034 | Prévisions trésorerie (récurrences + moyennes) | 📋 | Toutes | Horizons configurables |
| F-035 | Détection variations inhabituelles (>2σ ou >50%) | 🔬 | Toutes | Alerte "Dépense inhabituelle détectée" |
| F-036 | Graphique évolution soldes (ligne/aires) | 📋 | Toutes | Multi-comptes, multi-périodes |
| F-037 | Graphique répartition dépenses (camembert/anneau/barres) | 📋 | Toutes | Par catégorie, marchand, personne |
| F-038 | Comparaison périodes (M/M, A/A, perso) | 📋 | Toutes | Diff absolu + % |
| F-039 | Top catégories / marchands / évolution | 📋 | Toutes | Triable, exportable |
| F-040 | Calendrier financier (mensuel) | 🔬 | Toutes | Revenus verts, dépenses rouges, récurrentes |
| F-041 | Création rapide transaction depuis calendrier | 🔬 | Toutes | Click jour → modal pré-remplie |
| F-042 | Alertes échéances récurrentes | 📋 | Toutes | J-3, J-1, jour J |
| F-043 | Notifications push (mobile/desktop) | 🔬 | Mobile, Desktop | FCM / Web Push / Windows Push |

---

## 3. Fonctionnalités avancées (v1+)

| ID | Fonctionnalité | Statut | Priorité | Notes |
|----|----------------|--------|----------|-------|
| F-044 | Détection abonnements (récurrences régulières) | 🔬 | P1 | Analyse patterns montant+date+libellé |
| F-045 | OCR justificatifs local (Tesseract/ML Kit) | 🔬 | P2 | On-device only, pas de cloud |
| F-046 | Assistant catégorisation ML (CoreML/TFLite) | 🔬 | P2 | Suggestion catégorie basée historique |
| F-047 | Prévisions ML (série temporelle) | 🔬 | P1 | Prophet/LightGBM local ou heuristiques |
| F-048 | Simulations budgets (scénarios) | 📋 | P1 | Isolé `sim_`/`simtx_`, jamais données réelles |
| F-049 | Rapports mensuels/annuels auto-générés | 📋 | P1 | PDF + Excel, email optionnel |
| F-050 | Multi-devises (taux manuels + auto ECB) | 🔬 | P2 | Compte par devise, conversion affichage |
| F-051 | Dépenses partagées (groupe/coloc) | 🔬 | P3 (Famille) | Règlement, parts, export |
| F-052 | Projets financiers (Objectifs + tâches) | 🔬 | P2 | Étapes, jalons, budget projet |
| F-053 | Widgets système (iOS/Android) | 🔬 | P2 | Solde, budget, objectif, ajout rapide |
| F-054 | Raccourcis système (App Intents / App Shortcuts) | 🔬 | P2 | "Ajouter dépense", "Voir solde" |
| F-055 | Automatisations locales (règles SI/ALORS) | 🔬 | P2 | "Si montant > 100€ → Catégorie 'Important'" |
| F-056 | Notifications intelligentes (regroupement, pertinence) | 🔬 | P1 | Batch, priorité, snooze |
| F-057 | Banque : Connexion lecture seule (AISP) | 🔬 | P0 (v2) | Partenaire autorisé ACPR, consentement 90j |
| F-058 | Banque : Sync auto + déduplication | 🔬 | P0 (v2) | Fréquence selon provider |
| F-059 | Banque : Révocation consentement | 🔬 | P0 (v2) | Suppression tokens + données |
| F-060 | TENΛ Assistant (local d'abord) | 🔬 | P2 (v2) | Q&A finances, insights, alertes |
| F-061 | Autopilot (propositions validées humain) | 🔬 | P3 | "Voulez-vous créer ce budget récurrent ?" |

---

## 4. Technique / Transverse

| ID | Fonctionnalité | Statut | Plateformes | Notes |
|----|----------------|--------|-------------|-------|
| T-001 | Chiffrement au repos (Web: WebCrypto) | ✅ | Web | Implémenté, testé |
| T-002 | Chiffrement au repos (Flutter: SQLCipher) | 📋 | Flutter 6 | Priorité haute |
| T-003 | Sauvegarde chiffrée portable (.kalix.backup) | 📋 | Toutes | Format documenté, cross-platform |
| T-004 | Restauration + vérification intégrité | 📋 | Toutes | Transaction atomique |
| T-005 | Sync multi-appareil (optionnelle) | 🔬 | Toutes | SyncQueue + ConflictLog |
| T-006 | Auth magic link email + code | 📋 | Web, Flutter | Auth.js / FlutterSecureStorage |
| T-007 | Accès hors ligne complet | 📋 | Toutes | Données locales = source vérité |
| T-008 | PWA installable + Service Worker | 🔄 | Web | next-pwa configuré |
| T-009 | Tests unitaires Core TS (>80%) | 🔄 | Core | Vitest, 170+ définis |
| T-010 | Tests unitaires Flutter (>70%) | 📋 | Flutter | flutter_test |
| T-011 | Tests d'intégration parcours critiques | 📋 | Toutes | Import, Backup, Budget, Sync |
| T-012 | Tests E2E Web (Playwright) | 📋 | Web | Parcours utilisateur complets |
| T-013 | CI/CD GitHub Actions (Linux/macOS/Windows) | 📋 | Toutes | Matrix builds, artefacts |
| T-014 | Design System tokens unifiés | 📋 | Toutes | JSON → Dart + Tailwind |
| T-015 | Accessibilité WCAG 2.1 AA | 📋 | Toutes | Audit automatisé + manuel |
| T-016 | Localisation fr/en (i18n) | 📋 | Toutes | ARB (Flutter) / next-intl (Web) |
| T-017 | Logging structuré (dev) + anonymisé (prod) | 📋 | Toutes | Pas de PII en logs |
| T-018 | Gestion erreurs utilisateur-friendly | 📋 | Toutes | Codes erreur + messages clairs |
| T-019 | Migrations DB versionnées + réversibles | 📋 | Toutes | Up/Down testées |
| T-020 | Performance: <100ms filtre 1k, <200ms search 5k | 📋 | Toutes | Indexes, dénormalisation |

---

## 5. Site Internet (kalix.com) — Produit distinct

| ID | Page / Fonction | Statut | Notes |
|----|-----------------|--------|-------|
| S-001 | Accueil (Hero, features, téléchargements) | 📋 | Statique, SEO optimisé |
| S-002 | Fonctionnalités (détail + captures réelles) | 📋 | Pas de faux dashboards |
| S-003 | Plateformes (badges stores, liens directs) | 📋 | Liens réels quand dispo |
| S-004 | Téléchargements (APK, DMG, MSIX, AppImage, Web) | 📋 | Page dédiée, checksums |
| S-005 | Confidentialité (RGPD, chiffrement, local-first) | 📋 | Transparent, technique |
| S-006 | FAQ (questions réelles utilisateurs) | 📋 | Pas de questions inventées |
| S-007 | Contact (email, formulaire, réseaux) | 📋 | Réponse < 48h |
| S-008 | Mentions légales / CGU / Politique cookies | 📋 | Conforme droit français |
| S-009 | Blog / Actualités (optionnel v1) | 🔬 | Changelog public |
| S-010 | Inscription newsletter (optionnel) | 🔬 | Double opt-in, RGPD |
| S-011 | Responsive + Animations élégantes | 📋 | Framer Motion / CSS |
| S-012 | Performance (Lighthouse > 90) | 📋 | Core Web Vitals |
| S-013 | Accessibilité (WCAG 2.1 AA) | 📋 | Audit inclus |
| S-014 | Analytics respectueuse (Plausible / Umami) | 🔬 | Opt-in, pas de cookies tiers |

---

## Mapping Fichiers → Fonctionnalités (Flutter kalix/)

```
lib/
├── main.dart                 → App entry, routing, theme, providers
├── app_info.dart             → Version, build info
├── models/                   → Entités Dart (Transaction, Account, Budget, Goal, Category, Recurring, Attachment, Family, Person)
├── pages/                    → Écrans UI
│   ├── dashboard/            → F-020 à F-027
│   ├── accounts/             → F-001 à F-003
│   ├── transactions/         → F-004 à F-011, F-009, F-010
│   ├── categories/           → F-007
│   ├── budgets/              → F-028, F-029, F-030
│   ├── goals/                → F-031 à F-033
│   ├── forecasts/            → F-034, F-035
│   ├── reports/              → F-036 à F-039, F-049
│   ├── calendar/             → F-040, F-041
│   ├── import_export/        → F-012 à F-019
│   ├── backup_restore/       → T-003, T-004
│   ├── settings/             → T-006, T-016, thème, sécurité
│   └── onboarding/           → Questionnaire, profil, premier compte
├── services/                 → Logique métier
│   ├── database/             → T-001, T-002, T-019
│   ├── encryption/           → T-001, T-002
│   ├── transaction_service.dart  → F-004 à F-011
│   ├── account_service.dart      → F-001 à F-003
│   ├── budget_service.dart       → F-028 à F-030
│   ├── goal_service.dart         → F-031 à F-033
│   ├── category_service.dart     → F-007
│   ├── recurring_service.dart    → F-005
│   ├── import_service.dart       → F-012 à F-015
│   ├── export_service.dart       → F-016 à F-019
│   ├── backup_service.dart       → T-003, T-004
│   ├── sync_service.dart         → T-005
│   ├── banking_service.dart      → F-057 à F-059
│   ├── forecast_service.dart     → F-034, F-035
│   ├── simulation_service.dart   → F-048
│   ├── notification_service.dart → F-042, F-043, F-056
│   └── attachment_service.dart   → F-008
├── state/                    → Providers (Riverpod/Provider)
├── theme/                    → DESIGN_SYSTEM.md implémentation
└── widgets/                  → Composants réutilisables
    ├── buttons/
    ├── cards/
    ├── forms/
    ├── tables/
    ├── charts/
    ├── modals/
    ├── navigation/
    └── empty_states/
```

---

## Mapping Fichiers → Fonctionnalités (Core TypeScript packages/core/)

```
src/
├── domain/
│   ├── entities/             → Types purs (Transaction, Account, Budget, Goal, Category, Recurring, Attachment, Family, Person, Simulation)
│   ├── value-objects/        → AmountCents, Currency, FamilyId, PersonId, DateRange
│   ├── rules/                → BudgetRules, TransactionRules, ImportRules, PermissionRules
│   ├── ports/                → ITransactionRepository, IAccountRepository, IBudgetRepository, IEncryptionService, ISyncService, IBankingAdapter
│   └── events/               → TransactionCreated, BudgetExceeded, SyncCompleted, ImportFinished
├── application/
│   ├── use-cases/            → CreateTransaction, ImportTransactions, CalculateBudget, ForecastCashflow, RunSimulation, BackupData, RestoreData
│   ├── dto/                  → TransactionDTO, BudgetSummaryDTO, ForecastDTO, ImportReportDTO
│   └── services/             → Services applicatifs
├── infrastructure/
│   ├── persistence/dexie/    → T-001, Dexie repositories
│   ├── persistence/migrations/ → T-019
│   ├── encryption/           → T-001 WebCrypto
│   ├── sync/                 → T-005 SyncQueue, ConflictLog
│   ├── banking/
│   │   ├── adapters/         → F-057 Mock, GoCardless, BudgetInsight...
│   │   └── pipeline/         → F-012 à F-015 Import 11 étapes
│   └── backup/               → T-003, T-004 Backup/Restore engine
└── index.ts                  → Exports publics
```

---

## Mapping Fichiers → Fonctionnalités (Web apps/web/)

```
app/
├── (auth)/                   → T-006 Auth pages
├── (app)/                    → App personnelle (protégée)
│   ├── dashboard/            → F-020 à F-027
│   ├── transactions/         → F-004 à F-011
│   ├── budgets/              → F-028 à F-030
│   ├── goals/                → F-031 à F-033
│   ├── forecasts/            → F-034, F-035
│   ├── reports/              → F-036 à F-039, F-049
│   ├── calendar/             → F-040, F-041
│   ├── import/               → F-012 à F-015
│   ├── exports/              → F-016 à F-019
│   ├── backup/               → T-003, T-004
│   ├── banking/              → F-057 à F-059
│   ├── simulations/          → F-048
│   ├── settings/             → T-006, T-016
│   └── onboarding/           → Questionnaire, profil
├── (site)/                   → S-001 à S-014 Site vitrine
│   ├── page.tsx              → Accueil
│   ├── fonctionnalites/      → S-002
│   ├── plateformes/          → S-003
│   ├── telechargements/      → S-004
│   ├── confidentialite/      → S-005
│   ├── faq/                  → S-006
│   ├── contact/              → S-007
│   ├── mentions-legales/     → S-008
│   └── politique-confidentialite/ → S-008
├── api/                      → API routes (sync, banking, health, exports)
├── components/               → UI partagée (packages/ui + locales)
└── lib/                      → Utilitaires, hooks, config
```
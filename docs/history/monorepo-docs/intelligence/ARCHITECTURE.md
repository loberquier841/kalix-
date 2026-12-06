# ARCHITECTURE.md — Architecture technique KALIX

## Vue d'ensemble

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                           KALIX — ARCHITECTURE GLOBALE                        │
├─────────────────────────────────────────────────────────────────────────────┤
│                                                                             │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐   │
│  │   ANDROID    │  │     iOS      │  │    macOS     │  │   WINDOWS    │   │
│  │   (Flutter)  │  │   (Flutter)  │  │   (Flutter)  │  │   (Flutter)  │   │
│  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘  └──────┬───────┘   │
│         │                 │                 │                 │            │
│         └─────────────────┼─────────────────┼─────────────────┘            │
│                           ▼                                                 │
│                  ┌──────────────────┐                                      │
│                  │   FLUTTER APP    │                                      │
│                  │     (kalix/)     │                                      │
│                  │  ┌────────────┐  │                                      │
│                  │  │   Dart     │  │                                      │
│                  │  │  Business  │  │                                      │
│                  │  │   Logic    │  │                                      │
│                  │  └────────────┘  │                                      │
│                  │  ┌────────────┐  │                                      │
│                  │  │  SQLite    │  │                                      │
│                  │  │ (SQLCipher)│  │                                      │
│                  │  └────────────┘  │                                      │
│                  └────────┬─────────┘                                      │
│                           │                                                 │
│         ┌─────────────────┼─────────────────┐                              │
│         ▼                 ▼                 ▼                              │
│  ┌──────────────┐  ┌──────────────┐  ┌──────────────┐                     │
│  │    LINUX     │  │    WEB PWA   │  │  SITE VITRINE │                     │
│  │  (Flutter)   │  │  (Next.js)   │  │  (Next.js)   │                     │
│  └──────────────┘  └──────┬───────┘  └──────┬───────┘                     │
│                           │                 │                              │
│                  ┌────────┴────────┐        │                              │
│                  │  CORE TYPESCRIPT│        │                              │
│                  │ (packages/core) │        │                              │
│                  │  ┌────────────┐ │        │                              │
│                  │  │  Business  │ │        │                              │
│                  │  │   Logic    │ │        │                              │
│                  │  │  (Schema,  │ │        │                              │
│                  │  │  Rules,    │ │        │                              │
│                  │  │  Permissions)      │        │                              │
│                  │  └────────────┘ │        │                              │
│                  │  ┌────────────┐ │        │                              │
│                  │  │   Dexie    │ │        │                              │
│                  │  │ (IndexedDB)│ │        │                              │
│                  │  │  Chiffré   │ │        │                              │
│                  │  └────────────┘ │        │                              │
│                  └────────┬────────┘        │                              │
│                           │                 │                              │
│                  ┌────────┴────────┐        │                              │
│                  │  SERVEUR OPT.   │        │                              │
│                  │ (Vercel/Neon)   │        │                              │
│                  │  ┌────────────┐ │        │                              │
│                  │  │   Prisma   │ │        │                              │
│                  │  │  PostgreSQL│ │        │                              │
│                  │  │  (Neon)    │ │        │                              │
│                  │  └────────────┘ │        │                              │
│                  │  ┌────────────┐ │        │                              │
│                  │  │  Auth.js   │ │        │                              │
│                  │  │  (JWT)     │ │        │                              │
│                  │  └────────────┘ │        │                              │
│                  └─────────────────┘        │                              │
│                                             │                              │
└─────────────────────────────────────────────┘                              │
                                                                             │
└─────────────────────────────────────────────────────────────────────────────┘
```

## Couches (Clean Architecture)

### 1. Domain (packages/core/src/domain)
- **Entités** : `Transaction`, `Account`, `Budget`, `Goal`, `Category`, `Recurring`, `Attachment`, `Family`, `Person`, `Simulation`
- **Value Objects** : `AmountCents` (Int64), `Currency`, `DateRange`, `FamilyId`, `PersonId`
- **Règles métier** : `BudgetRules`, `TransactionRules`, `ImportRules`, `PermissionRules`
- **Interfaces (Ports)** : `ITransactionRepository`, `IAccountRepository`, `IBudgetRepository`, `IEncryptionService`, `ISyncService`, `IBankingAdapter`

### 2. Application (packages/core/src/application)
- **Use Cases** : `CreateTransaction`, `ImportTransactions`, `CalculateBudget`, `ForecastCashflow`, `RunSimulation`, `BackupData`, `RestoreData`
- **DTOs** : `TransactionDTO`, `BudgetSummaryDTO`, `ForecastDTO`, `ImportReportDTO`
- **Events** : `TransactionCreated`, `BudgetExceeded`, `SyncCompleted`, `ImportFinished`

### 3. Infrastructure
| Plateforme | Persistance | Chiffrement | Sync | Auth |
|------------|-------------|-------------|------|------|
| **Flutter** | SQLite (sqflite) + SQLCipher | SQLCipher (AES-256) | Queue locale + HTTPS | FlutterSecureStorage + Optionnel serveur |
| **Web (Next.js)** | Dexie/IndexedDB | WebCrypto (AES-256-GCM) | SyncQueue + HTTPS | Auth.js (JWT httpOnly) |
| **Serveur (optionnel)** | Prisma + Neon PostgreSQL | Au repos (Neon) | Source de vérité sync | Auth.js v5 |

### 4. Presentation
- **Flutter** : Material 3 + Widgets custom (lib/widgets, lib/pages, lib/theme)
- **Web** : React 18 + Tailwind + Composants UI (packages/ui, apps/web/components)

---

## Modules Core TypeScript (packages/core)

```
packages/core/src/
├── domain/
│   ├── entities/          # Entités pures (pas de dépendances)
│   ├── value-objects/     # AmountCents, Currency, FamilyId...
│   ├── rules/             # Règles métier (budget, transaction, import)
│   ├── ports/             # Interfaces repositories, services
│   └── events/            # Domain events
├── application/
│   ├── use-cases/         # Cas d'usage (orchestration)
│   ├── dto/               # Data Transfer Objects
│   └── services/          # Services applicatifs
├── infrastructure/
│   ├── persistence/
│   │   ├── dexie/         # Implémentation Dexie (Web)
│   │   └── migrations/    # Migrations versionnées
│   ├── encryption/        # WebCrypto wrapper
│   ├── sync/              # SyncQueue, ConflictLog, Resolution
│   ├── banking/
│   │   ├── adapters/      # Mock, GoCardless, Tink, Plaid...
│   │   └── pipeline/      # Import pipeline 11 étapes
│   └── backup/            # Backup/Restore engine
├── presentation/          # Hooks React, utils UI (optionnel)
└── index.ts               # Exports publics
```

---

## Schéma de données (Conceptuel)

### Entités principales

```typescript
// Montants TOUJOURS en centimes (Int64)
type AmountCents = number & { readonly __brand: 'AmountCents' };

interface Transaction {
  id: string;                    // UUID v4
  familyId: string;              // Isolation obligatoire
  personId: string;              // Personne du foyer
  accountId: string;             // Compte source
  targetAccountId?: string;      // Compte cible (transferts)
  amountCents: AmountCents;      // Positif = revenu, Négatif = dépense
  currency: Currency;            // ISO 4217 (EUR par défaut)
  label: string;                 // Libellé utilisateur
  categoryId: string;            // Catégorie
  subCategoryId?: string;        // Sous-catégorie
  date: Date;                    // Date transaction
  valueDate?: Date;              // Date valeur (banque)
  recurringId?: string;          // Lien transaction récurrente
  attachmentIds: string[];       // Pièces jointes
  notes?: string;
  source: 'manual' | 'import' | 'bank' | 'recurring';
  importHash?: string;           // Hash déduplication (date|amount|label.lower)
  syncStatus: 'pending' | 'synced' | 'conflict';
  isDeleted: boolean;            // Soft delete
  deletedAt?: Date;
  createdAt: Date;
  updatedAt: Date;
}

interface Account {
  id: string;
  familyId: string;
  name: string;
  type: 'checking' | 'savings' | 'cash' | 'investment' | 'crypto' | 'other';
  currency: Currency;
  initialBalanceCents: AmountCents;
  currentBalanceCents: AmountCents;  // Dénormalisé pour perf
  institutionId?: string;            // Lien banque (futur)
  isArchived: boolean;
  displayOrder: number;
  createdAt: Date;
  updatedAt: Date;
}

interface Budget {
  id: string;
  familyId: string;
  personId?: string;                 // null = budget familial
  categoryId: string;
  periodStart: Date;                 // Inclusif
  periodEnd: Date;                   // Inclusif
  amountCents: AmountCents;          // Montant budgété
  alertThresholds: number[];         // [50, 75, 90, 100] pourcentages
  carryOver: boolean;                // Report solde non utilisé
  isActive: boolean;
  createdAt: Date;
  updatedAt: Date;
}

interface Goal {
  id: string;
  familyId: string;
  personId?: string;
  name: string;
  targetAmountCents: AmountCents;
  currentAmountCents: AmountCents;   // Dénormalisé
  targetDate: Date;
  linkedAccountId?: string;
  recurringContributionCents?: AmountCents;
  contributionFrequency?: 'weekly' | 'monthly' | 'quarterly';
  priority: number;                  // Ordre d'affichage
  isCompleted: boolean;
  completedAt?: Date;
  createdAt: Date;
  updatedAt: Date;
}

interface Category {
  id: string;
  familyId: string;
  name: string;
  parentId?: string;                 // null = catégorie racine
  icon: string;                      // Lucide/Material icon name
  color: string;                     // Hex #RRGGBB
  type: 'income' | 'expense' | 'transfer';
  isSystem: boolean;                 // Non supprimable
  displayOrder: number;
  autoRules?: AutoCategoryRule[];    // Mots-clés, montants, comptes
  createdAt: Date;
  updatedAt: Date;
}

interface RecurringTransaction {
  id: string;
  familyId: string;
  personId: string;
  accountId: string;
  targetAccountId?: string;
  amountCents: AmountCents;
  currency: Currency;
  label: string;
  categoryId: string;
  subCategoryId?: string;
  frequency: 'daily' | 'weekly' | 'monthly' | 'yearly' | 'custom';
  customRRule?: string;              // RFC 5545 RRULE
  startDate: Date;
  endDate?: Date;
  nextOccurrenceDate: Date;          // Calculé
  isActive: boolean;
  lastGeneratedId?: string;          // Dernière transaction générée
  createdAt: Date;
  updatedAt: Date;
}
```

### Indexes critiques (Performance)

```sql
-- Transactions
CREATE INDEX idx_tx_family_date ON transactions(familyId, date DESC);
CREATE INDEX idx_tx_family_account_date ON transactions(familyId, accountId, date DESC);
CREATE INDEX idx_tx_family_category_date ON transactions(familyId, categoryId, date DESC);
CREATE INDEX idx_tx_family_sync ON transactions(familyId, syncStatus) WHERE syncStatus != 'synced';
CREATE INDEX idx_tx_import_hash ON transactions(importHash) WHERE importHash IS NOT NULL;

-- Budgets
CREATE INDEX idx_budget_family_period ON budgets(familyId, periodStart, periodEnd);

-- SyncQueue
CREATE INDEX idx_sync_family_status ON sync_queue(familyId, status);
```

---

## Flux de données clés

### 1. Création transaction (Local-first)
```
User Input → Validation (UseCase) → Domain Entity → Repository.save()
                                    → Event: TransactionCreated
                                    → SyncQueue.add(pending)
                                    → UI Update (optimistic)
```

### 2. Import bancaire (Pipeline 11 étapes)
```
File Upload → Parse (CSV/Excel/OFX) → Analyze Columns → Detect Format
    → Map Columns → Detect Duplicates (Hash + Fuzzy) → Preview (Side-by-side)
    → User Corrections → User Validation (checkbox obligatoire)
    → Transform → Save Batch → Generate Report
```

### 3. Synchronisation (Optionnelle, multi-appareil)
```
Local Change → SyncQueue.add(item) → Background Sync
    → POST /api/sync (batch) → Server: Resolve Conflicts (last-write-wins + log)
    → Response: { synced: [], conflicts: [] }
    → Local: Apply resolutions, Update syncStatus, ConflictLog
```

### 4. Sauvegarde / Restauration
```
Backup: 
  1. Export toutes entités (JSON + métadonnées)
  2. Chiffrer (AES-256-GCM, clé dérivée phrase)
  3. Écrire fichier .kalix.backup (portable)
  
Restore:
  1. Lire fichier → Vérifier checksum
  2. Déchiffrer (phrase secrète)
  3. Valider schéma + version
  4. Transaction DB : Clear + Insert (ou Merge intelligent)
  5. Vérifier intégrité (totaux, compteurs)
```

---

## Sécurité — Détails implémentation

### Chiffrement Web (IndexedDB)
- **Algorithme** : AES-256-GCM (WebCrypto API native)
- **Clé** : PBKDF2(SHA-256, 100000 itérations) depuis phrase secrète + salt stocké
- **IV** : 96-bit aléatoire par enregistrement
- **Stockage** : Clé en mémoire (SessionStorage), jamais persistée
- **Verrouillage** : Auto après 5min inactivité / onglet masqué

### Chiffrement Flutter (SQLCipher)
- **Bibliothèque** : `sqlcipher_flutter_ffi` (sqflite + SQLCipher natif)
- **Clé** : Argon2id depuis phrase secrète + salt (stocké SecureStorage)
- **Mode** : PRAGMA cipher_page_size=4096; PRAGMA kdf_iter=256000
- **Verrouillage** : Auto mise en arrière-plan / verrouillage écran

### Isolation familyId
- **TOUTES** les requêtes repo filtrent par `familyId` en première ligne
- **Assertions** : 48 `assertCan` dans 12+ fichiers (Core TS)
- **Tests** : Fuite cross-family = échec test bloquant

### Soft Delete + RGPD
- `isDeleted: boolean`, `deletedAt: Date` sur toutes entités
- Filtre `!isDeleted` par défaut partout (repo, search, export, backup)
- Anonymisation 30j : `anonymizeTransaction()` conserve montants/stats, supprime PII
- Suppression définitive : Owner only + confirmation + 30j + familyId isolé

---

## API Serveur (Optionnelle — Non déployée)

### Endpoints prévus
```
POST   /api/auth/magic-link      # Envoi lien email
POST   /api/auth/verify-code     # Vérification code → JWT
GET    /api/health               # pcRequired: false, version, status
POST   /api/sync                 # Batch sync (upsert + conflicts)
GET    /api/banking/providers    # Liste fournisseurs disponibles
POST   /api/banking/connect      # Init OAuth (redirect provider)
GET    /api/banking/callback     # Callback provider → token exchange
POST   /api/banking/sync         # Déclencher sync comptes/transactions
POST   /api/payments/verify      # Vérification paiement Iyzico (webhook)
GET    /api/exports/:id          # Téléchargement export généré
```

### Sécurité API
- `AUTH_SECRET` 32 chars uniquement côté serveur (Vercel env)
- `DATABASE_URL` uniquement côté serveur
- Rate limiting : 100 req/min/IP, 1000 req/heure/user
- CORS : Origines explicites (app.kalix.com, kalix.com)
- Headers : `Content-Security-Policy`, `X-Frame-Options: DENY`, `Referrer-Policy: strict-origin`

---

## Configuration par plateforme

### Flutter (kalix/)
```yaml
# pubspec.yaml — Dépendances clés
dependencies:
  flutter: sdk: flutter
  sqflite: ^2.4.4
  sqlcipher_flutter_ffi: ^1.0.0  # À ajouter
  path_provider: ^2.1.5
  flutter_secure_storage: ^11.2.0
  local_auth: ^2.3.0
  crypto: ^3.0.6
  cryptography: ^2.9.0
  fl_chart: ^1.2.0
  intl: ^0.19.0
  csv: ^6.0.0
  archive: ^4.3.0
  xml: ^6.6.1
  file_selector: ^1.1.0
  shared_preferences: ^2.5.5
  url_launcher: ^6.3.3
```

### Web (apps/web/)
```json
// package.json — Dépendances clés
{
  "dependencies": {
    "next": "14.x",
    "react": "18.x",
    "tailwindcss": "3.x",
    "dexie": "4.x",
    "next-auth": "5.x",
    "bcryptjs": "2.x",
    "jose": "5.x",
    "recharts": "2.x",
    "exceljs": "4.x",
    "papaparse": "5.x",
    "jspdf": "2.x",
    "next-pwa": "5.x"
  }
}
```

### Migrations Base de Données

| Version | Description | Plateformes |
|---------|-------------|-------------|
| v1 | Schema initial (transactions, budgets, accounts, categories, goals, recurring) | Web + Flutter |
| v2 | SyncQueue, ConflictLog, Attachments | Web + Flutter |
| v3 | Family, Person, Permissions, Invitations | Web + Flutter |
| v4 | Simulations (sim_, simtx_), Soft delete RGPD | Web + Flutter |
| v5 | Banking adapters, Import pipeline, Export | Web + Flutter |
| v6 | SQLCipher migration (Flutter) | Flutter uniquement |

**Stratégie migration** : Numérotées séquentiellement, `up()` + `down()`, testées sur fixtures, exécutées au démarrage app (avant UI).

---

## Divergence Flutter / TypeScript — Plan de réduction

| Module | TypeScript (Core) | Flutter (kalix) | Action |
|--------|-------------------|-----------------|--------|
| Schéma entités | `packages/core/src/domain/entities` | `kalix/lib/models/` | **Générer Dart depuis TS** (build_runner + json_serializable) |
| Règles métier | `packages/core/src/domain/rules` | `kalix/lib/services/rules/` | **Portage manuel + tests parité** |
| Montants (centimes) | `AmountCents` type brandé | `int` + extension `AmountCents` | **Unifier via codegen** |
| Permissions | `assertCan()` (48 occurrences) | `PermissionService` | **Portage + tests isolation** |
| Import pipeline | `packages/core/src/infrastructure/banking/pipeline` | `kalix/lib/services/import/` | **Portage prioritaire** |
| Backup/Restore | `packages/core/src/infrastructure/backup` | `kalix/lib/services/backup/` | **Portage prioritaire** |
| Sync/Conflict | `packages/core/src/infrastructure/sync` | `kalix/lib/services/sync/` | **Après v1 personnelle** |
| Banking adapters | `packages/core/src/infrastructure/banking/adapters` | `kalix/lib/services/banking/` | **Mock only v1, réel v2** |

**Objectif v1** : Parité fonctionnelle sur *Personnelle locale* (persistance, budgets, objectifs, import/export, backup). Sync/Banque/IA = v2+.
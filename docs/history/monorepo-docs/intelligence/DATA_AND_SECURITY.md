# DATA_AND_SECURITY.md — Données et Sécurité KALIX

## Principes fondamentaux

1. **Local-first** : Données sur l'appareil, contrôle utilisateur total
2. **Chiffrement au repos** : AES-256-GCM partout (Web: WebCrypto, Flutter: SQLCipher)
3. **Pas de backdoor** : Phrase oubliée = données perdues (assumé, documenté, accepté)
4. **Minimisation serveur** : Serveur optionnel, secrets uniquement (pas de données financières)
5. **Isolation stricte** : familyId sur 100% des requêtes, tests de fuite automatisés
6. **Soft delete** : Jamais suppression physique sans processus encadré
7. **Transparence** : L'utilisateur sait ce qui est stocké, où, comment

---

## Modèle de données — Détails techniques

### Identifiants
- **UUID v4** : Toutes les entités (transactions, comptes, budgets, objectifs, etc.)
- **familyId** : UUID, généré à la création du premier profil, immuable
- **personId** : UUID par membre du foyer (version personnelle = 1 personne)
- **importHash** : `SHA-256(date|amountCents|label.lower().trim())` — Déduplication import

### Montants — Règle absolue
```typescript
// TOUJOURS centimes entiers (Int64 / number en TS, int en Dart)
// JAMAIS float, double, parseFloat pour montants
type AmountCents = number & { readonly __brand: 'AmountCents' };

// Conversion affichage SEULEMENT
function formatEuros(cents: AmountCents): string {
  return (cents / 100).toLocaleString('fr-FR', { 
    minimumFractionDigits: 2, 
    maximumFractionDigits: 2 
  }) + ' €';
}

// Calculs pourcentages : Math.floor(current * 100 / target) → Int
// Agrégats : reduce((sum, tx) => sum + tx.amountCents, 0) → Int
```

### Devises
- **Devise de base** : EUR (par défaut, configurable par famille)
- **Stockage** : Montant en centimes devise d'origine + code ISO 4217
- **Affichage** : Conversion taux manuel (v1) / auto (v2) → devise de base
- **Multi-devises** : Compte a une devise, transaction hérite ou convertit

### Dates
- **Stockage** : ISO 8601 UTC (`2026-11-21T15:30:00.000Z`)
- **Affichage** : Locale utilisateur (fr-FR : `21/11/2026`)
- **Timezone** : UTC en base, conversion locale à l'affichage uniquement

---

## Chiffrement — Spécifications

### Web (IndexedDB + WebCrypto)

```typescript
// packages/core/src/infrastructure/encryption/webCrypto.ts

const ALGO = 'AES-GCM';
const KEY_LEN = 256;
const IV_LEN = 12; // 96 bits
const SALT_LEN = 16; // 128 bits
const PBKDF2_ITER = 100_000;

async function deriveKey(passphrase: string, salt: Uint8Array): Promise<CryptoKey> {
  const baseKey = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(passphrase),
    'PBKDF2',
    false,
    ['deriveKey']
  );
  return crypto.subtle.deriveKey(
    { name: 'PBKDF2', salt, iterations: PBKDF2_ITER, hash: 'SHA-256' },
    baseKey,
    { name: ALGO, length: KEY_LEN },
    false, // non-extractable
    ['encrypt', 'decrypt']
  );
}

async function encrypt(plaintext: string, key: CryptoKey): Promise<EncryptedRecord> {
  const iv = crypto.getRandomValues(new Uint8Array(IV_LEN));
  const ciphertext = await crypto.subtle.encrypt(
    { name: ALGO, iv },
    key,
    new TextEncoder().encode(plaintext)
  );
  return { iv, ciphertext: new Uint8Array(ciphertext) };
}

async function decrypt(record: EncryptedRecord, key: CryptoKey): Promise<string> {
  const plaintext = await crypto.subtle.decrypt(
    { name: ALGO, iv: record.iv },
    key,
    record.ciphertext
  );
  return new TextDecoder().decode(plaintext);
}
```

**Stockage IndexedDB (Dexie)** :
```typescript
interface EncryptedEntity {
  id: string;
  familyId: string;        // NON chiffré (index requis)
  entityType: string;      // 'transaction' | 'budget' | ...
  version: number;         // Schema version
  encryptedData: Uint8Array; // { iv, ciphertext } concaténé
  createdAt: number;       // Timestamp ms
  updatedAt: number;
  // Champs indexables NON chiffrés pour requêtes :
  // date (transactions), periodStart/End (budgets), etc.
}
```

**Gestion session** :
- Clé dérivée stockée en `SessionStorage` (survit refresh onglet, pas fermeture navigateur)
- Verrouillage auto : 5min inactivité + `visibilitychange` (onglet masqué)
- Déverrouillage : Saisie phrase secrète (pas de biométrique web standard fiable)

### Flutter (SQLite + SQLCipher)

```dart
// kalix/lib/services/database/encrypted_database.dart

import 'package:sqflite_sqlcipher/sqflite_sqlcipher.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:cryptography/cryptography.dart';

class EncryptedDatabase {
  static const _dbName = 'kalix.db';
  static const _keyVersion = 1;
  static const _kdfIterations = 256_000;
  
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();
  Database? _db;
  
  Future<Database> open(String passphrase) async {
    if (_db?.isOpen ?? false) return _db!;
    
    final dir = await getApplicationDocumentsDirectory();
    final path = '${dir.path}/$_dbName';
    
    // Dériver clé avec Argon2id
    final salt = await _getOrCreateSalt();
    final key = await _deriveKeyArgon2id(passphrase, salt);
    
    _db = await openDatabase(
      path,
      version: _schemaVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
      password: base64Encode(key), // SQLCipher attend base64
    );
    
    // Config SQLCipher
    await _db!.execute('PRAGMA cipher_page_size = 4096;');
    await _db!.execute('PRAGMA kdf_iter = $_kdfIterations;');
    await _db!.execute('PRAGMA cipher_hmac_algorithm = HMAC_SHA512;');
    await _db!.execute('PRAGMA cipher_kdf_algorithm = PBKDF2_HMAC_SHA512;');
    
    return _db!;
  }
  
  Future<List<int>> _deriveKeyArgon2id(String passphrase, List<int> salt) async {
    final argon2 = Argon2id(
      memory: 64 * 1024, // 64 MB
      iterations: 3,
      parallelism: 4,
    );
    return argon2.deriveKey(
      secretKey: SecretKey(passphrase.codeUnits),
      nonce: salt,
      outputLength: 32, // 256 bits
    );
  }
  
  Future<void> lock() async {
    await _db?.close();
    _db = null;
    // Clé effacée de la mémoire (Dart GC)
  }
  
  // Verrouillage auto : AppLifecycleObserver (paused, inactive, detached)
}
```

**Stockage phrase secrète** : **JAMAIS** — L'utilisateur la saisit à chaque ouverture (ou déverrouillage biométrique qui déverrouille SecureStorage contenant un token de session court).

**SecureStorage** : Stocke uniquement `salt` + `keyVersion` + `schemaVersion`. Pas de clé dérivée.

---

## Sauvegarde / Restauration — Format portable

### Fichier `.kalix.backup`

```json
{
  "version": 1,
  "format": "kalix-backup-v1",
  "createdAt": "2026-11-21T15:30:00.000Z",
  "appVersion": "1.0.0",
  "platform": "flutter|web",
  "familyId": "uuid-famille",
  "encrypted": true,
  "encryption": {
    "algorithm": "AES-256-GCM",
    "kdf": "PBKDF2-SHA256|Argon2id",
    "iterations": 100000,
    "salt": "base64...",
    "iv": "base64..."
  },
  "checksum": "sha256:base64...",
  "payload": "base64..."  // JSON chiffré de toutes les entités
}
```

**Payload déchiffré** :
```json
{
  "schemaVersion": 6,
  "entities": {
    "accounts": [...],
    "transactions": [...],
    "budgets": [...],
    "goals": [...],
    "categories": [...],
    "recurring": [...],
    "attachments": [...], // Métadonnées seulement, fichiers à côté
    "family": {...},
    "persons": [...],
    "settings": {...}
  },
  "metadata": {
    "transactionCount": 1542,
    "accountCount": 4,
    "dateRange": { "from": "2024-01-01", "to": "2026-11-21" }
  }
}
```

**Processus restauration** :
1. Vérifier `checksum` (SHA-256 du payload chiffré)
2. Demander phrase secrète → Dériver clé → Déchiffrer payload
3. Valider `schemaVersion` ≤ version app actuelle
4. **Transaction DB atomique** : `BEGIN` → `DELETE` (ou `UPSERT` intelligent) → `INSERT` → `COMMIT`
5. Vérifier intégrité : Compteurs, totaux centimes, index familyId
6. Réindexer Dexie / SQLite

**Fichiers joints** : Stockés à côté du `.kalix.backup` dans dossier `attachments/` (structure plate, noms = `attachmentId.ext`)

---

## Synchronisation (Optionnelle) — Sécurité

### Modèle de menace
| Menace | Mitigation |
|--------|------------|
| Interception réseau | HTTPS obligatoire (TLS 1.3), Certificate Pinning (Flutter) |
| Serveur compromis | Pas de données financières en clair sur serveur (chiffrées client-side) |
| Conflit multi-appareil | ConflictLog + Resolution (last-write-wins + trace) |
| Perte syncQueue | Persistance locale + retry exponentiel + max 30j |
| Usurpation appareil | Appareil de confiance (deviceId) + révocation possible |

### SyncQueue (Local-first)
```typescript
interface SyncQueueItem {
  id: string;              // UUID
  familyId: string;
  entityType: string;      // 'transaction' | 'budget' | ...
  entityId: string;
  operation: 'create' | 'update' | 'delete';
  payload: string;         // JSON chiffré (même clé que DB locale)
  status: 'pending' | 'syncing' | 'synced' | 'conflict' | 'failed';
  retryCount: number;
  createdAt: Date;
  updatedAt: Date;
  serverVersion?: number;  // Pour détection conflit
}
```

**Résolution conflit** :
- `serverVersion === localVersion` → OK (déjà synced)
- `serverVersion > localVersion` → Conflit → `ConflictLog` + stratégie :
  - `lastWriteWins` (défaut) : Garder version la plus récente (updatedAt)
  - `manual` : User choisit (UI future)
- Trace complète conservée (audit)

---

## Banque — Sécurité spécifique

### Principe : Lecture seule, consentement explicite, révocable

```typescript
// packages/core/src/infrastructure/banking/adapters/BankingAdapter.ts

interface BankingAdapter {
  readonly providerId: string;        // 'gocardless' | 'budget-insight' | 'mock'
  readonly providerName: string;
  readonly supportedCountries: string[];
  readonly requiresConsent: boolean;
  readonly consentDurationDays: number; // 90 (PSD2)
  
  // OAuth flow
  getAuthorizationUrl(params: AuthParams): Promise<string>;
  exchangeCodeForToken(code: string, params: TokenParams): Promise<BankToken>;
  refreshToken(token: BankToken): Promise<BankToken>;
  revokeToken(token: BankToken): Promise<void>;
  
  // Data access (READ ONLY)
  fetchAccounts(token: BankToken): Promise<BankAccount[]>;
  fetchTransactions(token: BankToken, accountId: string, fromDate: Date): Promise<BankTransaction[]>;
  
  // Capabilities
  getCapabilities(): BankingCapabilities;
}

interface BankingCapabilities {
  realTimeBalance: boolean;
  transactionCategorization: boolean;
  pendingTransactions: boolean;
  sepaDirectDebit: boolean; // false v1
  sepaCreditTransfer: false; // false v1
}
```

**Sécurité tokens** :
- Stockés **chiffrés** en base locale (même chiffrement que données)
- **Jamais** en localStorage/SharedPreferences en clair
- Accès via `flutter_secure_storage` / `WebCrypto` uniquement
- Révocation : Suppression locale + appel API provider

**Déduplication import bancaire** :
```typescript
function detectDuplicates(
  existing: Transaction[], 
  incoming: BankTransaction[]
): { exact: Match[]; probable: Match[] } {
  const existingMap = new Map(
    existing.map(tx => [tx.importHash, tx])
  );
  
  return incoming.reduce((acc, tx) => {
    const hash = computeImportHash(tx.date, tx.amountCents, tx.label);
    if (existingMap.has(hash)) {
      acc.exact.push({ existing: existingMap.get(hash)!, incoming: tx });
    } else {
      // Fuzzy : même montant ±1%, date ±3j, similarité libellé > 80%
      const probable = findProbableMatch(existing, tx);
      if (probable) acc.probable.push({ existing: probable, incoming: tx });
    }
    return acc;
  }, { exact: [], probable: [] });
}
```

---

## RGPD — Droits utilisateur

| Droit | Implémentation |
|-------|----------------|
| **Accès** | Export complet (JSON + CSV + PDF) — `ExportService.exportAll()` |
| **Rectification** | Édition transaction/catégorie/compte — Historique modifications |
| **Effacement** | `anonymizeTransaction()` (30j) → `hardDeleteTransaction()` (owner + confirmation) |
| **Portabilité** | Format `.kalix.backup` standard, documenté, interopérable |
| **Limitation** | Mode "lecture seule" (toggle), pas de nouvelles transactions |
| **Opposition** | Pas de profilage, pas de tracking, pas de marketing |
| **Information** | Politique confidentialité intégrée (app + site), mise à jour notifiée |

**Registre activités** (Art. 30) :
```typescript
interface ActivityLogEntry {
  id: string;
  familyId: string;
  personId: string;
  activity: 'budget_create' | 'transaction_delete' | 'export' | 'backup' | 'banking_mock' | 'sync';
  timestamp: Date;
  details: Record<string, unknown>;
  familyIdIsolated: true;
  isDeletedExcluded: true;
}
```

---

## Checklist sécurité — Release

- [ ] Chiffrement au repos fonctionnel sur **toutes** plateformes (Web + Flutter 6 cibles)
- [ ] Phrase secrète : PBKDF2 100k (Web) / Argon2id 64MB (Flutter)
- [ ] Verrouillage auto : 5min inactivité + cycle vie app
- [ ] Montants : 100% centimes entiers, 0 float
- [ ] Isolation familyId : Tests de fuite cross-family = 0
- [ ] Soft delete : `isDeleted` filtré partout (repo, search, export, backup, sync)
- [ ] Sauvegarde : Chiffrée, checksum, restaurable cross-plateforme
- [ ] Banque : Mock only v1, tokens chiffrés, lecture seule, consentement 90j
- [ ] Auth : JWT httpOnly, magic link email, pas de mot de passe stocké
- [ ] Serveur : Secrets uniquement (AUTH_SECRET, DATABASE_URL), pas de données financières
- [ ] Dépendances : Audit `npm audit` / `flutter pub outdated` — 0 critique
- [ ] Headers sécurité : CSP, HSTS, X-Frame-Options, Referrer-Policy
- [ ] Tests pénétration : OWASP ZAP (Web), MobSF (Flutter) — Planifié v1.1
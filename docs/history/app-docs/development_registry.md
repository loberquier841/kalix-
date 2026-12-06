# KALIX Development Registry

*This file is the permanent, evolving registry of the entire KALIX project. It records high‑level steps, modules, missions, sub‑missions, technical tasks, dependencies, test requirements and status. It is updated after each development lot.*

---

## 1. Overview of Domains

| Domain ID | Domain Description | Owner / Primary Module | Status |
|-----------|--------------------|------------------------|--------|
| D01 | Architecture & Foundations | `lib/` core packages | In‑progress |
| D02 | Accounts, Profiles & Financial Management | `lib/models/account.dart`, `lib/services/account_service.dart` | Not started |
| D03 | Transactions, Transfers, Reimbursements & Recurring Ops | `lib/models/transaction.dart`, `lib/services/transaction_service.dart` | Not started |
| D04 | Budgets, Savings, Wealth & Goals | `lib/models/budget.dart`, `lib/services/budget_service.dart` | Not started |
| D05 | Bills, Subscriptions, Debts & Expenses | `lib/models/bill.dart`, `lib/services/bill_service.dart` | Not started |
| D06 | Statistics, Charts, Reports & Forecasts | `lib/services/report_service.dart` | Not started |
| D07 | Local & Remote AI Assistant | `lib/ai/` | Not started |
| D08 | Controlled Memory & Smart Search | `lib/search/` | Not started |
| D09 | Automations, Rules, Workflows & Agents | `lib/automation/` | Not started |
| D10 | Productivity: Tasks, Projects, Calendar & Notes | `lib/productivity/` | Not started |
| D11 | Document Handling (PDF, Spreadsheet, Slides, OCR) | `lib/documents/` | Not started |
| D12 | Universal Control Center & Dashboards | `lib/ui/dashboard/` | Not started |
| D13 | Widgets, Theming & Extensions | `lib/ui/widgets/` | Not started |
| D14 | Hardware Integration (NFC, QR, Bluetooth, Wi‑Fi, GPS) | `lib/hardware/` | Not started |
| D15 | Digital Wallet & Loyalty Cards | `lib/wallet/` | Not started |
| D16 | Secure Sync (Mac ↔ Android) | `lib/services/sync_service.dart` | In‑progress |
| D17 | External Connectivity & Integrations | `lib/integrations/` | Not started |
| D18 | Security, Encryption, Auth & Recovery | `lib/security/` | In‑progress |
| D19 | Backups, Restore & Migrations | `lib/backup/` | Not started |
| D20 | Multi‑Platform Apps (macOS, Android, Windows, Linux, iOS, iPadOS) | `lib/platform/` | In‑progress |
| D21 | Web Version (Remote Hosted) | `web/` | Not started |
| D22 | Performance, Memory, Battery & Optimisation | `lib/performance/` | Not started |
| D23 | Accessibility, UX & UI Design | `assets/design/` | Not started |
| D24 | Premium Design, Visual Effects & Animations | `assets/animations/` | Not started |
| D25 | Module Catalogue, Plugins & Public API | `lib/api/` | Not started |
| D26 | Distribution, Updates & Maintenance | `scripts/` | Not started |
| D27 | Documentation, Tests, Quality & Reliability | `docs/`, `test/` | Ongoing |
| D28 | Other Previously Specified Requirements | – | Ongoing |
| D29 | Device Connectivity & Communication | `lib/connect/` | – | Not started |

---

## 2. Mission Structure (High‑Level)

| Mission ID | Description | Related Domains | Dependent Missions | Status |
|------------|-------------|-----------------|--------------------|--------|
| M01 | **Secure Key Store & Cryptographic Foundations** | D01, D18, D16 | – | In‑progress |
| M02 | **Crypto Pairing Service** (device‑to‑device pairing) | D16, D18 | M01 | In‑progress |
| M03 | **Account & Profile Management** | D02, D01 | M01 | Not started |
| M04 | **Transaction Engine** | D03, D01 | M03 | Not started |
| M05 | **Budget & Goal Engine** | D04, D01 | M04 | Not started |
| M06 | **Bill & Subscription Tracker** | D05, D01 | M04 | Not started |
| M07 | **Reporting & Forecasting** | D06, D01 | M05, M06 | Not started |
| M08 | **Local AI Assistant** | D07, D01 | – | Not started |
| M09 | **Automation & Workflow Engine** | D09, D01 | – | Not started |
| M10 | **Productivity Suite** (tasks, projects, calendar, notes) | D10, D01 | – | Not started |
| M11 | **Document Import/Export & OCR** | D11, D01 | – | Not started |
| M12 | **Control Center & Dashboard UI** | D12, D13, D23 | – | Not started |
| M13 | **Hardware Integration Layer** | D14, D01 | – | Not started |
| M14 | **Digital Wallet** | D15, D18 | – | Not started |
| M15 | **Secure Synchronisation** (end‑to‑end encrypted) | D16, D18 | M01, M02 | Not started |
| M16 | **Web Front‑end & API** | D21, D25 | – | Not started |
| M17 | **Performance Optimisation** | D22, D01 | – | Not started |
| M18 | **Accessibility & Premium UI** | D23, D24 | – | Not started |
| M19 | **Distribution & Update System** | D26, D01 | – | Not started |
| M20 | **Comprehensive Test Suite** | D27 | All other missions | Ongoing |
| M21 | **KALIX CONNECT – Device Discovery** | D29, D16, D18 | M02 | Not started |
| M22 | **KALIX CONNECT – Secure Pairing** | D29, D16, D18 | M02, M21 | Not started |
| M23 | **KALIX CONNECT – Wi-Fi Direct Communication** | D29, D16, D01 | M22 | Not started |
| M24 | **KALIX CONNECT – Bluetooth/BLE** | D14, D29, D18 | M22 | Not started |
| M25 | **KALIX CONNECT – NFC** | D14, D29, D18 | M22 | Not started |
| M26 | **KALIX CONNECT – QR Codes & USB** | D14, D29, D01 | M22 | Not started |
| M27 | **KALIX CONNECT – Central Connection Manager** | D29, D12, D13 | M22, M23 | Not started |
| M28 | **KALIX CONNECT – Multi-Platform Support** | D20, D29, D01 | M23, M24, M25 | Not started |
| M29 | **KALIX CONNECT – Security & Privacy** | D18, D29, D01 | M21, M22 | Not started |
| M30 | **KALIX CONNECT – Tests & Validation** | D27, D29 | M21–M29 | Not started |

---

## 3. Task Catalogue (selected examples)

*Each task is a small, implementable unit. Status values: `TODO`, `IN‑PROGRESS`, `BLOCKED`, `DONE`.*

### 3.1 Security & Crypto (Domain D18)

| Task ID | Description | Module/File | Depends On | Status |
|---------|-------------|-------------|------------|--------|
| S001 | Review and harden `SecureStorageKeyStore` – add try/catch around constructor | `lib/services/secure_key_store.dart` | – | DONE (audit) |
| S002 | Add configurable flag `allowPlaintextFallback` and enforce secure‑only mode on production | `lib/services/crypto_service.dart` | S001 | DONE |
| S003 | Implement graceful error handling when both stores fail – show UI dialog | `lib/ui/error_dialog.dart` | S001 | DONE |
| S004 | Ensure `AppScope.activeUserId` is set before `CryptoService` init – add guard in `main.dart` | `lib/main.dart` | – | DONE |
| S005 | Write unit tests for fallback scenarios (secure store unavailable, preferences fallback) | `test/services/crypto_service_secure_fallback_test.dart` | S002, S003 | DONE – 3/3 tests passing |

### 3.2 Sync Service (Domain D16)

| Task ID | Description | Module/File | Depends On | Status |
|---------|-------------|-------------|------------|--------|
| SY001 | Design data model for encrypted sync payload (deviceId, encrypted blob, timestamp) | `lib/models/sync_payload.dart` | S002 | TODO |
| SY002 | Implement `SyncService.encryptPayload` using master key from `CryptoService` | `lib/services/sync_service.dart` | SY001 | TODO |
| SY003 | Add mDNS discovery stub (desktop) – placeholder for later BLE implementation | `lib/hardware/discovery.dart` | – | TODO |
| SY004 | Write integration test: device A encrypts, device B decrypts using exchanged public key | `test/services/sync_service_test.dart` | SY002 | TODO |

### 3.3 Account Management (Domain D02)

| Task ID | Description | Module/File | Depends On | Status |
|---------|-------------|-------------|------------|--------|
| AC001 | Define `Account` model (id, name, type, balance, currency) | `lib/models/account.dart` | – | IN_PROGRESS |
| AC002 | Implement `AccountService` CRUD with local SQLite storage | `lib/services/account_service.dart` | AC001 | DONE |
| AC003 | Add unit tests for account creation, update, deletion | `test/services/account_service_test.dart` | AC002 | DONE |

### 3.4 KALIX CONNECT (Domain D29)

| Task ID | Description | Module/File | Depends On | Status |
|---------|-------------|-------------|------------|--------|
| CT001 | Design data model for device discovery (deviceId, capabilities, platform, timestamp) | `lib/connect/models/device_model.dart` | – | TODO |
| CT002 | Implement mDNS/DNS-SD discovery for KALIX devices on local network | `lib/connect/discovery/mdns_service.dart` | CT001 | TODO |
| CT003 | Implement secure device pairing with QR code generation and verification | `lib/connect/pairing/pairing_service.dart` | CT001, M02 | TODO |
| CT004 | Implement Wi-Fi Direct communication between authorized devices | `lib/connect/communication/wifi_service.dart` | CT003 | TODO |
| CT005 | Implement Bluetooth/BLE discovery and communication | `lib/connect/communication/bluetooth_service.dart` | CT003 | TODO |
| CT006 | Implement NFC reading and tag identification | `lib/connect/hardware/nfc_service.dart` | – | TODO |
| CT007 | Implement QR code pairing and information sharing | `lib/connect/pairing/qr_pairing.dart` | CT003 | TODO |
| CT008 | Create Central Connection Manager with device list, state, and permissions | `lib/connect/manager/connection_manager.dart` | CT002, CT003, CT004 | TODO |
| CT009 | Implement multi-platform sync between authorized devices (preferences, categories, accounts, transactions, budgets, goals) | `lib/connect/sync/sync_service.dart` | CT004, CT005 | TODO |
| CT010 | Write integration tests: device A discovers B, pairs, exchanges encrypted data | `test/connect/integration_test.dart` | CT001–CT009 | TODO |

*... (similar tables for each domain would be added as the project progresses) ...*

---

## 4. Test Matrix

| Test Suite | Covered Domains | Key Scenarios |
|------------|----------------|---------------|
| Unit Tests (`test/`) | All modules | Individual class/method correctness |
| Integration Tests (`integration_test/`) | Sync, Crypto, UI | End‑to‑end encrypted sync, UI flows, error handling |
| UI Tests (`flutter test -p chrome`) | Dashboard, Widgets | Visual regression, theming |
| Performance Benchmarks (`scripts/perf/`) | Performance, Battery | Startup time, memory footprint |

---

## 5. Updating the Registry

After **every** development lot (code change, test addition, bug‑fix), the following steps must be performed:
1. Commit the code change (manual – user will run `git add/commit`).
2. Open this file and:
   - Mark the completed task as `DONE`.
   - Add new tasks that emerged from the work.
   - Update mission/status columns.
   - Reference any new test files in the Test Matrix.
3. Run the full test suite (`flutter test --no-pub && flutter analyze --no-pub`).
4. Record the result next to the task (e.g., `DONE – tests passed`).

---

## 6. Next Immediate Development Lot (Suggested)

**Lot 1 – Secure Storage Enhancements**
1. Implement **S002** (configurable plaintext fallback flag).
2. Implement **S003** (graceful UI error handling).
3. Implement **S004** (ensure `AppScope.activeUserId` guard).
4. Add corresponding unit tests (**S005**).
5. Run `flutter test --no-pub` and `flutter analyze --no-pub`.
6. Update this registry with statuses.

*Future lots will be selected based on dependency graph and risk priority.*

---

*Generated by Antigravity – the permanent development registry for KALIX.*
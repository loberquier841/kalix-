# ARCHITECTURE.md

## High‑level architecture

```
KALIX (Flutter)
├─ lib/
│  ├─ models/            # Plain data classes (e.g. Account, Transaction)
│  ├─ services/          # Business‑logic services (e.g. TransactionService)
│  ├─ repositories/      # Data‑access abstraction over SQLite/SQLCipher
│  ├─ pages/             # UI screens (Dashboard, Transactions, Accounts…)
│  ├─ widgets/           # Re‑usable UI components
│  ├─ theme/              # Design‑system definition (colors, typography…)
│  └─ main.dart          # Application entry point, Provider setup
│
├─ android/               # Android Gradle project (package = fr.kalix.kalix)
├─ ios/                   # Xcode project (bundle id = fr.kalix.kalix)
├─ macos/                 # macOS Flutter runner
├─ windows/               # Windows runner (resource .rc updated)
├─ linux/                 # Linux runner (CMake, GTK ID = fr.kalix.kalix)
└─ pubspec.yaml          # Dependencies, assets, fonts
```

### Data flow
1. UI widgets call methods on **services** (e.g. `TransactionService.add`).
2. Services delegate to **repositories** which execute SQL on the encrypted SQLite database.
3. Repositories return plain model objects; services may apply validation, business rules, and emit events via `Provider`.
4. `AppState` (a `ChangeNotifier` provided at the top of the widget tree) listens to these events and notifies UI for live updates.

### Platform‑specific layers
- **Android / iOS**: Flutter native integration, icons, splash screens.
- **macOS / Windows / Linux**: Flutter runners, CMake/Gradle, native resources (icons, `.desktop` file, Windows RC). All share the same Dart code.

The architecture is deliberately **layered** to keep UI independent from persistence, which eases testing and future migration (e.g., to a cloud sync).

# KALIX — Installation guide for Linux

## Supported distributions

This application has been tested and is known to work on:
- Ubuntu 22.04 LTS / 24.04 LTS
- Debian 12 (Bookworm)
- Linux Mint 21 / 22
- Fedora 38 / 39 / 40
- Pop!_OS 22.04 / 24.04

## Prerequisites

### System requirements
- 64-bit Linux distribution
- GTK 3.36+ (for the native desktop gateway)
- Flutter 3.22+ with Linux support
- Git (for development)

### Flutter setup

If you haven't set up Flutter for Linux, follow the official guide:
<https://docs.flutter.dev/development/linux/>

The key steps are:
1. Install Flutter following <https://docs.flutter.dev/get-started/install>
2. Run `flutter doctor` and fix any reported issues
3. Enable the Linux plugin: `flutter config --enable-linux-desktop`
4. Install required system dependencies:
   - On Ubuntu/Debian: `sudo apt install -y libgtk-3-dev liblzo2-dev libxml2-dev`
   - On Fedora: `sudo dnf install -y gtk3-devel liblzo2-devel libxml2-devel`
   - On Pop!_OS: same as Ubuntu/Debian apt commands

## Building from source

### Method 1: Using Flutter (recommended)
```bash
# Clone the repository
git clone https://github.com/kalix-app/kalix.git
cd kalix/kalix

# Get dependencies
flutter pub get

# Build for Linux
flutter build linux --release

# The binary will be at build/linux/x86_64/release/bundle/kalix
```

### Method 2: Using CMake (advanced)
```bash
# From the project root
mkdir -p build && cd build
cmake -S kalix/linux -B build-cmake
cmake --build build-cmake --target kalix

# Install
cmake --install build-cmake --prefix /usr/local
```

## Running the application

### From built bundle
```bash
# After flutter build linux
./build/linux/x86_64/release/bundle/kalix

# Or run directly
flutter run -d linux
```

### From package manager (if available)
Check if your distribution packages KALIX:
- Ubuntu/Debian: Check `apt search kalix` or `flatpak search kalix`
- Fedora: Check `dnf search kalix`
- Flatpak: `flatpak install org.kalix.Kalix`

## First run

On first launch, the application will:
1. Create the local database at `~/.local/share/kalix/kalix.db`
2. Create the default "Compte principal" account if none exists
3. Show the welcome screen if no profile is set up
4. Display the dashboard with your financial data

## Application structure

### Navigation (key indices)
- 0: Accueil (Dashboard)
- 1: Budget
- 2: Transactions
- 3: Catégories
- 4: Objectifs
- 5: Prévisions
- 6: Patrimoine
- 7: IA KALIX
- 8: Rapports
- 9: Documents
- 10: Notifications
- 11-14: Modules planifiés
- 15: **Comptes** — Gestion des comptes financiers locaux
- 16: Paramètres
- 17: Mon profil
- 18: Sécurité

### Keyboard shortcuts (Linux)
- `Ctrl+N` : Nouvelle transaction
- `Ctrl+F` : Recherche
- `Ctrl+,` : Préférences
- `Ctrl+B` : Sauvegardes
- `Ctrl+E` : Export CSV
- `Ctrl+I` : Import CSV
- `Ctrl+R` : Restaurer sauvegarde
- `Ctrl+\` : Basculer barre latérale
- `Ctrl+1` à `Ctrl+9` : Navigation modules 1-9
- `Ctrl+0` : Module 10

### Key features
- **Comptes financiers** : Gestion de comptes réels (courant, épargne, espèces, crédit, investissement)
- **Transactions** : Revenus, dépenses, transferts entre comptes
- **Rapprochement** : Vérification des transactions avec les relevés réels
- **Sauvegardes** : Export/import CSV, sauvegardes SQLite chiffrées avec comptes
- **Statistiques** : Solde par compte, historique mensuel, rapports de budget
- **IA KALIX** : Analyse locale des patterns de dépenses

## Troubleshooting

### Common issues
1. **Missing GTK dependencies**: Install the system GTK dev packages listed above
2. **Flutter not enabled for Linux**: Run `flutter config --enable-linux-desktop`
3. **Database not found**: Ensure the data directory exists — the app creates it automatically at `~/.local/share/kalix/`
4. **libsecret not found**: Install `libsecret-1-0` (`sudo apt install libsecret-1-0`) for system keyring integration. Without it, encryption falls back to application storage.
5. **Performance issues**: The app uses integer centimes for all calculations — this is intentional for precision

### Logs
Application logs are written to the system journal. Check with:
```bash
journalctl -u kalix  # if running as a service
# or view Flutter's stdout/stderr in the terminal
```

## Backup and restore

### Local backups
The application supports local backups via:
- Menu: Paramètres → Sauvegardes → Exporter
- Format: JSON chiffré par phrase de passe (Argon2id)
- Emplacement: Choisi par l'utilisateur (disque, USB, dossier)

### Inclusion of accounts
Accounts are included in local backups. When restoring, all accounts, their types, currencies, and initial balances are restored along with transactions, budgets, and goals.

### Restoration
```bash
# From the GUI: Paramètres → Sauvegardes → Restaurer
# Or from command line using the backup tool
kalix_backup restore <chemin_vers_la_sauvegarde>
```

## See also
- `docs/INSTALL_MACOS.md` — macOS installation
- `docs/INSTALL_WINDOWS.md` — Windows installation
- `docs/OFFICIAL_README.md` — General overview
- `kalix/lib/services/backup_service.dart` — Backup service details
- `kalix/lib/pages/accounts_page.dart` — Accounts page documentation
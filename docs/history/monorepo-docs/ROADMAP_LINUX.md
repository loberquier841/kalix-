# KALIX Flutter — Roadmap Linux (Official)

## Vision

**Linux = macOS visual experience adapted to Linux.** Not a traditional desktop UI.

Reference: macOS implementation (`macos/Runner/MainFlutterWindow.swift`)

---

## Status: PHASE 1 COMPLETE ✅ + AUDIT FIXES APPLIED ✅

### ✅ Core Window & Shell (Done)
- [x] GTK window with no titlebar (`gtk_window_set_titlebar(nullptr)`)
- [x] **Window dragging on background** (GTK GestureDrag, like macOS `isMovableByWindowBackground`)
- [x] **Fullscreen support** (F11 key handler, persists via GSettings)
- [x] Full-size content view (Flutter draws entire window)
- [x] Default size 1440×900, min 1000×650 (matches macOS)
- [x] Window icon from hicolor theme
- [x] Window state persistence via GSettings (`fr.kalix.kalix`) — includes maximized & fullscreen
- [x] Transparent background for Flutter content

### ✅ Desktop Integration (Done)
- [x] `.desktop` file: `Exec=kalix`, `Icon=fr.kalix.kalix`, `StartupWMClass=fr.kalix.kalix`
- [x] Hicolor icons: 16, 24, 32, 48, 64, 128, 256, 512px
- [x] GSettings schema compilation & installation
- [x] AppImage build script (linuxdeploy + appimagetool)
- [x] DEB package config with libsecret-1-0, xdg-utils deps + postinst/postrm scripts
- [x] RPM spec with all icon sizes, GSettings schema, %post/%postun scripts
- [x] Flatpak manifest (runtime 24.08, xdg-documents access)

### ✅ Keyboard Shortcuts (Done)
- [x] Ctrl+N: New transaction
- [x] **Ctrl+Shift+F: Search** (avoids system Ctrl+F conflict)
- [x] **Ctrl+Shift+, : Preferences** (avoids DE conflict)
- [x] **Ctrl+K: Search everywhere** (VS Code/Spotlight style)
- [x] Ctrl+B: Backups
- [x] Ctrl+E: Export CSV
- [x] Ctrl+I: Import CSV
- [x] Ctrl+R: Restore backup
- [x] Ctrl+\: Toggle sidebar
- [x] Ctrl+1-9: Navigate modules
- [x] **Ctrl+Shift+W: Close window** (avoids WM Ctrl+W conflict)
- [x] **Ctrl+Shift+Q: Quit** (avoids WM Ctrl+Q conflict)

### ✅ Secure Storage (Fixed)
- [x] `flutter_secure_storage_linux` (libsecret backend) with explicit `LinuxOptions.defaultOptions`
- [x] **No silent fallback** — throws StateError if libsecret unavailable (prevents plaintext master key)
- [x] Key renamed to `kalix_master_key` (brand consistency)
- [x] PIN/biometrics/backup codes work identically to macOS

### ✅ Storage Paths (Brand Consistency)
- [x] Database: `~/.local/share/kalix/kalix.db` (was `tena_budget.db`)
- [x] Documents: `~/.local/share/kalix/kalix_attachments/` (was `tena_attachments/`)
- [x] Backups default: `~/Documents/kalix/Backups/` (XDG-compliant on Linux)

### ✅ UI Parity (Inherited from Shared Dart Code)
- [x] TenaSidebar (collapsible, search, context menus on long-press, **position-aware**)
- [x] TenaCard, FinanceChart, LockScreen, TransactionQuickSheet
- [x] TenaColors, TenaSpacing, TenaRadius, TenaShadows
- [x] Dark/Light themes via `TenaSemanticColors`
- [x] All financial features: accounts, transactions, budgets, goals, stats, documents, backups

### ✅ Quality Gates (Passing)
- [x] `flutter analyze`: 0 errors (only pre-existing info lints)
- [x] `flutter test`: 300+ tests passing (database, crypto, security, backup, etc.)

---

## PHASE 2: VALIDATION ON LINUX HARDWARE ⏳

### Required (Blockers for Release)
- [ ] **Build on Linux**: `flutter build linux --release` on Ubuntu 22.04+/Debian 12/Fedora 38+
- [ ] **Run binary**: `./build/linux/x64/release/bundle/kalix`
- [ ] **Visual verification**: Dashboard, Transactions, Accounts, Budgets, Stats, Settings, Dialogs
- [ ] **Window behavior**: Resize, maximize, **drag to move**, **fullscreen (F11)**, restore position/size, close
- [ ] **Shortcuts**: All Ctrl+ combinations work (no system conflicts)
- [ ] **Secure storage**: libsecret reads/writes PIN, biometrics unavailable without PIN, **no silent fallback**
- [ ] **File operations**: Import/export CSV, backup restore, document open
- [ ] **Notifications**: libnotify integration (if implemented)
- [ ] **Theme**: Dark/Light switch, system theme detection
- [ ] **Multi-monitor**: Window restores on correct monitor
- [ ] **HiDPI**: Fractional scaling works correctly

### Packaging Validation
- [ ] DEB: `dpkg -i kalix_1.0.0-1_amd64.deb` → launches from app menu, postinst runs
- [ ] RPM: `rpm -i kalix-1.0.0-1.x86_64.rpm` → launches from app menu, %post runs
- [ ] Flatpak: `flatpak-builder build-dir org.kalix.Kalix.yml` → runs
- [ ] AppImage: `./build_appimage.sh` → runs standalone (glibc 2.31+)

### CI/CD
- [ ] GitHub Actions: Linux build matrix (Ubuntu latest, Debian stable)
- [ ] Artifact upload: AppImage, DEB, RPM
- [ ] Auto-publish on tag (optional)

---

## PHASE 3: POLISH & PARITY 🎯

### Visual Polish
- [ ] Verify titlebar area rendering (Flutter draws custom header)
- [ ] Window shadow/blur on Wayland (GTK4 future)
- [ ] High-DPI scaling (fractional scaling)
- [ ] Cursor themes (resize, text, pointer)

### System Integration
- [ ] xdg-desktop-portal for file picking (GTK4)
- [ ] Global shortcut registration (Ctrl+Shift+K for quick add)
- [ ] System tray / status indicator (optional)
- [ ] MPRIS / media controls (N/A)

### Accessibility
- [ ] Orca screen reader labels
- [ ] High contrast mode detection
- [ ] Large text scaling

---

## PHASE 4: DOCUMENTATION & RELEASE 📦

- [ ] Update `docs/INSTALL_LINUX.md` with verified steps
- [ ] Update `docs/QA_LINUX.md` with test results
- [ ] Create `CHANGELOG_LINUX.md`
- [ ] Tag v1.0.0-linux
- [ ] Publish release assets

---

## Architecture Decisions (Locked)

| Decision | Rationale |
|----------|-----------|
| No GTK HeaderBar | Matches macOS transparent titlebar; Flutter owns full window |
| GSettings for window state | Equivalent to macOS UserDefaults |
| libsecret for secure storage | Equivalent to macOS Keychain |
| Ctrl modifier for shortcuts | Linux convention; Cmd reserved for WM |
| Hicolor icon theme | Freedesktop standard |
| `.desktop` StartupWMClass | Correct app matching for WM |

---

## Non-Goals (Explicitly Out of Scope)

- Traditional desktop menubar (File/Edit/View...)
- Multiple document windows
- Native GTK dialogs (Flutter renders all UI)
- System titlebar with app menu
- GTK3 → GTK4 migration (future)

---

## Validation Checklist (Per-Release)

```
[ ] flutter analyze --platform linux
[ ] flutter test (all)
[ ] flutter build linux --release
[ ] ./build/linux/x86_64/release/bundle/kalix
[ ] Visual: Dashboard matches macOS
[ ] Visual: Transactions matches macOS
[ ] Visual: Accounts matches macOS
[ ] Visual: Budgets matches macOS
[ ] Visual: Statistics matches macOS
[ ] Visual: Settings matches macOS
[ ] Visual: Lock screen matches macOS
[ ] Shortcuts: All Ctrl+ combos
[ ] Window: Resize, maximize, restore
[ ] Secure: PIN create/verify/remove
[ ] Secure: Biometrics (if hw available)
[ ] Files: Import CSV, Export CSV
[ ] Files: Backup create/restore
[ ] Packaging: DEB installs & launches
[ ] Packaging: RPM installs & launches
[ ] Packaging: Flatpak builds & runs
[ ] Packaging: AppImage runs standalone
```

---

## Timeline

| Phase | Target |
|-------|--------|
| Phase 1 (Core) | ✅ Complete |
| Phase 2 (Validation) | Requires Linux hardware |
| Phase 3 (Polish) | Post-validation |
| Phase 4 (Release) | Post-polish |

---

**Decision Authority**: This roadmap reflects the official direction: **Linux = macOS visual experience adapted to Linux.** No traditional desktop UI refactoring.
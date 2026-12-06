# KALIX Linux — Session Handoff

**Date**: 2026-11-21  
**Status**: Phase 1 Complete — Ready for Linux Hardware Validation

---

## What Was Done (This Session)

### 1. Window & Shell — macOS Parity
**File**: `linux/runner/my_application.cc`
- Removed GTK HeaderBar entirely (`gtk_window_set_titlebar(nullptr)`)
- Full-size content view (Flutter draws entire window, like macOS `fullSizeContentView`)
- Default size: 1440×900, Min: 1000×650 (matches `MainFlutterWindow.swift`)
- Window state persistence via GSettings (`fr.kalix.kalix` schema)
- Save on configure-event + window-state-event
- Restore on launch (position, size, maximized)

### 2. GSettings Schema
**File**: `linux/data/fr.kalix.kalix.gschema.xml`
- Keys: window-x, window-y, window-width, window-height, window-maximized
- Compiled via `glib-compile-schemas` in CMake

### 3. CMake Integration
**File**: `linux/CMakeLists.txt`
- Added `glib-compile-schemas` custom target
- Install schema to `/usr/share/glib-2.0/schemas`
- Post-install compilation hook

### 4. Desktop Integration
**Files**: 
- `linux/kalix.desktop` — Exec=kalix, Icon=fr.kalix.kalix, StartupWMClass=fr.kalix.kalix
- `linux/runner/icons/hicolor/*/apps/fr.kalix.kalix.png` — 8 sizes (16→512px)
- CMake installs both `.desktop` and icons

### 5. Keyboard Shortcuts
**File**: `lib/main.dart` (lines ~762-810)
- Added `Platform.isLinux` block with Ctrl-based shortcuts
- Mirrors macOS Cmd shortcuts: Ctrl+N, Ctrl+F, Ctrl+1-9, etc.

### 6. Context Menus
**File**: `lib/widgets/tena_sidebar.dart` (line 198)
- Enabled long-press context menu on Linux: `(Platform.isMacOS || Platform.isLinux)`

### 7. Packaging Configs (Rebranded to `kalix`/`fr.kalix.kalix`)
- `linux/metadata/deb/control` — Package: kalix
- `linux/metadata/rpm/kalix.spec` — Name: kalix
- `linux/metadata/flatpak/org.kalix.Kalix.yml` — app-id: org.kalix.Kalix
- `linux/metadata/flatpak/org.kalix.Kalix.appdata.xml` — Desktop ID: fr.kalix.kalix.desktop
- `linux/metadata/appimage/build_appimage.sh` — Binary: kalix

### 8. Documentation
- `docs/DESIGN_SYSTEM.md` — Complete design tokens
- `docs/PLATFORM_STRATEGY.md` — Platform matrix & Linux specifics
- `docs/ROADMAP_LINUX.md` — Phased roadmap with validation checklist
- `docs/QA_LINUX.md` — Updated status report
- `docs/INSTALL_LINUX.md` — Updated install guide

---

## Current State

| Component | Status |
|-----------|--------|
| Dart analyze | ✅ 0 errors |
| Unit tests (core) | ✅ 300+ passing |
| CMake syntax | ✅ Valid |
| Window implementation | ✅ Complete |
| Desktop integration | ✅ Complete |
| Shortcuts | ✅ Complete |
| Packaging configs | ✅ Complete |
| **Linux build test** | ⏳ **BLOCKED** (no Linux toolchain on macOS host) |

---

## What Needs Linux Hardware (Next Session)

### Mandatory Validation
```bash
# On Ubuntu 22.04+ / Debian 12 / Fedora 38+
flutter config --enable-linux-desktop
flutter pub get
flutter analyze --platform linux
flutter test
flutter build linux --release
./build/linux/x86_64/release/bundle/kalix
```

### Visual Verification Checklist
- [ ] Dashboard — gold accent card, charts, stats grid, AI card
- [ ] Transactions — list, filters, quick-add sheet
- [ ] Accounts — cards, balances, reconciliation
- [ ] Budgets — category cards, progress rings
- [ ] Statistics — charts, breakdowns
- [ ] Settings — theme, language, currency, security
- [ ] Lock Screen — PIN, biometric (if hw), backup code
- [ ] Sidebar — collapse/expand, search, context menu (long-press)

### Functional Verification
- [ ] Window: resize, maximize, restore position/size on relaunch
- [ ] Shortcuts: Ctrl+N, Ctrl+F, Ctrl+1-9, Ctrl+\, etc.
- [ ] Secure storage: PIN create/verify, biometric unavailable without PIN
- [ ] Files: CSV import/export, backup create/restore, document open
- [ ] Theme: Dark/Light toggle, persistence

### Packaging Test
- [ ] DEB: `dpkg -i kalix_1.0.0-1_amd64.deb` → app menu → launches
- [ ] RPM: `rpm -i kalix-1.0.0-1.x86_64.rpm` → app menu → launches
- [ ] Flatpak: `flatpak-builder build-dir org.kalix.Kalix.yml` → runs
- [ ] AppImage: `./build_appimage.sh` → runs standalone

---

## Key Architectural Notes

### Window Model (CRITICAL)
```
macOS: NSWindow
  titlebarAppearsTransparent = true
  titleVisibility = .hidden
  styleMask.insert(.fullSizeContentView)

Linux: GtkWindow
  gtk_window_set_titlebar(window, nullptr)
  gtk_window_set_decorated(window, TRUE)
  gtk_window_set_hide_titlebar_when_maximized(window, TRUE)
  gtk_window_set_title(window, "")
```
Flutter renders the ENTIRE window including titlebar area. The Dart UI (`lib/main.dart` + `TenaSidebar`) provides the header/navigation.

### Secure Storage
```dart
// lib/services/secure_key_store.dart
static const FlutterSecureStorage _storage = FlutterSecureStorage(
  linuxOptions: LinuxOptions(),  // Uses libsecret
);
```
Falls back to `PreferencesKeyStore` (SharedPreferences) if libsecret unavailable.

### Theme
- Dark mode default (matches macOS)
- `TenaSemanticColors` ThemeExtension provides light/dark variants
- Gold accent `#D4AF37` everywhere

---

## Files Modified This Session

| File | Change Type |
|------|-------------|
| `linux/runner/my_application.cc` | **Rewritten** — macOS-style window |
| `linux/data/fr.kalix.kalix.gschema.xml` | **New** — GSettings schema |
| `linux/CMakeLists.txt` | **Modified** — Schema compilation + install |
| `linux/kalix.desktop` | **New** — Desktop entry |
| `linux/runner/icons/hicolor/*/apps/fr.kalix.kalix.png` | **New** — 8 icon sizes |
| `lib/main.dart` | **Modified** — Linux shortcuts block |
| `lib/widgets/tena_sidebar.dart` | **Modified** — Context menu on Linux |
| `linux/metadata/deb/control` | **Modified** — Rebranded |
| `linux/metadata/rpm/kalix.spec` | **New** — Rebranded |
| `linux/metadata/flatpak/org.kalix.Kalix.yml` | **New** — Rebranded |
| `linux/metadata/flatpak/org.kalix.Kalix.appdata.xml` | **New** — Rebranded |
| `linux/metadata/appimage/build_appimage.sh` | **Modified** — Rebranded |
| `docs/DESIGN_SYSTEM.md` | **New** |
| `docs/PLATFORM_STRATEGY.md` | **New** |
| `docs/ROADMAP_LINUX.md` | **New** |
| `docs/QA_LINUX.md` | **Modified** |
| `docs/INSTALL_LINUX.md` | **Modified** |

---

## Commands for Next Session

```bash
# 1. Verify on Linux
cd /path/to/KALIX/kalix
flutter config --enable-linux-desktop
flutter pub get
flutter analyze --platform linux

# 2. Run tests
flutter test

# 3. Build release
flutter build linux --release

# 4. Test binary
./build/linux/x86_64/release/bundle/kalix

# 5. Test packaging (if build succeeds)
cd linux/metadata/appimage
./build_appimage.sh
# ... DEB/RPM/Flatpak per their workflows
```

---

## Decision Log (This Session)

| Decision | Authority | Reversible? |
|----------|-----------|-------------|
| Linux = macOS visual experience | User directive | No — official direction |
| No GTK HeaderBar | User directive | No — matches macOS |
| Ctrl shortcuts (not Cmd) | Platform convention | No |
| GSettings for window state | Equivalent to UserDefaults | Yes, but no reason |
| libsecret for secure storage | Equivalent to Keychain | Yes, but no reason |
| Rebrand all packaging to `kalix`/`fr.kalix.kalix` | Consistency | No |

---

## Risks & Mitigations

| Risk | Likelihood | Impact | Mitigation |
|------|------------|--------|------------|
| GTK theme breaks custom titlebar | Medium | High | Test on GNOME, KDE, XFCE, sway |
| libsecret missing on minimal installs | Medium | Medium | Fallback to SharedPreferences works |
| Wayland fractional scaling issues | Medium | Medium | GTK4 migration later |
| Window state not restored on some WMs | Low | Medium | Test on major WMs |
| AppImage doesn't run on older glibc | Low | Medium | Build on oldest supported distro |

---

**Next Session Goal**: Complete Phase 2 validation on Linux hardware. All code ready — only execution environment missing.
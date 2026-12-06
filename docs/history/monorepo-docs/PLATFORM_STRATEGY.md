# KALIX Platform Strategy

## Core Principle

**One codebase, native experiences.** The Flutter application shares 95%+ of Dart code across all platforms. Platform-specific code is limited to:
- Window/shell integration (1-2 files per platform)
- Native menu bar / system tray
- Platform-specific shortcuts
- File picker / system dialogs
- Secure storage backend

---

## Platform Matrix

| Feature | macOS | Linux | Windows | Android | iOS | Web |
|---------|-------|-------|---------|---------|-----|-----|
| **UI Framework** | Flutter | Flutter | Flutter | Flutter | Flutter | Flutter |
| **Window Model** | Transparent titlebar, full content | No titlebar, full content | Custom titlebar | Full screen | Full screen | Browser tab |
| **Navigation** | Sidebar + Cmd shortcuts | Sidebar + Ctrl shortcuts | Sidebar + Win shortcuts | Bottom nav + drawer | Bottom nav + drawer | Responsive sidebar |
| **Secure Storage** | Keychain (no iCloud) | libsecret / Secret Service | DPAPI | Android Keystore | Keychain | IndexedDB (encrypted) |
| **Notifications** | Native (UserNotifications) | libnotify / DBUS | Windows Toast | FCM / Local | APNs / Local | Web Push |
| **File System** | Sandbox + Open panel | XDG + xdg-open | KnownFolders + picker | Scoped Storage | App Groups | OPFS / Downloads |
| **Window State** | UserDefaults | GSettings | Registry | N/A | N/A | localStorage |
| **Menu Bar** | Native NSMenu | GTK App Menu / Headerbar | Custom titlebar menu | N/A | N/A | Browser menu |
| **Shortcuts** | Cmd+N, Cmd+1-9 | Ctrl+N, Ctrl+1-9 | Ctrl+N, Ctrl+1-9 | N/A | Cmd+N (iPad) | Browser shortcuts |

---

## Visual Consistency Rules

### MUST Match Across Platforms
- Color palette (exact hex values)
- Typography scale and weights
- Spacing tokens (xs/sm/md/lg/xl/xxl)
- Border radius tokens
- Component API (TenaCard, TenaSidebar, etc.)
- Chart rendering (FinanceChart)
- Lock screen flow
- Onboarding flow
- Transaction entry flow

### MAY Differ By Platform
- Window chrome (titlebar, controls)
- System menu integration
- Shortcut modifier key (Cmd/Ctrl/Win)
- Native dialog styling (file pickers, color pickers)
- Scrollbar appearance
- Text selection handles
- Context menu positioning

### NEVER Differ
- Business logic
- Data models
- Encryption implementation
- Database schema
- Backup/restore format
- API contracts between Dart and platform channels

---

## Linux-Specific Implementation

### Window Management (`linux/runner/my_application.cc`)
```cpp
// macOS-equivalent setup
gtk_window_set_titlebar(window, nullptr);  // No titlebar
gtk_window_set_decorated(window, TRUE);    // Keep WM decorations
gtk_window_set_hide_titlebar_when_maximized(window, TRUE);
gtk_window_set_title(window, "");          // Empty title

// Sizes matching macOS
gtk_window_set_default_size(window, 1440, 900);
geometry.min_width = 1000;
geometry.min_height = 650;

// Persistence via GSettings (like UserDefaults)
g_settings_set(settings, "window-x", "i", x);
// ...
```

### Secure Storage (`lib/services/secure_key_store.dart`)
```dart
static const FlutterSecureStorage _storage = FlutterSecureStorage(
  linuxOptions: LinuxOptions(
    // Uses libsecret via Secret Service API
  ),
);
```

### Desktop Integration
- `.desktop` file: `Exec=kalix`, `Icon=fr.kalix.kalix`, `StartupWMClass=fr.kalix.kalix`
- Hicolor icons: 16→512px in `/usr/share/icons/hicolor/*/apps/fr.kalix.kalix.png`
- GSettings schema: `fr.kalix.kalix` for window geometry
- AppImage / DEB / RPM / Flatpak packaging

### Keyboard Shortcuts (`lib/main.dart`)
```dart
if (Platform.isLinux) {
  LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.keyN): _NewTransactionIntent(),
  LogicalKeySet(LogicalKeyboardKey.control, LogicalKeyboardKey.digit1): _NavigateIntent(0),
  // ...
}
```

---

## Development Workflow

### Adding a New Platform
1. `flutter create --platforms=<platform> .`
2. Implement platform shell (window, menus, shortcuts)
3. Add secure storage backend
4. Add desktop integration files (.desktop, Info.plist, etc.)
5. Configure CI for the platform
6. Document in this file

### Modifying Shared UI
1. Edit Dart code in `lib/`
2. Test on reference platform (macOS)
3. Verify on all target platforms
4. No platform-specific Dart code without abstraction

### Platform-Specific Fixes
- Use `Platform.isX` guards in Dart
- Use platform channels for native APIs
- Keep platform code in `macos/`, `linux/`, `windows/`, `android/`, `ios/`

---

## CI/CD Targets

| Platform | Build Command | Artifact |
|----------|---------------|----------|
| macOS | `flutter build macos --release` | `.app`, `.dmg`, `.pkg` |
| Linux | `flutter build linux --release` | AppImage, DEB, RPM, Flatpak |
| Windows | `flutter build windows --release` | MSIX, EXE installer |
| Android | `flutter build apk --release` | APK, AAB |
| iOS | `flutter build ipa --release` | IPA |
| Web | `flutter build web --release` | Static files |

---

## Testing Requirements

### Per-Platform Manual Testing
- [ ] Window open/close/restore
- [ ] Resize/minimize/maximize
- [ ] Keyboard shortcuts
- [ ] Secure storage read/write
- [ ] File import/export
- [ ] Notifications
- [ ] Theme switching
- [ ] Biometric/PIN unlock

### Automated (All Platforms)
- Unit tests (`flutter test`)
- Integration tests (`flutter drive`)
- Golden image tests (visual regression)

---

## Future Considerations

- **Wayland**: Ensure GTK4 migration path for better Wayland support
- **System Tray**: Add background sync/status indicator
- **Global Shortcuts**: Register system-wide shortcuts (Ctrl+Shift+K)
- **Portal APIs**: Use xdg-desktop-portal for file picking, screenshots
- **HDR**: Support HDR content on capable displays
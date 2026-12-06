# PLATFORM_STRATEGY.md

## Target platforms

| Platform | Status | Key considerations |
|----------|--------|--------------------|
| Android | ✅ Ready (branding updated) | Package id `fr.kalix.kalix`, Play Store assets, Google Play signing.
| iOS     | ✅ Ready (branding updated) | Bundle ID `fr.kalix.kalix`, App Store Connect assets.
| macOS   | ✅ Ready | Signed bundle, notarization.
| Windows | ✅ Ready (resource file updated) | Executable name `KALIX.exe`, installer (MSIX) to be prepared.
| Linux   | ⚠️ In progress | CMake binary name `kalix`, GTK application ID updated, `.desktop` fixed, need UI polish and packaging (AppImage, .deb).
| Web (presentation) | ✅ Ready | Separate static site under `site/` (to be modernised).

### Cross‑platform strategy
- **Single codebase** in Flutter – all UI and business logic live in `lib/`.
- Platform‑specific assets (icons, splash screens) are placed in each platform folder but share a common source (`assets/kalix_icon.png`).
- Use conditional imports only when a native API is required (e.g., local authentication, file system paths).
- CI pipeline (future) will build for all platforms on each merge.

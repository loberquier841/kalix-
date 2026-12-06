# KALIX visual identity

The KALIX mark is a geometric **K / lambda** built from four flat polygons: a
vertical spine, two angular arms and a small gold node at the join. It is
authored once as vector geometry and rendered to every raster size from the
same coordinates, so the SVG sources and the PNG outputs match.

Palette (read from `lib/theme/tena_theme.dart`, not modified):

| Role | Hex | Theme constant |
| --- | --- | --- |
| Deep background / primary on light | `#09090B` | `TenaColors.background` |
| Surface | `#141416` | `TenaColors.surface` |
| Border / muted gold | `#8A7434` | `TenaColors.goldMuted` |
| Gold accent | `#D4AF37` | `TenaColors.gold` |
| Light gold accent | `#E8CC6A` | `TenaColors.goldLight` |
| Primary on dark | `#F5F5F7` | `TenaColors.textPrimary` |

Naming: `*_light` means **for use on a light background** (dark ink), and
`*_dark` means **for use on a dark background** (light ink). No asset contains
text except the two logotypes.

## Source assets (exact paths)

| Path | Size / viewBox | Purpose |
| --- | --- | --- |
| `assets/branding/kalix_logo_light.svg` | `0 0 512 512` | Mark only, dark ink + gold, transparent, light backgrounds |
| `assets/branding/kalix_logo_dark.svg` | `0 0 512 512` | Mark only, light ink + light gold, transparent, dark backgrounds |
| `assets/branding/kalix_logo_monochrome.svg` | `0 0 512 512` | Mark only, single dark colour, transparent, one-colour printing |
| `assets/branding/kalix_logotype_light.svg` | `0 0 1200 300` | Mark + vector `KALIX` lettering, light backgrounds |
| `assets/branding/kalix_logotype_dark.svg` | `0 0 1200 300` | Mark + vector `KALIX` lettering, dark backgrounds |
| `assets/branding/kalix_app_icon.svg` | `0 0 1024 1024` | Square launcher icon, **no text**, matches `assets/kalix_icon.png` |
| `assets/branding/kalix_logo_light.png` | 512 × 512 | Raster mark, light backgrounds |
| `assets/branding/kalix_logo_dark.png` | 512 × 512 | Raster mark, dark backgrounds |
| `assets/branding/kalix_logo_monochrome.png` | 512 × 512 | Raster mark, monochrome |
| `assets/branding/kalix_logotype_light.png` | 1200 × 300 | Raster logotype, light backgrounds |
| `assets/branding/kalix_logotype_dark.png` | 1200 × 300 | Raster logotype, dark backgrounds |
| `assets/kalix_icon.png` | 1024 × 1024 | Canonical square launcher source, **no text** |

All SVGs are plain XML with an explicit `viewBox`, no external references,
no `xlink`, no embedded raster data, and no font dependency (letters are
polygons). All PNGs were verified with `file` and Pillow.

## Platform outputs (all generated and verified non-empty)

| Platform | Files |
| --- | --- |
| Android | `android/app/src/main/res/mipmap-{mdpi,hdpi,xhdpi,xxhdpi,xxxhdpi}/ic_launcher.png` and `ic_launcher_round.png` |
| iOS | `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-*.png` (all 25 entries in `Contents.json`) |
| macOS | `macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_{16,32,64,128,256,512,1024}.png` |
| Windows | `windows/runner/resources/app_icon.ico` (16, 24, 32, 48, 64, 128, 256 px) |
| Web | `web/icons/Icon-{192,512}.png`, `web/icons/Icon-maskable-{192,512}.png` |
| Linux | `linux/runner/icons/kalix_icon_{16,24,32,48,64,128,256,512}x{...}.png`, `linux/runner/icons/kalix_icon.png` (512) and `linux/runner/icons/hicolor/{size}x{size}/apps/fr.kalix.kalix.png` for the same sizes |

## Regeneration

From the repository root:

```bash
# Linux icons (read assets/kalix_icon.png, write linux/runner/icons/**)
dart run tool/generate_linux_icons.dart

# Android / iOS / macOS / web icons from the existing pubspec configuration
dart run flutter_launcher_icons
```

`flutter_launcher_icons` 0.14.4 has **no Linux generator**: Linux icons always
come from `tool/generate_linux_icons.dart`. The `pubspec.yaml` now declares a
`windows:` launcher-icon block and an `assets/branding/` asset directory; the
unsupported `linux: true` key was removed. Android round icons and the Windows
multi-size `.ico` were also produced with Pillow (circular alpha mask / ICO
container) because those outputs are not fully covered by the 0.14.4 config.

The assets are bundled by Flutter and referenced in the app UI:
`lib/main.dart` uses `assets/branding/kalix_logo_dark.png` in the startup
screen, and `lib/pages/settings_page.dart` uses the same file in the About card.

To avoid touching files outside the branding/icon scope, the
`flutter_launcher_icons` command was executed in a temporary workspace
containing copies of the existing `pubspec.yaml`, `.dart_tool`, `assets`,
`android`, `ios`, `macos` and `web` trees. This matters because the tool
rewrites `android/app/src/main/AndroidManifest.xml`, `web/manifest.json`,
`web/index.html`, `web/favicon.png` and `ios/Runner.xcodeproj/project.pbxproj`;
only the resulting icon files were copied back into the repository. Regenerate
the same way if those non-icon files must stay untouched.

## What was actually done

- Created all seven SVG sources and six branding PNGs listed above, plus the
  1024 × 1024 `assets/kalix_icon.png` replacement.
- Updated `tool/generate_linux_icons.dart` to use `assets/kalix_icon.png`,
  `kalix_icon_*` names, `fr.kalix.kalix.png`, and `stderr.writeln`; the old
  `tena_icon_*` / `fr.tena.tena_budget` files were removed. `dart analyze` on
  that tool reports no issues.
- Ran the Linux generator successfully (exit code 0, 17 files written).
- Ran `dart run flutter_launcher_icons` 0.14.4 successfully (exit code 0) in
  the temporary workspace and copied back only the allowed icon files.
- Generated Android round icons and the Windows ICO directly with Pillow.
- No Xcode licence/toolchain blocker was encountered. No adaptive Android
  foreground/background and no iOS dark/tinted icon variants were generated:
  neither is declared in the existing configuration (`Contents.json` contains
  no `appearances` entries).
- `web/favicon.png` was **not** regenerated (outside the permitted paths).
- The `pubspec.yaml` asset list and launcher-icon configuration were updated
  by the owning session after generation. `lib/main.dart` and
  `lib/pages/settings_page.dart` now reference the generated mark, so the
  branding is bundled and used at runtime.

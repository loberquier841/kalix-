# DESIGN_SYSTEM.md

## Colors

| Role | Light (hex) | Dark (hex) |
|------|-------------|------------|
| Primary (gold) | `#C5A059` | `#C5A059` |
| Background | `#FFFFFF` | `#0A0A0C` |
| Surface | `#F5F5F5` | `#1E1E1E` |
| Text Primary | `#212121` | `#E0E0E0` |
| Text Secondary | `#757575` | `#B0B0B0` |
| Divider | `#E0E0E0` | `#424242` |

## Typography

- **Font family**: *Inter* (Google Font) – fallback `Roboto`.
- **Headings**: `fontWeight: FontWeight.w600`, sizes 24‑32 sp.
- **Body**: `fontWeight: FontWeight.w400`, size 14‑16 sp.
- **Captions**: 12 sp, weight 400, opacity 0.6.

## Spacing / Layout

| Scale | dp |
|-------|----|
| xs | 4 |
| sm | 8 |
| md | 16 |
| lg | 24 |
| xl | 32 |

## Elevation & Shadows

- Light theme: elevation 2‑8 dp with subtle gray shadow.
- Dark theme: elevation 2‑8 dp with dark shadow (opacity 0.4).

## Components

All reusable UI components reside in `lib/widgets/`:
- **KCard** – surface with rounded corners, optional elevation, gold accent border.
- **KButton** – primary (gold background) and secondary (transparent) variants.
- **KIconButton** – icon‑only, circular hit‑area, hover effect.
- **KTextField** – styled `InputDecoration` with gold accent when focused.
- **KDialog** – modal dialogs with dark/light background.
- **KAppBar** – top app bar with optional back button and title.
- **KNavigationRail** – for desktop side navigation (Linux/macOS/Windows).

## Animations

- Page transitions: `FadeThrough` (Material 3) with 200 ms duration.
- Button press: `Scale` animation (0.95 ×) for 100 ms.
- List item insert/delete: `SlideTransition` from bottom/top.

## Accessibility

- Minimum contrast ratio 4.5:1 (WCAG AA).
- All icons have semantic labels.
- Font size respects system scaling.

The design system will be defined in `lib/theme/kalix_theme.dart` (to be implemented).

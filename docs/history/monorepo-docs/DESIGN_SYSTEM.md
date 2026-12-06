# KALIX Design System

## Visual Identity

### Color Palette

| Role | Dark Mode | Light Mode | Usage |
|------|-----------|------------|-------|
| Background | `#09090B` | `#F7F7F8` | Main app background |
| Surface | `#141416` | `#FFFFFF` | Card backgrounds |
| Surface Raised | `#1C1C20` | `#F0F0F2` | Elevated elements, inputs |
| Border | `#2A2A30` | `#E1E1E6` | Dividers, card borders |
| Text Primary | `#F5F5F7` | `#17171B` | Headlines, primary content |
| Text Secondary | `#A0A0AB` | `#5A5A66` | Supporting text |
| Text Tertiary | `#6E6E7A` | `#8A8A96` | Captions, placeholders |
| Gold (Accent) | `#D4AF37` | `#9A7B1F` | Primary actions, selection, positive balance |
| Gold Light | `#E8CC6A` | — | Gold on dark backgrounds |
| Gold Muted | `#8A7434` | `#8A6D12` | Subtle gold accents |
| Success | `#4ADE80` | `#1B7A45` | Income, positive states |
| Danger | `#F87171` | `#B3261E` | Expenses, errors, destructive actions |
| Warning | `#FBBF24` | — | Intermediate states |
| Info | `#60A5FA` | `#1B5FBF` | Neutral information |

### Gold Gradient
```dart
static const List<Color> goldGradient = [
  Color(0xFF3A2F12),
  Color(0xFF241C08)
];
```

### Typography

| Style | Size | Weight | Letter Spacing | Color |
|-------|------|--------|----------------|-------|
| Display | 22 | 900 | 4 | Gold Light |
| Title | 19 | 700 | -0.2 | Text Primary |
| Title Large | 17 | 700 | -0.2 | Text Primary |
| Body | 13 | 400 | 0 | Text Primary |
| Body Small | 13 | 400 | 0 | Text Secondary |
| Overline | 11 | 700 | 1.3 | Text Tertiary |
| Label | 13.5 | 500/700 | 0 | Text Secondary/Primary |
| Money Large | 40 | 800 | -1.5 | Gold Light / Danger |
| Money Compact | Dynamic | 600 | 0 | Contextual |

### Spacing Scale

| Token | Value | Usage |
|-------|-------|-------|
| xs | 4px | Tight spacing |
| sm | 8px | Default spacing |
| md | 12px | Medium spacing |
| lg | 16px | Standard spacing |
| xl | 20px | Section spacing |
| xxl | 28px | Large section spacing |
| gutter | 16/24/32px | Responsive horizontal margins |

### Border Radius

| Token | Value |
|-------|-------|
| sm | 10px |
| md | 14px |
| lg | 18px |
| xl | 24px |

### Shadows

| Token | Usage |
|-------|-------|
| card | Subtle elevation for cards |
| gold | Highlight for primary actions |

---

## Component Library

### TenaCard
Premium card container with subtle border, optional highlight state.

```dart
TenaCard({
  bool highlighted = false,
  EdgeInsets padding,
  VoidCallback onTap,
  Widget child,
})
```

### TenaSidebar
Navigation rail/drawer with:
- Collapsible (72px / 248px / 272px)
- Search integration
- Module status indicators (planned/available)
- Context menus (macOS/Linux: long-press)
- Footer with encryption status

### FinanceChart
Line/area charts with:
- Daily aggregation
- Income/expense series (transfers excluded)
- French number formatting
- Responsive layout

### TransactionQuickSheet
Bottom sheet for quick transaction entry:
- Type selector (income/expense/transfer)
- Amount with centimes precision
- Category picker
- Account selector
- Notes

### LockScreen
Premium unlock screen:
- PIN entry (4-8 digits)
- Biometric option (when configured)
- Backup code fallback
- Gold-accented lock icon

---

## Platform Adaptations

### macOS (Reference)
- Transparent titlebar, hidden title
- Full-size content view
- Native menu bar integration
- Cmd-based shortcuts
- Traffic light window controls
- Window state persistence (UserDefaults)

### Linux (Adapted from macOS)
- No titlebar (`gtk_window_set_titlebar(nullptr)`)
- Full-size content view
- GSettings for window state persistence
- Ctrl-based shortcuts
- Native window controls (WM-dependent)
- Hicolor icon theme integration
- `.desktop` file with StartupWMClass

### Windows
- Custom titlebar with Mica/acrylic
- WinUI 3 integration where available
- Win32 shortcuts

### Android / iOS
- Material 3 / Cupertino adaptations
- Bottom navigation bar (mobile)
- Platform-native gestures

---

## Motion & Animation

| Interaction | Duration | Easing |
|-------------|----------|--------|
| Sidebar collapse/expand | 180ms | easeOut |
| Page transitions | 200ms | easeOut |
| Hover states | 100ms | easeOut |
| Focus rings | 150ms | easeOut |
| Snackbar | 250ms | easeOut |
| Dialogs | 200ms | easeOut |

---

## Accessibility

- Semantic colors via `TenaSemanticColors` ThemeExtension
- Minimum 4.5:1 contrast ratio (WCAG AA)
- Reduced motion support via `AppearanceService.reduceMotion`
- Text scaling via `AppearanceService.textScale`
- Focus indicators on all interactive elements
- Screen reader labels on icon-only buttons

---

## Iconography

- Material Icons (outlined/rounded)
- Custom KALIX logo (`assets/kalix_icon.png`)
- 16/24/32/48/64/128/256/512px PNG for Linux
- AppIcon.appiconset for macOS
- Adaptive icons for Android
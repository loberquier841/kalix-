# DESIGN_SYSTEM.md — Design System KALIX

## Philosophie

> **Une expérience premium, cohérente et adaptée à chaque appareil — pas un étirement mobile sur desktop.**

- **Source unique** : Tokens design (JSON) → Génération Flutter (ThemeData) + Web (Tailwind config + CSS vars)
- **Plateformes natives** : Respect des conventions Material 3 (Android), Human Interface Guidelines (iOS/macOS), Fluent (Windows), GNOME/KDE (Linux)
- **Responsive réel** : Breakpoints unifiés, grilles fluides, navigation adaptée
- **Accessibilité** : WCAG 2.1 AA par défaut, pas en option

---

## Tokens Design (Source de vérité)

```json
// packages/design-tokens/tokens.json
{
  "color": {
    "primary": {
      "50": "#FDF8F0",
      "100": "#FAEED9",
      "200": "#F5DDB3",
      "300": "#EFC98C",
      "400": "#E9B365",
      "500": "#E39D3E",     // Or principal
      "600": "#C9A84C",     // Or subtil (brand)
      "700": "#A6873E",
      "800": "#836630",
      "900": "#604522",
      "950": "#302211"
    },
    "neutral": {
      "0": "#FFFFFF",
      "50": "#FAFAFA",
      "100": "#F5F5F5",
      "200": "#E5E5E5",
      "300": "#D4D4D4",
      "400": "#A3A3A3",
      "500": "#737373",
      "600": "#525252",
      "700": "#404040",
      "800": "#262626",
      "900": "#171717",
      "950": "#0A0A0A"      // Noir profond (brand)
    },
    "semantic": {
      "success": { "light": "#16A34A", "dark": "#22C55E" },
      "warning": { "light": "#CA8A04", "dark": "#EAB308" },
      "error": { "light": "#DC2626", "dark": "#EF4444" },
      "info": { "light": "#2563EB", "dark": "#3B82F6" },
      "background": { "light": "#FAFAFA", "dark": "#0A0A0A" },
      "surface": { "light": "#FFFFFF", "dark": "#171717" },
      "surfaceVariant": { "light": "#F5F5F5", "dark": "#262626" },
      "outline": { "light": "#E5E5E5", "dark": "#404040" },
      "onPrimary": { "light": "#0A0A0A", "dark": "#FAFAFA" },
      "onSurface": { "light": "#171717", "dark": "#FAFAFA" },
      "onSurfaceVariant": { "light": "#525252", "dark": "#A3A3A3" }
    }
  },
  "spacing": {
    "0": "0",
    "1": "4px",
    "2": "8px",
    "3": "12px",
    "4": "16px",
    "5": "20px",
    "6": "24px",
    "8": "32px",
    "10": "40px",
    "12": "48px",
    "16": "64px",
    "20": "80px",
    "24": "96px"
  },
  "borderRadius": {
    "none": "0",
    "xs": "4px",
    "sm": "8px",
    "md": "12px",
    "lg": "16px",
    "xl": "24px",
    "full": "9999px"
  },
  "elevation": {
    "0": "none",
    "1": "0 1px 2px rgba(0,0,0,0.05)",
    "2": "0 4px 6px -1px rgba(0,0,0,0.1), 0 2px 4px -2px rgba(0,0,0,0.1)",
    "3": "0 10px 15px -3px rgba(0,0,0,0.1), 0 4px 6px -4px rgba(0,0,0,0.1)",
    "4": "0 20px 25px -5px rgba(0,0,0,0.1), 0 8px 10px -6px rgba(0,0,0,0.1)"
  },
  "typography": {
    "fontFamilies": {
      "sans": "Inter, system-ui, -apple-system, BlinkMacSystemFont, 'Segoe UI', Roboto, sans-serif",
      "mono": "JetBrains Mono, 'Fira Code', Consolas, monospace",
      "display": "Inter Display, Inter, system-ui, sans-serif"
    },
    "fontSizes": {
      "xs": "12px",
      "sm": "14px",
      "base": "16px",
      "lg": "18px",
      "xl": "20px",
      "2xl": "24px",
      "3xl": "30px",
      "4xl": "36px",
      "5xl": "48px"
    },
    "fontWeights": {
      "normal": 400,
      "medium": 500,
      "semibold": 600,
      "bold": 700
    },
    "lineHeights": {
      "tight": 1.25,
      "normal": 1.5,
      "relaxed": 1.75
    },
    "letterSpacings": {
      "tight": "-0.02em",
      "normal": "0",
      "wide": "0.02em"
    }
  },
  "breakpoints": {
    "mobile": "375px",
    "tablet": "768px",
    "desktop": "1024px",
    "wide": "1440px"
  },
  "transitions": {
    "fast": "150ms ease-out",
    "normal": "250ms ease-out",
    "slow": "350ms ease-out"
  },
  "zIndex": {
    "dropdown": 100,
    "sticky": 200,
    "modal": 300,
    "popover": 400,
    "tooltip": 500,
    "toast": 600
  }
}
```

---

## Composants — Spécifications

### Boutons

| Variante | Usage | États |
|----------|-------|-------|
| **Primary** | Action principale (Valider, Créer, Sauvegarder) | Default, Hover, Focus, Active, Disabled, Loading |
| **Secondary** | Action alternative (Annuler, Deuxième choix) | Same |
| **Tertiary** | Action peu visible (Lien, "Plus tard") | Same |
| **Destructive** | Suppression, action irréversible | Same + couleur error |
| **Icon** | Barre d'outils, actions compactes | Same |
| **FAB** | Action flottante principale (Ajouter transaction) | Default, Extended, Mini |

**Spécs** :
- Hauteur : 44px (mobile), 40px (desktop) — Min 44×44pt tactile
- Padding horizontal : 24px (mobile), 20px (desktop)
- Border radius : 12px (md)
- Font : Inter Medium 16px / 14px
- Transition : 150ms ease-out

### Cartes

| Type | Usage | Spécs |
|------|-------|-------|
| **Elevated** | Contenu principal (compte, budget, objectif) | Elevation 1, radius 16px, padding 20px |
| **Outlined** | Sélectionnable, liste | Border 1px outline, radius 12px, padding 16px |
| **Filled** | Fond surfaceVariant, pas d'ombre | Radius 12px, padding 16px |
| **Interactive** | Elevation 1→2 au hover/focus | Cursor pointer, transition 150ms |

### Formulaires

| Champ | Spécs |
|-------|-------|
| **Input texte** | Hauteur 48px, padding 12px 16px, radius 10px, border 1px outline, focus: border primary 2px |
| **Select** | Même que input + icône chevron, menu dropdown (z-index 100) |
| **Date picker** | Input + calendrier popover (mobile: native, desktop: popover) |
| **Montant** | Input monospace, align right, séparateur milliers auto, validation centimes |
| **Checkbox** | 24×24px, radius 4px, checked: primary bg + check blanc |
| **Radio** | 24×24px, radius 50%, dot 12px primary |
| **Switch** | 44×24px, thumb 20px, animation 150ms |
| **Slider** | Hauteur track 4px, thumb 20px, valeur tooltip |
| **Textarea** | Min-height 100px, resize vertical, même style input |

**Labels** : Au-dessus du champ, Inter Medium 14px, couleur onSurfaceVariant
**Aide/Erreur** : Sous le champ, Inter Regular 12px, couleur info/error
**Groupe** : Espacement 20px entre champs

### Tableaux (Desktop/Tablette)

| Élément | Spécs |
|---------|-------|
| **En-tête** | Hauteur 48px, Inter Medium 13px uppercase tracking-wide, sticky top, bg surfaceVariant |
| **Ligne** | Hauteur 52px, hover: bg surfaceVariant/50, sélection: bg primary/10 |
| **Cellule** | Padding 16px, align left (texte), right (montants), center (actions) |
| **Montants** | Monospace, vert (revenu), rouge (dépense), gras |
| **Tri** | Icône chevron up/down dans header, click pour trier |
| **Pagination** | Bas de tableau, 10/25/50/100 par page, infos "X à Y sur Z" |
| **Vide** | Illustration + message + action primaire (ex: "Ajouter première transaction") |

**Mobile** : Cards empilées (pas de tableau), même données, layout vertical

### Modales / Dialogs

| Type | Usage | Spécs |
|------|-------|-------|
| **Dialog** | Confirmation, formulaire simple | Max-width 480px, radius 16px, padding 24px, overlay bg 0.5, focus trap |
| **Bottom Sheet** | Mobile: actions contextuelles, filtres | Height auto (max 80vh), drag handle, radius 16px top only |
| **Full Screen** | Formulaires complexes, import | Mobile/Tablette: plein écran, Desktop: 600px centered |
| **Popover** | Dropdowns, menus, tooltips riches | Anchor-aware, flip/auto-placement, z-index 400 |
| **Toast** | Notifications non-bloquantes | Bottom-right (desktop), bottom-center (mobile), auto-dismiss 4s, action possible |

### Navigation

| Plateforme | Pattern | Spécs |
|------------|---------|-------|
| **Mobile** | Bottom Navigation Bar (3-5 items) | Hauteur 72px (safe area), icons 24px, labels 12px, active: primary, inactive: onSurfaceVariant |
| **Tablette** | Rail gauche (collapsible) + Bottom Bar | Rail: 80px ouvert, 56px fermé, animations 250ms |
| **Desktop** | Sidebar gauche fixe (260px) + Top Bar | Sidebar: items 48px, icônes 20px, labels 14px, nested menus |
| **Web App** | Responsive: Mobile→Bottom, Tablet→Rail, Desktop→Sidebar | Breakpoints tokens, transition fluide |

### Graphiques (fl_chart / Recharts)

| Type | Usage | Spécs |
|------|-------|-------|
| **Ligne** | Évolution solde, trésorerie | Courbe lisse (cubic), points au hover, zone remplie 10% opacity |
| **Aires empilées** | Répartition revenus/dépenses | Couleurs sémantiques, légende interactive |
| **Barres** | Budgets vs Dépenses, Par catégorie | Barres arrondies radius 4px top, espace 8px |
| **Anneaux** | Objectifs, répartition | Épaisseur 8px, gap 4px, label central (progression %) |
| **Courbes prévision** | 3 scénarios (optimiste/réaliste/pessimiste) | Pointillés pour scénarios, pleine pour réel |

**Couleurs séries** (catégoriel) : `--chart-1` à `--chart-6` (tokens CSS)
**Responsive** : Container query, redessine au resize, legend adaptative

---

## Icônes

- **Famille** : Lucide (Web) / Material Symbols (Flutter) — Mêmes noms, mêmes métaphores
- **Tailles** : 16px (inline), 20px (UI), 24px (navigation), 32px (illustrations)
- **Poids** : Regular (défaut), Filled (état actif/sélectionné)
- **Personnalisées** : SVG dans `assets/icons/` (logos, illustrations vides)

---

## Illustrations / États vides

| État | Illustration | Message | Action |
|------|--------------|---------|--------|
| **Aucune transaction** | `empty-transactions.svg` | "Aucune transaction pour l'instant" | Bouton "Ajouter une transaction" |
| **Aucun compte** | `empty-accounts.svg` | "Commencez par créer un compte" | Bouton "Créer un compte" |
| **Aucun budget** | `empty-budgets.svg` | "Les budgets vous aident à maîtriser vos dépenses" | Bouton "Créer un budget" |
| **Aucun objectif** | `empty-goals.svg` | "Fixez-vous un objectif d'épargne" | Bouton "Créer un objectif" |
| **Erreur chargement** | `error-generic.svg` | "Impossible de charger les données" | Bouton "Réessayer" |
| **Hors ligne** | `offline.svg` | "Vous êtes hors ligne" | Message "Les changements se synchroniseront à la reconnexion" |

Style : Ligne fine (2px), couleur primary/60, fond transparent, taille 120-160px

---

## Animations & Micro-interactions

| Interaction | Animation | Durée | Easing |
|-------------|-----------|-------|--------|
| **Navigation** | Slide horizontal (mobile), fade + scale (desktop) | 250ms | ease-out |
| **Modal/Bottom Sheet** | Slide up + fade overlay | 250ms | ease-out |
| **Bouton press** | Scale 0.98 + ripple (Material) | 100ms | ease-out |
| **Switch toggle** | Slide thumb + bg color | 150ms | ease-out |
| **Checkbox** | Scale 0→1 + check draw | 200ms | spring |
| **Toast** | Slide up + fade | 200ms | ease-out |
| **List reorder** | Drag ghost + drop animate | 300ms | ease-out |
| **Chart mount** | Line draw (stroke-dashoffset) | 800ms | ease-out |
| **Number count** | Count up (montants) | 600ms | ease-out |
| **Pull to refresh** | Spinner + elastic pull | Continue | - |

**Respect `prefers-reduced-motion`** : Toutes animations désactivées (0ms) si activé.

---

## Responsive — Grilles & Breakpoints

```css
/* Grille dashboard - CSS Grid auto-fit */
.dashboard-grid {
  display: grid;
  gap: 20px;
  grid-template-columns: repeat(auto-fit, minmax(280px, 1fr));
  /* Mobile: 1 col (>375px), Tablette: 2 cols (>768px), Desktop: 3-4 cols */
}

/* Conteneurs fluides */
.container {
  width: 100%;
  max-width: 1440px;
  margin: 0 auto;
  padding: 0 20px; /* mobile */
  padding: 0 32px; /* tablet+ */
}

/* Sidebar responsive */
@media (max-width: 767px) {
  .sidebar { display: none; } /* Bottom nav à la place */
}
@media (min-width: 768px) and (max-width: 1023px) {
  .sidebar { width: 80px; } /* Rail collapse */
}
@media (min-width: 1024px) {
  .sidebar { width: 260px; }
}
```

**Règle** : Pas de media queries dans les composants — Utiliser tokens + container queries + composants adaptatifs.

---

## Thème Sombre / Clair

- **Détection** : `prefers-color-scheme` (OS) + Toggle manuel (persisté localStorage/SharedPreferences)
- **Tokens** : `color.semantic.background`, `surface`, `onSurface` inversés automatiquement
- **Images** : Icônes `currentColor`, illustrations SVG `fill: currentColor` ou versions light/dark
- **Graphiques** : Couleurs séries ajustées (luminosité +20% dark mode)
- **Transition** : Cross-fade 250ms au changement

---

## Accessibilité — Checklist composant

| Composant | ARIA | Clavier | Contraste | Focus visible |
|-----------|------|---------|-----------|---------------|
| Button | `role="button"` | Enter/Space | 4.5:1 | Outline 2px primary |
| Input | `label` + `aria-describedby` | Tab | 4.5:1 | Border 2px primary |
| Select | `role="combobox"` + `aria-expanded` | Tab, Flèches, Enter | 4.5:1 | Outline |
| Checkbox | `role="checkbox"` + `aria-checked` | Space | 3:1 (focus) | Outline |
| Radio | `role="radio"` + `aria-checked` | Flèches | 3:1 | Outline |
| Switch | `role="switch"` + `aria-checked` | Space/Enter | 3:1 | Outline |
| Modal | `role="dialog"` + `aria-modal="true"` | Trap focus, Esc ferme | - | Premier élément |
| Table | `role="table"` + headers `scope="col"` | Navigation cellules | 4.5:1 | Row highlight |
| Toast | `role="status"` + `aria-live="polite"` | - | 4.5:1 | - |
| Navigation | `role="navigation"` + `aria-label` | Tab, Flèches | 4.5:1 | Outline |
| Icon Button | `aria-label` action | Enter/Space | 3:1 | Outline |

**Tests** : axe-core (CI), VoiceOver (iOS/macOS), TalkBack (Android), NVDA (Windows)

---

## Implémentation par plateforme

### Flutter (kalix/lib/theme/)
```
lib/theme/
├── tokens.dart           // Tokens parsés depuis JSON (build_runner)
├── light_theme.dart      // ThemeData clair
├── dark_theme.dart       // ThemeData sombre
├── theme_provider.dart   // ChangeNotifier + persistence
├── components/           // Thèmes par composant (ButtonTheme, CardTheme, etc.)
└── text_styles.dart      // TextStyles centralisés
```

### Web (packages/ui + apps/web/)
```
packages/ui/
├── tailwind.config.ts    // Étend tokens (colors, spacing, radius, etc.)
├── globals.css           // @tailwind base; CSS vars depuis tokens
├── components/           // Composants React (Button, Card, Input, Modal, etc.)
│   ├── Button.tsx
│   ├── Card.tsx
│   ├── Input.tsx
│   ├── Modal.tsx
│   ├── Table.tsx
│   ├── Chart.tsx
│   └── index.ts
├── hooks/
│   ├── useTheme.ts
│   ├── useMediaQuery.ts
│   └── useBreakpoint.ts
└── utils/
    ├── cn.ts             // classNames merge
    └── format.ts         // Montants, dates
```

**Build step** : Script `tokens:build` → Génère `tokens.dart` + `tailwind.config.ts` + `globals.css` depuis `tokens.json` unique.

---

## Versionning Design System

| Version | Changements | Migration |
|---------|-------------|-----------|
| 1.0 | Tokens de base, composants core | - |
| 1.1 | Graphiques, tableaux avancés | Compatible |
| 2.0 | Refonte tokens (breaking) | Guide migration |

**Règle** : Pas de breaking change sans version majeure + guide + période dépréciation 2 versions.
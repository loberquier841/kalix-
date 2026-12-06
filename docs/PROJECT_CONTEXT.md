# Contexte du projet KALIX

## Résumé
KALIX est un environnement personnel local-first, modulaire et privé. La finance personnelle est le premier domaine ; organisation, documents, IA locale, synchronisation et modules suivront progressivement.

## Historique
| Période | Nom | Pile |
|---|---|---|
| ≤ oct. 2026 | TENΛ Budget | Monorepo TypeScript (Next.js, Electron, Capacitor, Dexie) + client Flutter `tena_app` |
| — | NOVA Finance | (nom intermédiaire, aucune trace de code spécifique trouvée) |
| nov. 2026 → | KALIX | Copie Flutter `kalix/` (package `kalix`) devenue la référence |

Missions historiques documentées dans `/Users/loisberquier/KALIX/docs/` (C01–C27, étapes 1–23, « Mission 6 », LOT 1–8). Ces rapports décrivent des états passés et ne prouvent pas l'état actuel.

## Inventaire des emplacements (vérifié le 2026-12-06)
| Emplacement | Contenu | Statut |
|---|---|---|
| `/Users/loisberquier/KALIX/kalix` | App Flutter KALIX : 128 fichiers Dart (~41 800 lignes dans `lib/`), 57 fichiers de test | **Référence** — ne compile pas au commit `8b39e8d` (voir KNOWN_ISSUES) |
| `/Users/loisberquier/KALIX/kalix/connector` | Petit serveur Dart (GoCardless) séparé | Expérimental |
| `/Users/loisberquier/KALIX/tena_app` | Ancienne copie Flutter (55 fichiers `lib/`) | Historique ; a produit `release/` |
| `/Users/loisberquier/KALIX/apps/web` | Next.js 14, 28 routes, next-auth, Dexie, PWA | Ancienne app Web + site ; `ignoreBuildErrors: true` |
| `/Users/loisberquier/KALIX/apps/desktop`, `apps/mobile` | Electron, Capacitor (enveloppes du Web) | Abandonnés de fait |
| `/Users/loisberquier/KALIX/packages/*` | Core TS (règles financières, fixtures de parité), banking mock, db Prisma/Dexie, import-engine | Historique ; `packages/core` fournit des fixtures utilisées par un test Flutter |
| `/Users/loisberquier/KALIX/apps/web/site web.zip` | Site statique 16 fichiers avec `_headers`, `_redirects`, sitemap (8 nov.) | Base candidate du futur site Cloudflare Pages |
| `/Users/loisberquier/KALIX/standalone/` | `index.html`, `app.html` autonomes | Prototype historique |
| `/Users/loisberquier/KALIX/release/` | Builds du 22 nov. **nommés TENA Budget** (APK/AAB, DMG/ZIP/PKG, .deb, iOS Runner.app, web) | Artefacts à conserver, hors Git |
| `/Users/loisberquier/KALIX/.recovery_20261107/`, `recovery_tena_premium_20261128/` | Copies de récupération de fichiers Dart | Sauvegardes, hors Git |
| `*.backup*`, `*.before_*` dans `kalix/lib` | 14 variantes de fichiers | Sauvegardes, à sortir de `lib/` (jamais supprimer) |
| `/Users/loisberquier/tena-budget/` | `EXPLORATION_RESULT.md` + `tena_app/build/` | Pas de source |
| `*.odt` à la racine KALIX | Documents personnels | Hors Git, ne pas toucher |

## Environnement
MacBook Pro M2, 16 Go, macOS 27.2. Flutter 3.47.7 stable, Dart 3.13.5 (`/Users/loisberquier/flutter`). Appareil Android de référence : Redmi Note 14 5G (HyperOS).

## Dépôt officiel
`github.com/loberquier841/kalix-` (voir [DECISIONS.md](DECISIONS.md), DEC-023). Correspondance avec l'ancien emplacement local :
| Dépôt | Origine locale |
|---|---|
| `app/` | `/Users/loisberquier/KALIX/kalix` (sans builds, sauvegardes `.backup*`, modèle IA, `connector/`) |
| `connector/` | `/Users/loisberquier/KALIX/kalix/connector` |
| `installer/` | `/Users/loisberquier/KALIX/installer` |
| `docs/history/` | `/Users/loisberquier/KALIX/docs`, `kalix/docs`, rapports et AGENTS.md (archives non normatives) |

Restent **uniquement en local** (jamais dans Git) : `/Users/loisberquier/KALIX/release/`, `_archives/`, `.recovery_*`, `recovery_*`, fichiers `.backup*`, documents `.odt`, modèle `qwen2.5-0.5b-instruct-q4_k_m.gguf`, `tena_app/`, monorepo TypeScript.

## Décisions
Toutes les décisions sont dans [DECISIONS.md](DECISIONS.md).

# PROJECT_CONTEXT.md — Contexte général du projet KALIX

## Identité du projet

- **Nom public** : KALIX
- **Nom de code interne** : KALIX (remplace TENΛ Budget)
- **Type** : Application de gestion financière personnelle multiplateforme
- **Positionnement** : Premium, élégant, local-first, confidentialité maximale
- **Langue principale** : Français
- **Cible** : Particuliers (version personnelle prioritaire), puis Famille, puis Entreprise

## État actuel du dépôt (2026-11-21)

### Source de vérité
**`/Users/loisberquier/KALIX/`** — Monorepo Git principal (branch `main`, à jour avec `origin/main`)

### Structure réelle
```
/Users/loisberquier/KALIX/
├── kalix/                    ← Application Flutter PRINCIPALE (name: kalix)
├── tena_app/                 ← Ancienne copie Flutter (name: tena_budget) — À DÉPRÉCIER
├── apps/
│   ├── web/                  ← Next.js 14 (site vitrine + app web personnelle)
│   ├── desktop/              ← Electron (réutilise apps/web)
│   └── mobile/               ← Capacitor (réutilise apps/web)
├── packages/
│   ├── core/                 ← Logique métier TypeScript partagée
│   ├── banking/              ← Connecteurs bancaires (mock uniquement actuellement)
│   ├── db/                   ← Schéma Prisma/Dexie
│   ├── import-engine/        ← Import CSV/Excel/OFX
│   ├── shared/               ← Utilitaires partagés
│   └── ui/                   ← Composants UI React partagés
├── docs/
│   ├── intelligence/         ← CE SYSTÈME (documentation agents)
│   ├── coordination/         ← Docs coordination historique
│   └── quality/              ← Rapports d'audit, tests, validation
└── android/                  ← Config Android (partagée ?)
```

### Applications Flutter : kalix vs tena_app

| Caractéristique | `kalix/` | `tena_app/` |
|----------------|----------|-------------|
| **Nom pubspec** | `kalix` | `tena_budget` |
| **Icône** | `assets/kalix_icon.png` | `assets/tena_icon.png` |
| **Dernière modif** | 2026-11-21 22:35 | 2026-11-21 22:24 |
| **Statut** | **PRINCIPALE** | Copie divergente, à fusionner/déprécier |
| **Platformes** | Android, iOS, Linux, macOS, Windows, Web | Identique |

**Décision** : `kalix/` est l'application Flutter de référence. `tena_app/` doit être déprécié après récupération de tout code unique.

### Applications Web/React : apps/web

- **Framework** : Next.js 14 App Router + React 18 + Tailwind
- **Fonction** : Double usage — Site vitrine public + Application web personnelle
- **État** : Nombreuses pages avec données codées en dur, pas encore connectées au Core réel
- **PWA** : next-pwa configuré, service worker, manifest
- **Auth** : Auth.js v5 (Credentials + bcrypt + JWT httpOnly)

### Packages Core TypeScript (packages/core)

- **Rôle** : Source de vérité pour schéma, règles métier, permissions, montants en centimes
- **Utilisé par** : apps/web, apps/desktop, apps/mobile
- **Non utilisé par** : kalix/ (Flutter a sa propre logique — divergence à réduire)
- **Tests** : Vitest (170+ tests définis, non exécutés en CI conteneur sans internet)

### Base de données

| Plateforme | Technologie | Chiffrement |
|------------|-------------|-------------|
| Web (React) | Dexie/IndexedDB | Chiffrement au repos (clé dérivée phrase secrète) |
| Flutter | SQLite (sqflite) + sqflite_common_ffi | Objectif SQLCipher — pas encore implémenté |
| Serveur (optionnel) | Prisma + Neon PostgreSQL | Pas encore déployé |

### Historique récent

- **2026-11-15** : Mission XXL — Audit complet, 27 étapes documentées
- **2026-11-07** : Tests C04 — 170+ tests Vitest définis
- **2026-11-01** : Rapports C01-C27 — Architecture, sécurité, web, mobile, deployment
- **Avant 2026-11** : Développement initial TENΛ Budget (ancien nom)

### Problèmes identifiés majeurs

1. **Duplication Flutter/TypeScript** — Deux implémentations métier distinctes
2. **Données de démo dans l'app web** — Dashboard, transactions, budgets non connectés au Core
3. **Banque = Mock only** — Aucun connecteur réel configuré
4. **Déploiement Vercel/Neon** — Non effectué, non vérifié
5. **Tests non exécutés** — Environnement conteneur sans internet
6. **tena_app/ divergente** — Copie non synchronisée de kalix/
7. **Chiffrement Flutter** — SQLCipher non implémenté
8. **Site vitrine** — apps/web n'est pas encore le site commercial .com

### Prochaine priorité absolue (selon BRIEF_PRODUIT_REFERENCE.md)

1. Terminer persistance, sauvegarde/restauration, protection données locales sur clients réels
2. Stabiliser tranche personnelle complète (onboarding, compte local, transactions, budgets, objectifs, exports)
3. Choisir partenaire bancaire autorisé (vérification juridique/commerciale)
4. Rendre app web personnelle utilisable, puis construire site officiel .com
5. Vérifier flux paiement Iyzico côté serveur
6. Réduire divergence Flutter/Core TypeScript
7. Développer Famille/Entreprise après validation version personnelle
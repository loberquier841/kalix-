# KALIX — Cartographie du monorepo

Date : 22 novembre 2026

## Applications

- `kalix/` : Flutter principal (name: kalix, v1.0.0+1) — 6 plateformes.
- `tena_app/` : ancienne copie Flutter (name: tena_budget, v1.0.0+1) — dépréciée, utilisée pour les artefacts actuels.
- `apps/web` : Next.js 14 (site vitrine + app web), package @tena/web.
- `apps/desktop` : Electron, productName KALIX, réutilise apps/web.
- `apps/mobile` : Capacitor, réutilise apps/web.

## Packages partagés

- `packages/core` : logique métier TypeScript (tests Vitest).
- `packages/banking` : connecteurs bancaires (mock).
- `packages/db` : Prisma/Dexie.
- `packages/import-engine` : import CSV/Excel/OFX.
- `packages/shared`, `packages/ui`.

## Identité

- Produit public cible : KALIX.
- Flutter `kalix/` : name kalix (OK).
- Flutter `tena_app/` : name tena_budget (à harmoniser avec migration).
- Desktop : productName KALIX (OK).
- Packages npm : préfixe @tena (legacy, à harmoniser progressivement).

## Référence fonctionnelle

- `tena_app/` est la référence des artefacts compilés actuels (rapport compilation).
- `kalix/` est la cible stratégique selon AGENTS.md.
- Aucune suppression effectuée.
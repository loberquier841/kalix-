# KALIX — QA Web

Date : 22 novembre 2026  
Environnement : macOS 27.2.1, Flutter 3.47.7, Node 20.x, pnpm 8.x

## 1. Cibles Web

- Application Flutter Web (`kalix`) : `flutter build web --release`.
- Application Next.js (`apps/web`) : `pnpm --filter @tena/web build`.

## 2. Compilation

### Flutter Web
- Commande : `flutter build web --release`
- Résultat : **SUCCÈS** (`Built build/web`).

### Next.js Web
- Commande : `pnpm --filter @tena/web build`
- Résultat : **SUCCÈS**.

## 3. Tests / Analyse

- `flutter analyze` : 0 erreur.
- `flutter test --no-pub` : **311 tests réussis**.
- Core TS typecheck : OK.
- Core TS tests : **284 réussis**.
- Import-engine : **20 réussis**.
- Web typecheck : OK.

## 4. Statut

- Compilation Flutter Web : **TESTED (succès)**.
- Compilation Next.js : **TESTED (succès)**.
# KALIX — QA Global

Date : 22 novembre 2026

## 1. Périmètre testé

- Core TypeScript (`packages/core`) : typecheck OK, **284 tests réussis**.
- Import-engine : **20 tests réussis**.
- Banking package : typecheck OK.
- Shared/DB/UI : typecheck OK.
- Next.js (`apps/web`) : build **OK**.
- Flutter (`kalix`) :
  - `flutter analyze` : 0 erreur.
  - `flutter test --no-pub` : **311 tests réussis**, 0 échec.
  - `flutter build web` : **OK**.
  - `flutter build apk --release` : **OK**.
  - `flutter build macos --release` : **OK**.
  - `flutter build ios --simulator` : **OK**.

## 2. Plateformes

- macOS : **TESTED (build OK)**.
- iOS (simulateur) : **TESTED (build OK)**.
- Android : **TESTED (build OK)**.
- Web (Flutter + Next.js) : **TESTED (build OK)**.
- Linux : **BLOCKED (environnement)**.
- Windows : **BLOCKED (environnement)**.
- iOS appareil réel (signé) : **BLOCKED (signature non configurée)**.

## 3. Problèmes connus

- Aucun test échoué dans la suite Flutter actuelle.
- Linux et Windows non compilables sur cet hôte.
- Aucun test E2E Playwright exécuté.
- Pas de tests de performance mesurés.
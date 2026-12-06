# KALIX — QA iOS

Date : 22 novembre 2026  
Environnement : macOS 27.2.1, Xcode 27.2, Flutter 3.47.7

## 1. Compilation iOS

- Commande : `DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer flutter build ios --simulator`
- Résultat : **SUCCÈS** — `Built build/ios/iphonesimulator/Runner.app`.
- `flutter build ios --release` (appareil réel) : non exécuté (signature non configurée dans cette session).

## 2. Tests

- Suite Flutter partagée : 311 tests réussis.
- Core TS : 284 tests réussis.

## 3. Statut

- Compilation iOS simulateur : **TESTED (succès)**.
- Build signé appareil réel : **BLOCKED** (signature non configurée).
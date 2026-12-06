# KALIX — application Flutter

Package Dart : `kalix`. Plateformes : Android (prioritaire), macOS, iOS, Windows, Linux.

```bash
flutter pub get
flutter analyze
flutter test
flutter run -d macos
```

Les tests doivent être lancés depuis ce dossier (certains lisent `../installer/` et `../docs/`).
Documentation : [../CLAUDE.md](../CLAUDE.md), [../docs/ARCHITECTURE.md](../docs/ARCHITECTURE.md), [../docs/KNOWN_ISSUES.md](../docs/KNOWN_ISSUES.md).

Le modèle d'IA local (`assets/ai_models/*.gguf`, 491 Mo) n'est pas versionné ; il n'est pas déclaré dans les assets du pubspec.

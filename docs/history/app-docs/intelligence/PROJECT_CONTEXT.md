# PROJECT_CONTEXT.md

## Repository structure

```
/KALIX               # root folder (owner's workspace)
└── kalix           # Flutter application (source of truth)
    ├── lib/        # Dart source code
    ├── test/       # Unit & widget tests
    ├── linux/      # Linux platform configuration
    ├── android/    # Android configuration
    ├── ios/        # iOS configuration
    ├── macos/      # macOS configuration
    ├── windows/    # Windows configuration
    └── pubspec.yaml
```

The **kalix** directory is the single source of truth for the KALIX application. No other copies (e.g., `tena_app`, `tena_budget`) should be used for development.

## Key identifiers

- **Application name**: KALIX
- **Android package**: `fr.kalix.kalix`
- **iOS bundle ID**: `fr.kalix.kalix`
- **Linux GTK Application ID**: `fr.kalix.kalix`
- **Windows internal name**: `KALIX`
- **Executable name**: `kalix`

All code, assets, and configuration must reference these identifiers.

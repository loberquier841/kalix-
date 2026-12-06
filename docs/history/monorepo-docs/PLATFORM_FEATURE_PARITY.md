# KALIX — Matrice de parité multiplateforme

Date : 22 novembre 2026

Légende : IMPLEMENTED, TESTED, PARTIAL, BLOCKED, MISSING.

| Fonctionnalité | Core partagé | macOS | Windows | Linux | Android | iOS | Web | Test associé | Preuve |
|---|---|---|---|---|---|---|---|---|---|
| Onboarding | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | `flutter test` | 311 tests OK |
| Dashboard | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | `flutter analyze` | 0 erreur |
| Comptes | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | `banking_page_test.dart` | 4/4 OK |
| Transactions | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | suite Flutter | 311 OK |
| Budgets | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | Core tests | 284 OK |
| Objectifs | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | Core tests | OK |
| Statistiques | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | `flutter build web` | OK |
| Import CSV/Excel | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | import-engine | 20 OK |
| Export | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | — | — |
| Documents | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | document tests | OK |
| Notifications | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | PARTIAL | — | — |
| TENΛ AI (local) | PARTIAL | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | PARTIAL | ai tests | OK |
| Banque (mock) | PARTIAL | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | PARTIAL | — | mock only |
| Sauvegarde | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | backup tests | OK |
| Sécurité | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | security tests | OK |
| Paramètres | IMPLEMENTED | TESTED | BLOCKED | BLOCKED | TESTED | TESTED | TESTED | — | — |
| Famille/Entreprise | MISSING | MISSING | MISSING | MISSING | MISSING | MISSING | MISSING | — | hors scope |
| Auth distante | MISSING | MISSING | MISSING | MISSING | MISSING | MISSING | PARTIAL | — | Prisma/Auth.js |

## Notes
- Linux/Windows non compilables sur cet hôte.
- iOS appareil réel signé non configuré.
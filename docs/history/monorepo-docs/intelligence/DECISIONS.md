# DECISIONS.md — Décisions techniques et produit officielles KALIX

## Format
Chaque décision : **ID** | **Date** | **Statut** | **Contexte** | **Décision** | **Conséquences** | **Références**

---

## DEC-001 | 2026-11-21 | ACTIVE | Nom du produit
**Contexte** : Le projet s'appelait "TENΛ Budget". Le propriétaire veut "KALIX" comme nom public.
**Décision** : 
- Nom public = **KALIX** (partout : UI, stores, site, docs)
- Nom technique Flutter = `kalix` (pubspec.yaml `name: kalix`)
- Package ID Android = `com.kalix.app` (à définir)
- Bundle ID iOS = `com.kalix.app` (à définir)
- **Ne plus utiliser** "TENΛ Budget" comme nom public
- **TENΛ AI** = projet futur distinct, ne pas mélanger
**Conséquences** : Migration marque dans tout le codebase, assets, stores, site web
**Références** : PRODUCT_VISION.md, BRIEF_PRODUIT_REFERENCE.md

---

## DEC-002 | 2026-11-21 | ACTIVE | Application Flutter de référence
**Contexte** : Deux dossiers Flutter existent : `kalix/` et `tena_app/`
**Décision** :
- **`kalix/` = Application Flutter principale** (source de vérité)
- **`tena_app/` = Déprécié** — Récupérer tout code unique, puis supprimer
- Unifier sur `kalix/` pour tous les développements futurs
**Conséquences** : Audit diff kalix vs tena_app, migration code unique, suppression tena_app/
**Références** : PROJECT_CONTEXT.md, ARCHITECTURE.md

---

## DEC-003 | 2026-11-21 | ACTIVE | Architecture multiplateforme
**Contexte** : Trois stacks coexistent : Flutter (kalix), Next.js/React (apps/web), Electron (apps/desktop), Capacitor (apps/mobile)
**Décision** :
| Plateforme | Stack principale | Partage code |
|------------|------------------|--------------|
| Android, iOS, macOS, Windows, Linux | **Flutter (kalix/)** | Logique Dart propre |
| Web PWA (app personnelle) | **Next.js (apps/web)** | Core TypeScript (packages/core) |
| Site vitrine .com | **Next.js (apps/web - routes distinctes)** | UI partagée (packages/ui) |
| Desktop natif | **Flutter (kalix/)** — **PAS Electron** | Même code Flutter |
| Mobile natif | **Flutter (kalix/)** — **PAS Capacitor** | Même code Flutter |

**Raison** : Flutter supporte nativement les 6 plateformes. Electron/Capacitor ajoutent de la complexité sans valeur pour l'app personnelle. Le site vitrine et l'app web restent en Next.js pour le SEO, le SSR, l'accessibilité web native.
**Conséquences** : Déprécier apps/desktop (Electron) et apps/mobile (Capacitor) pour l'app personnelle. Les garder uniquement si besoin site vitrine spécifique.
**Références** : BRIEF_PRODUIT_REFERENCE.md §43-44, ARCHITECTURE.md

---

## DEC-004 | 2026-11-21 | ACTIVE | Base de données locale & Chiffrement
**Contexte** : Web = Dexie/IndexedDB (chiffré), Flutter = SQLite (pas encore chiffré), Serveur = Prisma/Neon (pas déployé)
**Décision** :
- **Web** : IndexedDB + WebCrypto (AES-256-GCM) — **Déjà implémenté**
- **Flutter** : **SQLCipher** (sqflite + sqlcipher_flutter_ffi) — **À implémenter prioritaire**
- **Montants** : **Toujours centimes entiers (Int64)**, jamais float/double
- **Clé de chiffrement** : Dérivée PBKDF2/Argon2 depuis phrase secrète utilisateur
- **Phrase oubliée = Perte données** (pas de récupération, pas de backdoor)
- **Migrations** : Versionnées, testées, réversibles (up/down)
**Conséquences** : Migration SQLite → SQLCipher dans kalix/, alignement format chiffré Web/Flutter
**Références** : BRIEF_PRODUIT_REFERENCE.md §41-45, ARCHITECTURE.md §36

---

## DEC-005 | 2026-11-21 | ACTIVE | Core métier partagé
**Contexte** : `packages/core` (TypeScript) utilisé par apps/web/desktop/mobile. `kalix/` (Flutter) a sa propre logique Dart.
**Décision** :
- **Source de vérité schéma/règles** = `packages/core` (TypeScript)
- **Flutter** : Implémenter la **même logique** en Dart, tests de parité obligatoires
- **Ne pas** créer de pont FFI/Dart-TypeScript (complexité, perf)
- **Stratégie** : Réduire divergence progressivement, valider par tests de non-régression
- **Priorité** : Persistance, Budgets, Objectifs, Import/Export, Sauvegarde
**Conséquences** : Suite de tests de parité Dart/TS, documentation règles métier centralisée
**Références** : BRIEF_PRODUIT_REFERENCE.md §43, ARCHITECTURE.md

---

## DEC-006 | 2026-11-21 | ACTIVE | Banque & Paiement — État réel
**Contexte** : Code contient interfaces bancaires et mocks uniquement. Aucun fournisseur réel configuré.
**Décision** :
- **Aucun écran ne doit laisser croire à une connexion bancaire réelle** tant qu'aucun partenaire n'est signé
- **Mock only** pour développement/test, clairement identifié
- **Partenaire France** : Évaluer AISP/PSIC autorisé ACPR en premier (GoCardless, Budget Insight, etc.)
- **Relais serveur minimal** : Secrets/callbacks uniquement, pas de stockage données bancaires
- **Paiement Iyzico** : Vérification côté serveur uniquement, pas de clés en client
- **Premium** : État vient de vérification serveur, pas de flag local
**Conséquences** : UI banque = "Bientôt disponible" / "Configuration requise", pas de faux connecté
**Références** : BRIEF_PRODUIT_REFERENCE.md §47-55, ARCHITECTURE.md §31

---

## DEC-007 | 2026-11-21 | ACTIVE | Authentification & Accès
**Contexte** : Exigence propriétaire : lien email + code, code initial, pas de redemande à chaque ouverture.
**Décision** :
- **Auth Web** : Auth.js v5 (Credentials + Email magic link + JWT httpOnly)
- **Auth Flutter** : Stockage local chiffré (FlutterSecureStorage) + sync optionnelle
- **Code d'accès** : Magic link email → code court → session longue durée (30j+)
- **Nouvel appareil** : Nouveau magic link, pas de réauthentification appareil de confiance
- **Hors ligne** : Accès complet aux données locales sans auth serveur
- **Multi-appareil** : Sync optionnelle, pas obligatoire pour usage personnel
**Conséquences** : Parcours onboarding distinct Web/Flutter, même logique métier
**Références** : BRIEF_PRODUIT_REFERENCE.md §23-28, ARCHITECTURE.md §28

---

## DEC-008 | 2026-11-21 | ACTIVE | Design System unifié
**Contexte** : Flutter (Material 3) + Web (Tailwind + composants custom) = deux systèmes.
**Décision** :
- **Source unique** : Tokens design (couleurs, espacements, rayons, typo, ombres) en **JSON/YAML** partagé
- **Flutter** : `ThemeData` généré depuis tokens + composants Dart
- **Web** : Tailwind config + composants React générés depuis tokens
- **Cohérence visuelle** : Identique sur 6 plateformes (pas d'adaptation "étirée")
- **Responsive** : Breakpoints unifiés (375, 768, 1024, 1440)
- **Mode sombre** : Natif (OS) + forçage manuel
**Conséquences** : Repository `packages/design-tokens` ou `packages/ui/tokens`, build step génération
**Références** : PRODUCT_VISION.md, DESIGN_SYSTEM.md

---

## DEC-009 | 2026-11-21 | ACTIVE | Site Internet — Séparation nette
**Contexte** : apps/web sert actuellement de site vitrine + app personnelle.
**Décision** :
- **Deux produits techniques distincts** :
  1. **Site vitrine** (`kalix.com`) : Marketing, features, téléchargements, FAQ, contact, mentions — **Statique/SSG**, Next.js export
  2. **App web personnelle** (`app.kalix.com`) : Application complète, auth, données — **SPA/PWA**, Next.js
- **Pas de mélange** : Routes, layouts, bundles séparés
- **Déploiement** : Vercel (site) + Vercel/autre (app) — domaines distincts
**Conséquences** : Restructuration apps/web → apps/site + apps/app (ou routes strictement séparées)
**Références** : BRIEF_PRODUIT_REFERENCE.md §30-37, PRODUCT_VISION.md

---

## DEC-010 | 2026-11-21 | ACTIVE | Tests & Qualité — Standards
**Contexte** : 170+ tests Vitest définis, 0 exécutés en CI (pas d'internet). Flutter tests basiques.
**Décision** :
| Niveau | Outil | Couverture cible | Exécution |
|--------|-------|------------------|-----------|
| Unitaires Core TS | Vitest | > 80% | `pnpm test` (local + CI) |
| Unitaires Flutter | `flutter_test` | > 70% | `flutter test` (local + CI) |
| Intégration Core | Vitest + DB test | Parcours critiques | `pnpm test:integration` |
| Intégration Flutter | `integration_test` | Parcours critiques | `flutter test integration_test` |
| E2E Web | Playwright | Parcours utilisateur complets | `pnpm playwright test` |
| E2E Mobile/Desktop | Patrol / Flutter Driver | Parcours critiques | CI dédiée (macOS/Windows) |
| Lint TS | ESLint + Prettier | 0 erreur | `pnpm lint` + pre-commit |
| Lint Dart | `dart analyze` + `dart format` | 0 erreur | `flutter analyze` + pre-commit |
| Typecheck TS | `tsc --noEmit` | 0 erreur | `pnpm typecheck` |

**CI** : GitHub Actions (Linux/macOS/Windows matrix), artefacts build, rapport couverture
**Conséquences** : Setup CI complet, seuils de qualité bloquants sur merge
**Références** : TESTING.md, ARCHITECTURE.md §29

---

## DEC-011 | 2026-11-21 | ACTIVE | Gestion des versions & Releases
**Contexte** : Version actuelle `1.0.0+1` dans les deux pubspec.yaml. Pas de stratégie définie.
**Décision** :
- **Versioning** : SemVer `MAJOR.MINOR.PATCH+BUILD`
- **Flutter** : `version: 1.0.0+1` → `build-name` = version, `build-number` = incrémenté chaque build
- **Web** : `package.json` version alignée sur Flutter
- **Tags Git** : `v1.0.0`, `v1.0.1`, etc. (annotés)
- **Changelog** : `CHANGELOG.md` (format Keep a Changelog) mis à jour à chaque release
- **Releases** : GitHub Releases + artefacts (APK, IPA, DMG, MSIX, AppImage, Web ZIP)
- **Canaux** : `alpha` (dev), `beta` (test), `stable` (prod)
**Conséquences** : Scripts release automatisés, signature builds (keystore, certificats Apple, Microsoft)
**Références** : CHANGELOG.md

---

## DEC-012 | 2026-11-21 | ACTIVE | Documentation agents — Ce système
**Contexte** : Le propriétaire ne veut plus réexpliquer le projet à chaque session.
**Décision** :
- **Système documentaire permanent** dans `docs/intelligence/`
- **Règle absolue** : Lecture obligatoire au début, mise à jour obligatoire à la fin
- **Fichiers** : 14 fichiers spécialisés (voir AGENTS.md)
- **Pas de duplication** : Adapter l'existant (`docs/`) au lieu de recréer
- **SESSION_HANDOFF.md** = Transmission inter-sessions critique
**Conséquences** : Ce fichier + 13 autres créés/maintenus par les agents
**Références** : AGENTS.md, SESSION_HANDOFF.md
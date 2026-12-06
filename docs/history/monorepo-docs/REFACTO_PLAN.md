# KALIX — Plan de refonte (analyse)

Date : 22 novembre 2026

## 1. Objectif

Unifier KALIX en un seul produit cohérent, local-first, multiplateforme, en réduisant la divergence entre Flutter (`kalix/`) et le Core TypeScript (`packages/core`), sans réécrire brutalement les applications.

## 2. Constats (analyse)

- `kalix/` est la source Flutter de vérité (89 fichiers Dart, plus riche que `tena_app/`).
- `tena_app/` est une copie dépréciée à fusionner puis supprimer.
- `packages/core` est la source de vérité pour le Web/Electron/Capacitor, mais n'est pas utilisé par Flutter.
- Deux logiques métier parallèles (Dart vs TypeScript) → risque de divergence des calculs.
- Site vitrine et app web sont mélangés dans `apps/web`.
- Banque = mock uniquement (aucun fournisseur réel).
- Chiffrement Flutter = SQLite non chiffré (SQLCipher à implémenter).
- Tests : Flutter 311 OK, Core 284 OK, builds natifs validés (macOS, iOS sim, Android, Web).

## 3. Architecture cible

- Mobile/Desktop (6 plateformes) : Flutter `kalix/` unique.
- Web PWA + site vitrine : Next.js séparé (site vs app).
- Core TypeScript : source schéma/règles, parité Dart validée par tests.
- Données locales chiffrées (SQLCipher Flutter, WebCrypto Web).
- Sauvegarde portable commune `.kalix.backup`.

## 4. Priorités (ordre)

1. Persistance & sauvegarde/restauration fiables (atomiques, vérifiées).
2. Tranche personnelle complète : onboarding → compte → transactions → budgets → objectifs → exports.
3. SQLCipher dans `kalix/` + alignement format chiffré.
4. Suppression des données de démo des parcours présentés comme fonctionnels.
5. Séparation site vitrine (`kalix.com`) / app web (`app.kalix.com`).
6. Partenaire bancaire autorisé (AISP) + relais serveur minimal.
7. Vérification paiement Iyzico côté serveur.
8. Réduction divergence Flutter/Core via tests de parité.

## 5. Plan par phases

### Phase A — Fondations (immédiat)
- Auditer et récupérer le code unique de `tena_app/` vers `kalix/`.
- Déprécier puis supprimer `tena_app/`.
- Mettre en place tests de parité Dart/TS pour budgets, objectifs, import/export.

### Phase B — Persistance & sécurité
- Implémenter SQLCipher dans `kalix/`.
- Aligner le format de sauvegarde portable.
- Tests de migration up/down.

### Phase C — Tranche personnelle
- Onboarding adapté + profil local chiffré.
- Dashboard avec états vides explicites.
- Transactions, budgets, objectifs, exports bout-en-bout.

### Phase D — Web & site
- Rendre l'app web personnelle utilisable (données réelles, pas de démo).
- Construire le site vitrine séparé.

### Phase E — Banque & paiement
- Choisir partenaire AISP autorisé.
- Implémenter adaptateur + relais serveur.
- Vérifier Iyzico côté serveur.

### Phase F — Famille & entreprise
- Après validation de la version personnelle.

## 6. Risques

- Duplication Dart/TS peut diverger silencieusement → tests de parité obligatoires.
- Migration SQLite → SQLCipher risque de perte de données → sauvegarde avant migration.
- Site vitrine/app web mélangés → confusion utilisateur → séparation stricte.

## 7. Actions immédiates

- Démarrer Phase A : audit diff `kalix` vs `tena_app`.
- Mettre à jour `docs/intelligence/TASKS.md` avec les tâches Phase A.
- Ne pas toucher aux données utilisateur réelles.
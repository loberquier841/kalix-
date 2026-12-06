# AGENTS.md — KALIX

Ce document définit les règles de travail pour les agents de développement du projet KALIX.

## Règle absolue — Début de session

Chaque agent doit, au démarrage de toute session :

1. Lire `AGENTS.md` (ce fichier)
2. Lire `docs/intelligence/PROJECT_CONTEXT.md` — Contexte général du projet
3. Lire `docs/intelligence/PRODUCT_VISION.md` — Vision produit
4. Lire `docs/intelligence/DECISIONS.md` — Décisions officielles
5. Lire `docs/intelligence/ARCHITECTURE.md` — Architecture technique
6. Lire `docs/intelligence/TASKS.md` — Tâches et dernier état de développement
7. Lire `docs/intelligence/INCIDENTS.md` — Incidents et problèmes connus
8. Lire `docs/intelligence/KNOWN_BUGS.md` — Bugs connus
9. Vérifier l'état réel du dépôt (`git status`, structure des fichiers)

## Règle absolue — Fin de session

Chaque agent doit, à la fin de toute session :

1. Mettre à jour `docs/intelligence/SESSION_HANDOFF.md` avec :
   - État réel du dépôt (branche, commit, fichiers modifiés)
   - Fonctionnalités implémentées / testées / validées
   - Erreurs restantes et risques
   - Tâches en cours et prochaine action précise
2. Mettre à jour `docs/intelligence/TASKS.md` (statut des tâches)
3. Mettre à jour `docs/intelligence/CHANGELOG.md` (changements effectués)
4. Mettre à jour `docs/intelligence/KNOWN_BUGS.md` / `INCIDENTS.md` si applicable

## Interdictions strictes

Ne jamais :
- Supprimer des données utilisateur ou fichiers `.backup`
- Écraser des modifications utilisateur sans validation
- Réinitialiser le dépôt (`git reset --hard`, `git clean -fd`)
- Changer les identifiants de l'application (`applicationId`, `bundleId`, `name` dans pubspec) sans migration documentée
- Modifier les clés de chiffrement ou schémas de base de données sans migration sûre
- Effectuer `git commit` ou `git push` sans autorisation explicite du propriétaire
- Déployer sans autorisation explicite
- Inventer des résultats de tests ou des validations

## Droits d'autonomie

Les agents peuvent, sans demander d'autorisation :
- Corriger des bugs
- Refactoriser du code
- Créer des composants réutilisables
- Ajouter des tests unitaires et d'intégration
- Améliorer les performances
- Améliorer le design system
- Développer de nouvelles fonctionnalités documentées dans `TASKS.md`
- Mettre à jour la documentation
- Organiser les tâches
- Préparer les plateformes (configurations, builds)

## Coordination KILO / ANTIGRAVITY

| Agent | Responsabilités principales |
|-------|----------------------------|
| **KILO** | Développement technique, corrections, services métier, tests, Linux, fiabilité, robustesse, optimisations |
| **ANTIGRAVITY** | Architecture globale, expérience utilisateur, design system, dashboard, fonctionnalités produit, site Internet, cohérence multiplateforme |

Avant de modifier un fichier, vérifier dans `TASKS.md` si l'autre agent y travaille. En cas de conflit : arrêter, comparer, préserver les deux contributions.

## Structure du monorepo

```
/Users/loisberquier/KALIX/          ← Source de vérité (git repo)
├── kalix/                          ← Application Flutter principale (KALIX)
├── tena_app/                       ← Ancienne copie Flutter (à déprécier)
├── apps/
│   ├── web/                        ← Site Next.js (site vitrine + app web)
│   ├── desktop/                    ← Application Electron (réutilise apps/web)
│   └── mobile/                     ← Application Capacitor (réutilise apps/web)
├── packages/
│   ├── core/                       ← Logique métier partagée (TypeScript)
│   ├── banking/                    ← Connecteurs bancaires
│   ├── db/                         ← Schéma base de données (Prisma/Dexie)
│   ├── import-engine/              ← Import CSV/Excel/OFX
│   ├── shared/                     ← Utilitaires partagés
│   └── ui/                         ← Composants UI partagés
└── docs/
    └── intelligence/               ← Documentation agents (ce système)
```

## Commandes utiles

```bash
# Aller à la racine du projet
cd /Users/loisberquier/KALIX

# Vérifier l'état git
git status

# Lancer les tests (Core TypeScript)
cd packages/core && pnpm test

# Lancer l'app Flutter (kalix)
cd kalix && flutter run

# Build Flutter
cd kalix && flutter build apk --release  # Android
cd kalix && flutter build ios --release  # iOS (sur Mac)
cd kalix && flutter build linux --release
cd kalix && flutter build macos --release
cd kalix && flutter build windows --release  # Sur Windows

# Lancer le site web
cd apps/web && pnpm dev
```

## Sources de vérité

- **Code Flutter principal** : `/Users/loisberquier/KALIX/kalix/`
- **Core TypeScript partagé** : `/Users/loisberquier/KALIX/packages/core/`
- **Site web / App web** : `/Users/loisberquier/KALIX/apps/web/`
- **Documentation agents** : `/Users/loisberquier/KALIX/docs/intelligence/`
- **Documentation projet historique** : `/Users/loisberquier/KALIX/docs/`

Le dossier `/Users/loisberquier/tena-budget/` n'est **pas** le projet source (build output uniquement).
# Volume III — ce qui a été retenu (2026-12-12)

`KALIX_Volume_III_Autonomous_Development_System.md` (dans ce dossier) décrit un système de mémoire et d'autonomie pour un agent de développement, avec une arborescence de ~25 fichiers (`docs/master/`, `docs/architecture/`, `docs/specifications/`, `docs/operations/`…).

Le document le dit lui-même : « Cette structure est une proposition à adapter à l'organisation réellement présente dans le dépôt. » KALIX a déjà un système équivalent, qui fonctionne, et que CLAUDE.md impose de garder comme source unique (« Une information = un seul endroit ; les autres fichiers y renvoient »). Dupliquer la structure proposée aurait créé deux sources concurrentes pour la même information. Voici la correspondance :

| Proposé (Volume III) | Existe déjà dans KALIX |
|---|---|
| `AUTONOMY_POLICY.md`, `PROJECT_RULES.md` (limites, niveaux d'autonomie, règle de non-destruction) | `CLAUDE.md` — « Règles absolues » (déjà : pas de `reset/clean/checkout/pull/push/commit` sans autorisation précise, pas de suppression massive, pas de publication sans autorisation, jamais présenter une fonctionnalité prévue comme opérationnelle, jamais affirmer un test réussi sans l'avoir exécuté) |
| `MASTER_CONTEXT.md` | `CLAUDE.md` + `docs/PROJECT_CONTEXT.md` |
| `PRODUCT_DECISIONS.md` / `ARCHITECTURE_DECISIONS.md` | `docs/DECISIONS.md` |
| `FEATURE_REGISTRY.md` (état par fonctionnalité) | `docs/FUNCTIONAL_CATALOGUE.md` — 8 000 identifiants, déjà noté FAIT / INCOMPLET / CASSÉ / ABSENT par domaine |
| `CURRENT_STATE.md` / `TASK_BACKLOG.md` | `docs/ROADMAP.md` + `docs/KNOWN_ISSUES.md` (déjà en P0/P1/P2) |
| `SECURITY_ARCHITECTURE.md` | `SECURITY.md` |
| `TEST_STRATEGY.md` | `docs/TESTING.md` |
| `SYSTEM_ARCHITECTURE.md` / `MODULE_ARCHITECTURE.md` | `docs/ARCHITECTURE.md` |
| `DEVELOPMENT_GUIDE.md` | `docs/DEVELOPMENT_GUIDE.md` |
| `personalization/` (préférences, questionnaire) | `docs/SPECIFICATIONS.md` + le questionnaire d'onboarding existant |

**Ce qui n'existait pas et qui est une vraie bonne idée, à faire séparément si Loïs le confirme :** un format explicite « préférence personnelle » vs « décision produit » dans `docs/DECISIONS.md` (partie 4.4 du document) — actuellement `docs/DECISIONS.md` ne distingue pas les deux.

**Ce qui ne s'applique pas tel quel :** la personnalisation « par conversation » (partie 4) suppose un assistant IA conversationnel branché sur les réglages de l'app — `IA TENΛ`/IA KALIX est aujourd'hui une analyse locale, pas un agent qui modifie les préférences depuis une discussion dans l'app ; ce serait un développement neuf, pas une réorganisation de documentation.

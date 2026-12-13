# Cahier des charges — travail délégué à un autre agent (Antigravity ou autre)

Document écrit le 2026-12-13 pour donner à un autre outil/agent IA de quoi travailler sur KALIX sans réexpliquer tout le projet. **Non normatif** : en cas de contradiction, `CLAUDE.md` et les fichiers qu'il référence font foi.

## 1. Avant de commencer (obligatoire)

Lire, dans l'ordre, dans ce dépôt (`kalix-repo`) :
1. `CLAUDE.md` — règles absolues du projet.
2. `docs/PROJECT_CONTEXT.md` — identité, historique.
3. `docs/DECISIONS.md` — décisions déjà prises (ne pas les re-discuter sans raison).
4. `docs/KNOWN_ISSUES.md` — bugs déjà connus et leur priorité.
5. `docs/FUNCTIONAL_CATALOGUE.md` — état réel de chacun des 160 domaines fonctionnels (FAIT / INCOMPLET / CASSÉ / ABSENT), avec les 8 000 identifiants `KALIX-Fxxxxx` de référence.
6. `docs/ROADMAP.md` — ordre des phases.

Puis vérifier l'état réel du dépôt avant toute modification :
```bash
cd app && flutter analyze && flutter test
```

## 2. Règles absolues (copiées de CLAUDE.md — ne pas les ignorer)

- **Jamais** sans l'accord explicite de Loïs, pour l'opération précise : `git reset`, `git clean`, `git checkout`, `git pull`, `git push`, `git commit`.
- Aucune suppression massive de fichiers ; un fichier qui semble inutile se déplace dans une archive locale et se documente, il ne se supprime pas.
- Aucune publication (dépôt, site, store) sans autorisation.
- Aucun secret, fichier personnel, build généré, sauvegarde ou modèle IA dans Git.
- **Ne jamais présenter une fonctionnalité prévue comme opérationnelle.** Si une interface existe mais que la logique derrière est un connecteur façade ou ne fait rien de réel, le dire clairement dans le code (commentaire) et dans `docs/KNOWN_ISSUES.md`.
- **Ne jamais affirmer qu'un test passe sans l'avoir exécuté.** Toujours coller la commande et son résultat réel.
- Ne jamais activer un repli de sécurité silencieux (clé en clair, clé éphémère, déverrouillage par défaut).
- Toute migration de schéma ou de format chiffré se teste sur des données existantes avant d'être considérée faite.
- Après toute évolution : mettre à jour `CHANGELOG.md` (et `docs/DECISIONS.md` / `docs/KNOWN_ISSUES.md` / `docs/TESTING.md` selon le cas) — une information à un seul endroit, pas dupliquée.

## 3. Tâches prioritaires (état vérifié le 2026-12-13)

Chaque tâche indique le constat exact, où regarder, et ce qui compte comme « fait ». Ne pas inventer de nouvelle fonctionnalité en dehors de cette liste sans la faire valider par Loïs d'abord (voir § 5).

### P0 — Retirer une affirmation fausse
`app/lib/pages/bank_provider_page.dart` affiche, pour GoCardless, un texte du genre « Déjà testé et opérationnel avec GoCardless sandbox ». **Constat : ce n'est pas vérifié.** Personne n'a testé de connexion bancaire réelle (ni sandbox, ni vraie banque) — voir `docs/KNOWN_ISSUES.md`.
**Fait quand :** le texte est retiré ou reformulé pour dire l'état réel (code présent, jamais essayé en conditions réelles), et `docs/KNOWN_ISSUES.md` est mis à jour en conséquence.

### P1 — Connexion bancaire GoCardless : premier essai réel
Le code (app Flutter + `connector/`, connecteur Dart autonome) est déjà solide : `dart analyze`/`flutter analyze` à 0 souci, tous les tests passent (voir `connector/README.md` pour le lancer). **Ce qui manque : un essai de bout en bout**, au moins avec le bac à sable GoCardless (institution `SANDBOXFINANCE_SFIN0000`, aucune vraie banque requise).
Prérequis que seul Loïs peut fournir : un compte développeur GoCardless Bank Account Data (gratuit) → `GOCARDLESS_SECRET_ID` / `GOCARDLESS_SECRET_KEY`, jamais commités, passés en variables d'environnement locales.
**Fait quand :** une session complète (créer une session → lien d'autorisation → `GET /sessions/{id}` jusqu'à accounts non vide → importer des opérations) a tourné une fois avec le bac à sable, et le résultat (commande + sortie) est collé dans `docs/TESTING.md`.

### P1 — IA locale réelle (actuellement une coquille honnête)
`app/lib/services/ai/local_ai_service.dart` : aucun modèle de langage ne tourne réellement aujourd'hui (le code le dit lui-même en commentaire). Les réponses viennent des `FinanceTools` déterministes (vraies données SQLite), jamais inventées — c'est volontaire et ne doit pas changer. `flutter_llama` a été retiré (DEC-024, voir `docs/DECISIONS.md`) car il cassait les builds macOS/Android.
**Objectif :** faire tourner un vrai petit modèle (Qwen 0.6B ou Gemma 3 1B, déjà référencés dans le code) en local, avec un runtime qui ne casse pas les builds — évaluer `llama_cpp_dart` ou une alternative, sur macOS (M2) et Android (Redmi Note 14 si disponible, sinon émulateur).
**Fait quand :** un modèle tourne réellement hors ligne, le téléchargement vérifie une somme SHA-256 (jamais de confiance aveugle dans un fichier téléchargé), et `AiModelStatus.ready` ne passe à `ready` que si un fichier de modèle valide est réellement présent — jamais avant.

### P1 — Synchronisation locale multi-appareils : code orphelin
`app/lib/connect/` (découverte d'appareils, appairage sécurisé Ed25519) existe et a ses propres tests, mais **n'est importé par aucun écran** (`docs/KNOWN_ISSUES.md`). Personne ne peut aujourd'hui appairer deux appareils depuis l'interface.
**Fait quand :** un écran (dans `app/lib/pages/`) permet de lancer la découverte, voir les appareils trouvés, et déclencher l'appairage via le code déjà existant — sans dupliquer la logique de `lib/connect/`.

### P2 — SQLCipher (chiffrement de la base entière)
Actuellement le chiffrement est au niveau des champs (`CryptoService`), pas de la base SQLite entière. Étudier `sqflite_sqlcipher` ou `sqlite3` + SQLCipher, avec un plan de migration testé sur une base existante non vide (jamais de migration non testée — règle absolue).
**Fait quand :** une étude écrite (faisabilité, impact batterie/perf, plan de migration) est ajoutée à `docs/DECISIONS.md` comme décision ouverte, avant toute implémentation.

### P2 — Catalogue fonctionnel : combler les domaines ABSENTS
`docs/FUNCTIONAL_CATALOGUE.md` liste 61 domaines sur 160 encore ABSENTS (aucun code), classés par partie (plateformes, comptes et transactions, budgets...). Prendre un domaine à la fois dans ce fichier, jamais plusieurs en même temps, et mettre à jour le tableau de synthèse une fois le domaine réellement testé (pas juste codé).

## 4. Ce qui n'est délibérément PAS dans cette liste

- Reconstruire le site de présentation : déjà avancé séparément, voir `docs/WEBSITE_SPECIFICATIONS.md`.
- Dupliquer la documentation existante dans de nouveaux fichiers (`docs/history/VOLUME_III_CORRESPONDANCE.md` explique pourquoi une structure parallèle a été refusée).
- Toute opération de paiement, de transfert bancaire réel, ou de connexion à un vrai compte bancaire personnel : interdit à un agent, quel qu'il soit.

## 5. Avant d'ajouter une tâche qui n'est pas dans cette liste

Écrire la proposition dans `docs/DECISIONS.md` (section décisions ouvertes) et attendre la validation de Loïs avant de coder — pas de nouvelle fonctionnalité « surprise » en dehors de ce qui est déjà demandé ici ou dans `docs/ROADMAP.md`.

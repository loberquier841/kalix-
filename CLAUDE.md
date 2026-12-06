# CLAUDE.md — Instructions permanentes du projet KALIX

Ce dépôt est la **mémoire officielle et permanente** de KALIX. Toute information technique importante (décision, correction, test, problème) doit y être écrite ; rien ne doit rester uniquement dans une conversation.

## À lire au début de chaque session (dans cet ordre)
1. Ce fichier.
2. [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md) : identité, historique, emplacements.
3. [docs/DECISIONS.md](docs/DECISIONS.md) : décisions en vigueur et décisions ouvertes.
4. [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) : problèmes vérifiés, priorités.
5. [docs/ROADMAP.md](docs/ROADMAP.md) : phase en cours et prochaine étape.
6. Le document propre à la tâche (tableau ci-dessous).
Puis vérifier l'état réel : `git status`, `flutter analyze`, `flutter test` dans `app/`.

## Identité
- Nom public unique : **KALIX** (aucun suffixe). Anciens noms : TENΛ Budget, NOVA Finance. **TENΛ AI** est un projet séparé : ne pas le renommer ni le fusionner.
- Propriétaire et décideur : Loïs. Claude (ou tout autre assistant) : responsable technique et conseil ; doit argumenter et refuser une mauvaise solution.
- Langue : français.
- Libellés validés : « IA KALIX (analyse locale) », « Banque KALIX (préparation) ».

## Structure du dépôt
```
app/          Application Flutter KALIX (package `kalix`)
connector/    Connecteur Dart GoCardless autonome (expérimental, hors application)
installer/    Packaging Windows (Inno Setup, MSIX)
website/      Site officiel (à construire — voir docs/WEBSITE_*)
docs/         Documentation de référence ; docs/history/ = archives non normatives
```

## Règles absolues
- Interdits sans autorisation explicite de Loïs pour l'opération précise : `git reset`, `git clean`, `git checkout`, `git pull`, `git push`, `git commit`.
- Aucune suppression massive ; ne jamais supprimer un fichier parce qu'il « semble inutile » : le déplacer dans une archive locale et le documenter.
- Aucune publication (dépôt, site, store) sans autorisation.
- Aucun secret, fichier personnel, build généré, sauvegarde ou modèle IA dans Git (voir `.gitignore`).
- Ne jamais présenter une fonctionnalité prévue comme opérationnelle ; aucune donnée financière fictive.
- Ne jamais affirmer qu'un test passe sans l'avoir exécuté ; consigner commande et résultat dans `docs/TESTING.md`.
- Ne jamais activer un repli non sécurisé silencieusement (clé en clair, clé éphémère, déverrouillage par défaut).
- Toute migration de schéma ou de format chiffré est testée sur des données existantes.

## Méthode de travail
Comprendre → lire le code → identifier dépendances et conséquences → modifier le minimum → `flutter analyze` (0 erreur) + `flutter test` (tout vert) → documenter.

## Après chaque évolution importante (obligatoire)
| Quoi | Où |
|---|---|
| Changement de code | `CHANGELOG.md` |
| Décision technique ou produit | `docs/DECISIONS.md` |
| Bug trouvé / corrigé | `docs/KNOWN_ISSUES.md` |
| Tests lancés et résultats | `docs/TESTING.md` |
| Avancement, statut des fonctionnalités | `docs/ROADMAP.md`, `docs/SPECIFICATIONS.md` |
| Sécurité | `SECURITY.md` |
Une information = un seul endroit ; les autres fichiers y renvoient.

## Documents
| Fichier | Contenu |
|---|---|
| [README.md](README.md) | Présentation courte et démarrage |
| [docs/PROJECT_CONTEXT.md](docs/PROJECT_CONTEXT.md) | Historique, environnement, emplacements locaux |
| [docs/DECISIONS.md](docs/DECISIONS.md) | Registre des décisions |
| [docs/SPECIFICATIONS.md](docs/SPECIFICATIONS.md) | Exigences de l'application et statut de chaque espace |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Architecture Flutter réelle et cible |
| [docs/ROADMAP.md](docs/ROADMAP.md) | Phases et priorités |
| [docs/KNOWN_ISSUES.md](docs/KNOWN_ISSUES.md) | Problèmes connus |
| [SECURITY.md](SECURITY.md) | État de sécurité, faiblesses, limites |
| [docs/DEVELOPMENT_GUIDE.md](docs/DEVELOPMENT_GUIDE.md) | Environnement, conventions, commandes |
| [docs/TESTING.md](docs/TESTING.md) | Tests et état de référence |
| [docs/RELEASE_PROCESS.md](docs/RELEASE_PROCESS.md) | Publication des versions de l'application |
| [docs/WEBSITE_SPECIFICATIONS.md](docs/WEBSITE_SPECIFICATIONS.md) | Contenu du site |
| [docs/WEBSITE_ARCHITECTURE.md](docs/WEBSITE_ARCHITECTURE.md) | Technique et hébergement du site |
| [docs/PUBLISHING_GIT.md](docs/PUBLISHING_GIT.md) | Mise en place et publication de ce dépôt |
| [CHANGELOG.md](CHANGELOG.md) | Historique des changements |

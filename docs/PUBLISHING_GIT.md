# Publication du dépôt sur GitHub

Dépôt cible : `https://github.com/loberquier841/kalix-` (vide au 2026-12-06).
Dossier local préparé : `/Users/loisberquier/kalix-repo` (aucun dépôt Git initialisé, rien de publié).

## Pourquoi un dépôt neuf
L'historique de `/Users/loisberquier/KALIX` (remote `tena-budget`) contient un fichier de 491 Mo, refusé par GitHub (limite 100 Mo), et l'ancien monorepo abandonné. Il reste intact comme archive. Voir DEC-023.

## Vérifications faites avant publication (2026-12-06)
- `flutter pub get`, `flutter analyze` (0 erreur), `flutter test` (391/391) dans `app/`.
- Aucun fichier > 5 Mo, aucun `.gguf`, `.apk`, `.dmg`, `.backup*`, `local.properties`, `key.properties`, keystore, `.env`.
- Recherche de motifs de secrets (clés API, clés privées) : voir le compte rendu dans CHANGELOG.

À refaire juste avant de publier :
```bash
cd /Users/loisberquier/kalix-repo
find . -type f -size +5M
grep -rIlE "BEGIN (RSA |EC )?PRIVATE KEY|AIza[0-9A-Za-z_-]{35}|sk_live_|ghp_[0-9A-Za-z]{36}" . 
```
Les deux commandes doivent ne rien afficher.

## Procédure (à exécuter par Loïs, ou par l'assistant sur autorisation explicite)
1. Vérifier sur GitHub que le dépôt `kalix-` est **privé** (Settings → General → Danger Zone → visibilité) et vide.
2. Initialiser et contrôler ce qui sera enregistré :
```bash
cd /Users/loisberquier/kalix-repo
git init -b main
git add .
git status
```
   Relire la liste : uniquement `app/`, `connector/`, `installer/`, `docs/`, `website/` et les fichiers racine.
3. Premier enregistrement :
```bash
git commit -m "KALIX : import initial de l'application Flutter et de la documentation de référence"
```
4. Relier et publier :
```bash
git remote add origin https://github.com/loberquier841/kalix-.git
git push -u origin main
```
   Si GitHub demande une authentification : utiliser `gh auth login` ou un jeton personnel saisi par Loïs (jamais écrit dans un fichier du dépôt).
5. Contrôle après publication : ouvrir le dépôt sur GitHub, vérifier que `CLAUDE.md` et `docs/` s'affichent et qu'aucun fichier indésirable n'apparaît.

## Publication effectuée (2026-12-06)
- `gh auth login --web` (compte `loberquier841`, jeton dans le trousseau macOS, jamais dans le dépôt), puis `gh auth setup-git`.
- Le dépôt GitHub contenait déjà un commit « Initial commit » (README de 8 octets). Choix de Loïs : fusion plutôt qu'écrasement — `git fetch origin` puis `git merge origin/main --allow-unrelated-histories -X ours` (commit `bdf76ed`), puis `git push -u origin main`.
- Contrôle : la racine GitHub affiche `.gitignore`, `CHANGELOG.md`, `CLAUDE.md`, `README.md`, `SECURITY.md`, `app/`, `connector/`, `docs/`, `installer/`, `website/`.

## Retour arrière
- Avant le push : supprimer simplement le dossier `.git` créé à l'étape 2 (aucun effet sur les fichiers).
- Après le push d'un fichier indésirable : ne pas réécrire l'historique sans analyse ; si c'est un secret, le **révoquer immédiatement** chez le fournisseur, puis décider de la purge.

## Après publication
- Le développement se fait dans `/Users/loisberquier/kalix-repo` ; `/Users/loisberquier/KALIX` devient une archive en lecture seule (jamais supprimée).
- Chaque modification suit les règles de CLAUDE.md ; commits et push uniquement sur autorisation.

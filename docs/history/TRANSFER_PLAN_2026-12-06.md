# Plan de transfert vers `github.com/loberquier841/kalix-`

Principe : **copier**, jamais déplacer ni supprimer. Le dépôt local `/Users/loisberquier/KALIX` et son remote `tena-budget` restent intacts comme archive.

## Pourquoi ne pas pousser l'historique existant
- L'historique contient un fichier de 491 Mo (modèle GGUF) : GitHub refuse > 100 Mo.
- L'historique (1,1 Go) mêle Next.js, Electron, Capacitor, `tena_app`, sauvegardes.
- Réécrire l'historique (filter-repo) serait une opération risquée sans bénéfice : l'historique complet reste disponible dans `tena-budget`.
→ Recommandation : **nouveau dépôt avec un premier commit propre**, qui référence `tena-budget@b8f688c` / `@8b39e8d` comme origine.

## Structure proposée
```
kalix-/
  README.md  CLAUDE.md  CHANGELOG.md  SECURITY.md  LICENSE (à décider)  .gitignore
  app/          ← copie de KALIX/kalix (sans build/, .dart_tool/, *.backup*, assets/ai_models/)
    test/fixtures/   ← fixtures copiées depuis packages/core et installer/
  website/      ← nouveau site statique (à construire, Phase 8)
  installer/    ← copie de KALIX/installer (packaging Windows)
  docs/         ← ce dossier
```
Le monorepo TypeScript n'est pas transféré (option : branche `legacy-typescript` plus tard si Loïs le souhaite).

## Fichiers exclus (`.gitignore` proposé dans `kalix-repo-staging/.gitignore.proposed`)
build/, .dart_tool/, .flutter-plugins*, .idea/, *.iml, .DS_Store, *.backup*, *.before_*, *_orig.dart, ai_models/, *.gguf, *.apk, *.aab, *.dmg, *.pkg, *.deb, *.zip, release/, *.odt, .~lock*, *.tsbuildinfo, .env*, key.properties, *.jks, *.keystore, Pods/, ephemeral/, node_modules/, .turbo/, .next/.

## Étapes (chacune soumise à accord)
1. **Décider** : correction de la compilation avant ou après transfert (recommandé : avant, dans `KALIX/kalix`, pour un premier commit qui compile).
2. Créer `/Users/loisberquier/kalix-repo` (nouveau dossier), y copier par `rsync` avec la liste d'exclusions (`rsync -a --exclude-from=...`), sans `--delete`.
3. Copier les docs de `kalix-repo-staging/`.
4. Vérifier : `flutter pub get && flutter analyze && flutter test` dans `kalix-repo/app`.
5. Vérifier l'absence de secrets (`git ls-files` + recherche de motifs de clés) et de fichiers > 50 Mo.
6. `git init`, ajout du remote `kalix-`, premier commit — **sur autorisation de Loïs**.
7. `git push` — **sur autorisation de Loïs**.
8. Le développement continue dans `kalix-repo` ; `KALIX/` devient une archive en lecture seule (jamais supprimée).

## Modèle IA
Conserver `qwen2.5-0.5b-instruct-q4_k_m.gguf` hors Git (dossier local, ou GitHub Releases / Hugging Face comme source avec somme SHA-256). L'application le charge depuis un fichier choisi ou téléchargé, jamais depuis les assets.

# website/ — Site officiel KALIX (sortie générée, à publier sur Cloudflare Pages)

**Ne pas éditer à la main : ce dossier est produit par `website-src/`.**

- Source du générateur (récupérée de `~/Downloads/KALIX_SITE_COMPLET.zip`, 6 déc. 2026) : `../website-src/` — données dans `src/data/`, pages dans `src/pages/`, traductions dans `src/i18n/` (7 langues).
- Surcouche v2 (thème sombre/clair, logo prismatique, recherche globale, feuille de route, 5 pages modules) : `../website-src/v2/`.
- Reconstruire : `cd ../website-src && node build-all.mjs` (ajouter `SITE_URL=https://…` pour canonical + sitemap).
- Cloudflare Pages : preset None, pas de commande de build, répertoire de sortie = ce dossier (`website`).
- Suivi : [KALIX_AUDIT.md](KALIX_AUDIT.md). Aucune publication sans accord de Loïs.
- `_build/` : ancienne copie de travail des scripts v2 (référence : `website-src/v2/`), exclue du zip.

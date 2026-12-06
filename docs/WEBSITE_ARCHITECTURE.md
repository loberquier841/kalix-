# Site KALIX — architecture technique

## Existant
| Source | Nature | Évaluation |
|---|---|---|
| `apps/web` (Next.js 14) | App Web complète + vitrine, next-auth, bcrypt, Dexie, next-pwa, middleware, API | Inadaptée : serveur, authentification, données financières dans le navigateur ; `ignoreBuildErrors: true` ; dépend des paquets `@tena/*` |
| `apps/web/site web.zip` (8 nov.) | HTML/CSS/JS vanille, 16 fichiers, `_headers`, `_redirects`, sitemap, 404, sans build | **Bonne base technique** pour Cloudflare Pages, mais : marque TENΛ, contient `app.html` + `app.js` (app financière IndexedDB) à exclure, `_redirects` pointe vers `/pages/*.html` alors que l'archive est à plat, sitemap/robots pointent vers `tena-budget.pages.dev` |
| `standalone/` | index.html + app.html autonomes | Prototype, même constat |

## Recommandation
Site **statique sans framework** (HTML sémantique + CSS + un petit JS), dans `website/` du dépôt `kalix-`, en reprenant la structure de l'archive (sans `app.html`/`app.js`). Justification : aucune donnée, aucun formulaire serveur, performance maximale, maintenance minimale, compatible Cloudflare Pages sans build. Si la répétition des en-têtes/pieds devient gênante : générateur statique léger (Eleventy ou Astro) à évaluer, pas Next.js.

## Structure cible
```
website/
  index.html  decouvrir/index.html  fonctionnalites/index.html  confidentialite/index.html
  telechargement/index.html  faq/index.html  mentions-legales/index.html  404.html
  assets/css/kalix.css  assets/js/site.js  assets/img/ (captures réelles WebP/AVIF)  assets/fonts/ (Outfit, Work Sans, auto-hébergées)
  _headers  _redirects  robots.txt  sitemap.xml  favicon.ico  og-image.png
```

## Cloudflare Pages
- Preset : None ; commande de build : vide ; répertoire de sortie : `website`.
- `_headers` : reprendre X-Frame-Options, nosniff, Referrer-Policy, Permissions-Policy ; CSP `default-src 'self'; script-src 'self'; style-src 'self'; img-src 'self' data:; font-src 'self'; connect-src 'none'; frame-ancestors 'none'` (supprimer `unsafe-inline` en sortant les scripts/styles inline) ; `Strict-Transport-Security`.
- `_redirects` : anciennes URLs `tena-budget.pages.dev` → nouvelles pages (301).
- Domaine : non défini, ne rien inventer ; sitemap/robots générés avec l'URL réelle au moment du déploiement.
- Déploiements de prévisualisation par branche ; production uniquement après accord de Loïs.
- Références : https://developers.cloudflare.com/pages/

## Contrôles avant publication
Liens (outil de vérification local), rendu mobile 360/390 px, Lighthouse mesuré (pas promis), validation HTML, contraste, navigation clavier, `prefers-reduced-motion`, sommes SHA-256 des fichiers téléchargeables.

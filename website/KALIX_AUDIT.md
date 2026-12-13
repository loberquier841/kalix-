# KALIX_AUDIT.md — suivi de l'audit du site (léger)

## Contexte découvert (ne pas ré-explorer)
- `kalix-repo/website/` ne contient que le README ("non commencé"). Le site réel le plus récent est `~/Downloads/KALIX_CLOUDFLARE_DEPLOY/` (6 déc. 2026, 118 fichiers, statique sans build, 7 langues fr/en/de/nl/es/pt/it). Autres archives : `KALIX_SITE_COMPLET.zip` (208 f.), `KALIX_site_officiel_multilingue.zip` (174 f.), `KALIX_CLOUDFLARE_DEPLOY.zip`. **À trancher : quelle est la source de vérité ?**
- Aucune modification faite sur le site, le Flutter, ni git. Seul fichier créé : ce suivi.

## Audit n°1 — 2026-12-12 (lecture seule + test local http.server, iframe 390 px)
### Vérifié OK
- 0 lien/ressource cassé (118 fichiers HTML+assets). 0 erreur console. 0 image cassée, 0 bouton sans nom, 0 champ sans label, 0 débordement horizontal à 390 px (7 pages testées).
- CSP `script-src 'self'` compatible : seuls scripts inline = JSON-LD / JSON i18n (non exécutés). Pas de handlers `on*=`.
- Téléchargements : page honnête, aucun faux bouton ("Pas encore disponible"). Aperçu marqué « fictif ». Pas de fausse IA/banque.
- Laboratoire : 76 simulateurs affichés = 76 annoncés, 26 options de catégorie, recherche + favoris présents.
- hreflang présent, `prefers-reduced-motion` présent, lazy-loading absent mais peu d'images.

### Problèmes (page · problème · pourquoi · solution · prio · difficulté · bénéfice)
| # | Prio | Page | Problème | Solution | Diff. |
|---|---|---|---|---|---|
| 1 | P1 | toutes | Pas de `<link rel="canonical">` ni `og:image`/`og:url` (og-kalix.png existe mais non référencé) ; sitemap absent, robots.txt sans `Sitemap:` (« définir SITE_URL au build ») | Fixer l'URL de prod (décision Loïs), générer canonical/og/sitemap par script | Moyenne |
| 2 | P1 | journal, tutoriels, documentation, laboratoire, laboratoire-formules, politique-confidentialite, mentions-legales | Non traduites : 0 version en/de/nl/es/pt/it alors que le sélecteur de langue existe ; l'utilisateur EN retombe sur du FR | Traduire (légal en priorité) ou signaler « FR uniquement » dans le sélecteur | Haute |
| 3 | P2 | 85 fichiers | CSP contient `style-src 'unsafe-inline'` (25 `style=` sur index) | Sortir les styles inline en classes, retirer `unsafe-inline` | Moyenne |
| 4 | P2 | manifest.json | `display: browser` → pas une PWA ; `start_url: index.html` | Garder si voulu, sinon retirer le manifest ou fixer `start_url: /` | Faible |
| 5 | P2 | assets | Pas de polices auto-hébergées (`@font-face` = 0) : vérifier le rendu réel (police système ?) vs identité Outfit/Work Sans prévue | Décider typographie, ajouter woff2 | Moyenne |
| 6 | P2 | assets | JS lourd : `laboratoire-formules.html` 99 Ko, sim/*.js ~240 Ko, og-kalix.png 503 Ko, icon-512 221 Ko ; pas de minification | Minifier, WebP/optimiser PNG, `defer` ciblé | Faible |
| 7 | P3 | `_headers` | Pas de cache long fingerprinté ; CSS/JS `?v=` en cache 7 j ; HSTS sans `includeSubDomains` (volontaire ?) | Ajuster après domaine connu | Faible |
| 8 | P3 | index | Pas de `loading="lazy"` | Ajouter sur images sous le pli | Faible |
| 9 | P4 | — | Recherche globale du site (hors laboratoire) absente | Facultatif ; utile seulement si le contenu grandit | Moyenne |

### Non vérifié (restant)
- Rendu visuel réel (screenshots) desktop/tablette ; contraste ; navigation clavier ; Lighthouse ; validation HTML.
- Fonctionnement chiffré de chaque simulateur (juste de 76) ; page simulateur.html (démo) en interaction.
- Qualité des traductions (de/nl/es/pt/it) ; cohérence des chiffres du site avec `docs/SPECIFICATIONS.md`.
- Écarts entre les 3 archives zip et le dossier DEPLOY.

## Améliorations réalisées (2026-12-12, session 2) — dans `kalix-repo/website/` (non commité)
- Base copiée depuis Downloads/KALIX_CLOUDFLARE_DEPLOY (originaux intacts). Livrable : `~/Downloads/KALIX_SITE_V2.zip` (158 fichiers, prêt pour Cloudflare Pages, sortie = racine du zip, pas de build).
- Nouveau logo prismatique SVG (logo.svg, favicon, en-tête) ; design system `kalix-v2.css` : sombre premium (noir/anthracite/champagne) par défaut + thème clair, mémorisé localement (`theme.js`, sans flash).
- Recherche globale (Ctrl/Cmd+K ou /) : index `assets/search-index.json` (119 entrées, 7 langues), tolérance aux fautes, clavier, 100 % local.
- Barre de progression de lecture, prisme animé dans le hero (respecte reduced-motion), corrections de contraste sombre.
- Téléchargements : feuille de route par plateforme en 7 langues (ordre issu de docs/ROADMAP.md, aucune date, aucun faux bouton).
- 5 nouvelles pages × 7 langues : comptes-transactions, budgets, epargne, statistiques, a-propos (+ bloc « Modules » en pied de page). Statut « en développement » affiché.
- Outils : `_build/build-v2.mjs` (idempotent, `node _build/build-v2.mjs`), `_build/pages.mjs`, `_build/site.config.json` (siteUrl vide → canonical/og/sitemap générés dès qu'on le renseigne).
- Tests : 120 pages, 0 lien cassé après correction (lien labo → simulateur hors FR), 0 débordement 390 px, thème/recherche testés dans le navigateur.

## Source retrouvée (2026-12-12) — important
Le vrai générateur existe : `~/Downloads/KALIX_SITE_COMPLET.zip` → `kalix-site/` (Node sans dépendance, `src/data`, `src/pages`, `src/i18n` 912 segments × 6 langues, `tests/verify.mjs`). Son `dist` = le dossier DEPLOY. Copié dans `kalix-repo/website-src/` ; `npm test` du générateur : 85 pages, 0 erreur. Le plan directeur d'origine (`PLAN_DIRECTEUR_ORIGINAL.md`) vise l'URL `https://kalix-site-presentation.pages.dev` (non confirmée) et 19 pages dont `securite`, `ia`, `banque`, `formules` (déjà présentes). Chaîne : `node website-src/build-all.mjs` → `website/`.

## Audit n°2 — vérification des simulateurs (2026-12-12)
Scripts rejouables : `node _build/verify-sims.mjs` (exécution + valeurs limites) et `_build/verify-sims2.mjs` (indicateurs par défaut).
- 76 simulateurs, 1 064 exécutions (défaut, min, max, zéro de chaque champ numérique) : 0 plantage, 0 NaN/Infini à l'affichage par défaut ; tous ont formules et hypothèses documentées.
- Recalcul indépendant, tous identiques (±1 centime d'arrondi mensuel) : crédit (mensualité 279,65 €, assurance 3,75 €/mois, TAE 5,60 %), épargne composée (35 493,88 €, valeur réelle 26 372,47 €), épargne ponctuelle, inflation (1,5/3/5 % sur 10 ans), impôt progressif (3 250 €), fonds d'urgence, budget mensuel, reste à vivre. Exemples texte du catalogue cohérents avec les résultats.
- Test réel dans le navigateur : `#/credit`, capital 15 000 → 20 000 € met à jour la mensualité (372,86 €) ; 9 graphiques SVG rendus.
- Cas limites (comportement correct, pas des bugs) : « credit » capital 0 ou frais au maximum → avertissement « valeurs non calculables » ; « seuil-rentabilite » avec marge nulle → message explicatif.
- Non couvert : recalcul indépendant des ~65 autres simulateurs (seulement exécutés sans erreur), simulations aléatoires (epargne-incertitude, stress-test) à contrôler statistiquement, barème d'impôt fictif signalé comme tel.

- URL confirmée par Loïs : https://kalix-site-presentation.pages.dev (site.config.json). Canonical, og:url/og:image, sitemap.xml et robots.txt générés ; zip refait (159 fichiers).

## Session 3 — « gros changement » (2026-12-12)
- Page phare `planificateur.html` (FR) : 3 scénarios prudent/central/ambitieux, graphique, tableau, export CSV, impression, lien de partage, sauvegarde locale. Chiffres recoupés (ex. central 650 €/mois, 15 ans, 3 % → 148 613,62 € ; versé 118 000 €).
- Accueil : gemme 3D canvas qui suit le curseur (statique si animations réduites), bande de faits (76 simulateurs, 7 langues, 0 traceur, 100 % local) en 7 langues, appel au Planificateur.
- Planificateur : FR seulement pour l'instant (liens des autres langues → simulateur).

## Session 4 — effets + contenu (2026-12-12)
- Effets (`effects.js`, tous coupés par « réduire les animations ») : intro prisme (accueil, 1×/session, passable), titres mot à mot, poussière dorée réactive à la souris, verre dépoli + reflet qui suit le curseur, boutons magnétiques, transitions de pages (View Transitions, Chromium), gemme 3D liée au défilement. Sons : non faits (non recommandés).
- Correctif simulateurs : les montants affichaient « 35493,88 € » (espace fine U+202F absente de la police) → espace insécable classique (engine.js, chart.js).
- Glossaire financier FR : 115 termes avec filtre instantané (`glossaire.html`).
- Constat : le laboratoire avait déjà curseurs, scénarios, comparaison, sensibilité, exports CSV/JSON/PDF, partage, favoris.

## Session 5 — simulateurs avancés + démo « app » (2026-12-12)
- Nouveaux simulateurs (`cat-pro.js`, source dans website-src) → 78 au total : « Crédit immobilier complet » (apport, frais, assurance, taux d'endettement, durée alternative, remboursement anticipé) et « Probabilité d'atteindre un objectif (Monte-Carlo) » (2 000 trajectoires, choc optionnel, marge d'échantillonnage). Recoupés : mensualité 1 395,63 € = formule indépendante ; Monte-Carlo cohérent avec la trajectoire déterministe (médiane 85 k€, 58 % de chances). 1 139 exécutions limites OK.
- Compteurs « 76 » → « 78 » dans pages, données et 7 dictionnaires de traduction (0 segment non traduit).
- Page Simulateur : démarre seule comme une application, texte réduit (infos repliées), barre de navigation basse sur mobile, transitions d'écran, bandeau « démonstration » lisible en sombre.

## Session 6 — Planificateur et glossaire en 7 langues (2026-12-12)
- Planificateur : page générée dans les 7 langues (textes dans website-src/v2/planner-i18n.mjs, lus par planner.js via un bloc JSON) ; 3 scénarios, graphique, CSV, partage. Testé en allemand et italien (650 €/mois, objectif atteint en 1 an 2 mois).
- Glossaire : 115 termes traduits en en/de/nl/es/pt/it (glossaire-i18n-a/b/c.mjs), tri par langue, filtre instantané.
- Correction : sélecteur de langue des pages générées (liens relatifs corrects depuis les sous-dossiers). 134 pages, 0 lien cassé.
- Traductions rédigées par l'assistant : à faire relire par un locuteur natif avant promotion.

## Session 7 — pages légales en 7 langues (2026-12-12)
- Mentions légales et Politique de confidentialité traduites (en, de, nl, es, pt, it) via src/i18n/<lang>/legal.json ; build strict OK (0 segment non traduit), 146 pages, 0 lien cassé.
- Les champs « [À compléter] » (éditeur, adresse, contact, durée de conservation Cloudflare) restent à fournir par Loïs : ils ne sont pas inventés. À faire relire juridiquement (traductions rédigées par l'assistant, non validées par un juriste).

## Session 8 — laboratoire en 7 langues + animations (2026-12-12)
- Page Laboratoire traduite (src/i18n/<lang>/lab.json) ; noms des 78 simulateurs, 25 catégories et interface traduits à l'exécution (assets/js/lab-i18n.js, généré). Les détails de calcul (paramètres, formules, hypothèses) restent en français, signalés par une ligne. Cartes épurées hors français (nom + catégories).
- Formules (laboratoire-formules) et tutoriels/documentation/journal : toujours en français.
- Animations : cartes en cascade, chiffres qui défilent, courbes qui se tracent, onglets animés (lab-anim.js) ; rideau doré avec logo entre les pages et intro enrichie (transitions.js, effects.css). Tout respecte « réduire les animations ».
- Texte réduit : lead et notes du laboratoire masqués ( ; avertissement éducatif conservé, en petit).

## Session 9 — tutoriels en 7 langues (2026-12-12)
- Tutoriels traduits (src/i18n/<lang>/tuto.json), noms des simulateurs alignés sur le laboratoire ; les libellés de la démonstration (français seulement) restent cités en français. Build strict OK, 158 pages, 0 lien cassé.

## Session 10 — documentation en 7 langues (2026-12-12)
- Page Documentation traduite (src/i18n/<lang>/doc.json). Build strict OK. Restent en français : journal, formules du laboratoire.

## Session 11 — moins de texte (2026-12-12)
- text-lite.js : paragraphes/définitions longs (>150 car.) résumés sur 2 lignes, clic ou Entrée pour déployer (aria-expanded, impression complète). Exclus : pages légales, glossaire, FAQ, aide, formules, journal, simulateur, laboratoire, hero. Testé sur Découvrir (2 paragraphes).

## Session 12 — démo façon application (2026-12-12)
- Démo : raccourcis clavier (1–8 écrans, / recherche, N nouvelle opération, Maj+flèches), bouton flottant « + » sur mobile, balayage entre écrans, ondulation au toucher, chiffres qui défilent, graphiques qui se tracent. Testé : navigation clavier, courbes animées, 0 erreur console.
- Non fait : installation PWA, mode hors ligne.

## Session 13 — application installable (2026-12-12)
- manifest.json (standalone, thème sombre, raccourcis Simulateur/Laboratoire/Planificateur, icônes any+maskable), sw.js (pages : réseau d'abord puis copie locale ; ressources : cache d'abord ; version = site.config), offline.html en 7 langues, pwa.js (enregistrement + bouton « Installer » quand le navigateur le propose), en-têtes _headers pour sw.js. Syntaxe vérifiée ; l'enregistrement du service worker n'a pas pu être testé dans le navigateur intégré (refus du navigateur) : à tester dans Chrome sur le site en ligne (HTTPS).
- Polices : le site n'utilise que des polices système (aucune police externe) → rien à héberger.

## Session 14 — correctif d'affichage (capture de Loïs, site en ligne)
- Symptôme : en-tête affiché tout en bas sous un grand vide étoilé. Cause probable : cache navigateur/Cloudflare (7 jours sur /assets avec le même ?v=) servant une ancienne feuille de style avec de nouveaux scripts. Correctifs : version unique par build sur tous les ?v= et data-v ; styles en ligne de secours (position fixe) sur le canvas, l'intro, le rideau, le bouton +. Vérifié : sans kalix-v2.css, l'en-tête reste à 0 px. Cause non reproduite à l'identique : à confirmer après mise en ligne (vider le cache).

## Session 15 — 2 simulateurs (80 au total) + nom du zip
- Ajoutés : « Retraite : capital nécessaire » (annuité en euros d'aujourd'hui, versement nécessaire, capital par âge) et « Indépendance financière (règle des 4 %) ». Recoupé à la main (capital visé 292 921 € = formule d'annuité ; versement nécessaire cohérent avec le manque). 1 188 exécutions limites OK. Compteurs 78→80 dans pages et 7 langues ; noms traduits.
- Livrable renommé : ~/Downloads/KALIX_SITE_FINAL.zip (l'ancien KALIX_SITE_V2.zip est conservé, non supprimé).

## Session 16 — effets « wow »
- wow.js + CSS : lueur qui suit le curseur, apparitions au défilement (flou→net, décalées), tilt 3D du tableau de bord + parallaxe des pastilles, barres qui se remplissent, aurore animée, bordures lumineuses tournantes, balayage sur boutons, soulignement des titres, en-tête en verre au défilement, pastilles flottantes en verre sombre. Vérifié dans le navigateur intégré (accueil, 67 éléments animés). Non testé : mobile, autres pages, Safari.

## Session 17 — mission « KALIX Web »
- Étude (pas de code d'app) : docs/WEB_APP_STUDY.md (parité, architectures, feuille de route, 5 décisions à valider). Décisions ouvertes DEC-030 à 032 ajoutées. app-core.js (moteur démo JS) conservé, non branché.

## Restant à faire
- Pages FR seulement : journal, tutoriels, documentation, laboratoire(-formules), légal ; pages Sécurité, Guides, Glossaire, Actualités dédiées.
- Polices auto-hébergées (Outfit/Work Sans), minification/optimisation d'images, `unsafe-inline` à retirer de la CSP.
- Recalculer indépendamment les simulateurs non encore recoupés ; export CSV/PDF, favoris locaux ; Lighthouse ; relecture native des traductions.
- Contraste de l'aperçu « tableau de bord » du hero (reste clair) à harmoniser.

## Session 18 — correctif de build (polonais) + livraison ZIP (2026-12-13)
- `node website-src/build-all.mjs` plantait après l'ajout du polonais (8e langue, session du même jour) : `v2/build-v2.mjs:138` lisait `GU[lang].title` sans repli vers le français. Corrigé (`(GU[lang]||GU.fr).title`), voir CHANGELOG.md.
- Rebuild complet : 187 pages, 80 simulateurs/1188 exécutions limites sans plantage. Site livré en ZIP à la demande de Loïs ; rien commité ni publié.
- Pas de nouveau contenu : les demandes « moins de texte » et « plus d'animations » étaient déjà couvertes (text-lite.js, wow.js/effects.js, sessions 11 et 16-18 ci-dessus). Points encore ouverts : voir « Restant à faire ».

## Prochaines priorités
1. Décision : dossier source du site + URL de production.
2. P1 #1 (SEO) puis #2 (pages non traduites).
3. Audit n°2 : visuel/accessibilité/clavier + exactitude des calculs du laboratoire.

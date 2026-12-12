# Site officiel KALIX

Site de présentation statique de KALIX (application financière locale-first, privée, développée avec Flutter/Dart).
Le site est généré par un script Node sans dépendance : `build.mjs`.

> Marque publique : **KALIX uniquement**. Aucune autre dénomination n'apparaît dans le site publié (vérifié par `tests/verify.mjs`).

## Prérequis

- Node.js 18 ou plus (testé avec Node 22).
- Aucun `npm install` : il n'y a aucune dépendance.

## Commandes

| Commande | Effet |
| --- | --- |
| `npm run build` | Génère le site dans `dist/` |
| `npm test` | Génère puis vérifie `dist/` (liens, ancres, marque, ids, images, boutons, CSP) |
| `I18N_STRICT=1 node build.mjs` | Idem, mais échoue si un segment n'est pas traduit dans une langue |
| `npm run serve` | Sert `dist/` sur http://localhost:8765 (`PORT=…` pour changer) |

## Déploiement sur Cloudflare Pages

1. Créer un projet Pages relié au dépôt (ou envoyer le dossier `dist/` en dépôt direct).
2. Commande de build : `node build.mjs` — dossier de sortie : `dist`.
3. Variable d'environnement **`SITE_URL`** (ex. `https://kalix.example`), sans slash final.
   Tant qu'elle n'est pas définie, le site n'émet ni balise canonical, ni `sitemap.xml`, ni URL absolue d'aperçu social : c'est volontaire, l'adresse finale n'étant pas connue.
4. `dist/_headers` (CSP stricte : `script-src 'self'`, aucun script inline) et `dist/_redirects` (anciennes URL) sont pris en compte automatiquement par Cloudflare Pages.

## Où modifier quoi

Tout ce qui change dans le temps est centralisé dans `src/data/` ; les pages lisent ces fichiers, rien n'est recopié à la main.

| Fichier | Contenu |
| --- | --- |
| `src/data/site.mjs` | Nom, description, date de mise à jour, **statuts** (libellés et sens), liste des pages, menu, pied de page, redirections |
| `src/data/platforms.mjs` | Les 7 catégories d'appareils : statut, exigences, particularités, **téléchargement** |
| `src/data/features.mjs` | Fonctionnalités de l'application (statut par fiche) et outils du site |
| `src/data/faq.mjs` | Questions fréquentes |
| `src/data/help.mjs` | Catégories et articles du centre d'aide |
| `src/pages/*.html` | Contenu rédactionnel de chaque page (jetons `{{…}}` résolus à la génération) |
| `src/assets/css/kalix.css` | Système de design (couleurs, espacements, composants) |

### Changer un statut

Les statuts possibles sont `available`, `dev`, `prep`, `planned`, `na`. Modifier la valeur dans `platforms.mjs` ou `features.mjs` met à jour partout (cartes, tableaux, accueil, téléchargements). **Ne passer un statut à `available` que lorsque la chose existe réellement.**

### Ajouter un vrai téléchargement

1. Placer le fichier dans `src/downloads/` (dossier à créer ; il est copié tel quel dans `dist/downloads/`).
2. Dans `platforms.mjs`, ajouter à la plateforme : `download: { url: 'downloads/<fichier>', version: '…', size: '…', date: '…', sha256: '…' }`, puis passer son statut à `available`.
3. Le build échoue si un téléchargement est annoncé sans fichier correspondant. Tant qu'aucun `download` n'est renseigné, la page affiche un bouton désactivé « Pas encore disponible » : aucun faux bouton de téléchargement.

## Langues

Le site existe en 7 langues : français (source, à la racine) puis `/en/ /de/ /nl/ /es/ /pt/ /it/`.

- Le français reste le texte de référence. Les autres langues sont produites **après** la génération, par correspondance de segments de texte (`src/i18n/segment.mjs`) : aucune page n'est dupliquée.
- 11 pages sont traduites : accueil, découvrir, fonctionnalités, IA, banque, confidentialité et sécurité, compatibilité, téléchargements, FAQ, aide, simulateur (page de lancement). Le simulateur lui-même, le laboratoire, les formules, la documentation, les tutoriels, le journal et les pages juridiques restent **en français uniquement** ; le sélecteur de langue et les liens y renvoient automatiquement.
- Dictionnaires : `src/i18n/<langue>/dictionnaire.json` (clé = texte français exact, valeur = traduction) et `src/i18n/_shared.json` (noms propres identiques dans toutes les langues). Les textes affichés par les scripts passent par `KT('texte français')`.
- Modifier une traduction : éditer la valeur dans `src/i18n/<langue>/dictionnaire.json`, puis `node build.mjs`.
- Modifier un texte français : la clé change. Le build signale alors les segments sans traduction (français conservé en attendant) ; ajouter la nouvelle clé dans les 6 dictionnaires. `I18N_STRICT=1` fait échouer le build tant qu'il en reste.
- Les lots de travail `src/i18n/work/*.json` (lignes `[indice, en, de, nl, es, pt, it]`, `=` = identique au français) et `scripts/i18n-split.mjs` servent à régénérer les dictionnaires depuis `src/i18n/catalog.json`. `I18N_CATALOG=1 node build.mjs` régénère ce catalogue : à ne faire que si le français change, car les indices des lots y renvoient.
- Tutoiement/vouvoiement : DE « Sie », NL « u », ES « tú », PT 3e personne polie, IT « tu ». Les nombres gardent la notation française (« 2 450 € »).
- Les traductions ont été rédigées par Claude, **sans relecture par des locuteurs natifs** : à faire relire avant publication.
- Avec `SITE_URL` défini, le build ajoute `hreflang`, `canonical` et un `sitemap.xml` multilingue.

## Logo et visuels conceptuels

Le logo (un « K » avec un point d'accent) et les écrans présentés dans la section « Concept d'interface » de l'accueil sont **conceptuels** : ils illustrent l'expérience visée, utilisent des données fictives et sont signalés comme tels. Ils ne représentent pas une application publiée.

## Ce que le site ne contient volontairement pas

- Aucune banque réelle ni logo bancaire, aucune fausse connexion bancaire.
- Aucun faux téléchargement, aucune date de sortie, aucun avis ni chiffre d'usage inventé.
- Les écrans du simulateur et du laboratoire utilisent uniquement des **données fictives**, signalées comme telles ; elles restent dans le navigateur (clé `kalix_demo_v1`).
- Les pages « IA KALIX » et « Banque KALIX » décrivent des fonctions **en développement ou prévues** ; l'échange d'exemple de l'IA est une démonstration écrite à l'avance.

## À valider par l'éditeur avant publication

- Les **statuts** de chaque plateforme et fonctionnalité (`src/data/platforms.mjs`, `features.mjs`).
- Les champs **`[À compléter]`** des mentions légales et de la politique de confidentialité (identité de l'éditeur, contact, etc.).
- Le **logo** conceptuel, les écrans d'illustration et l'image de partage `og-kalix.png`.
- Les **traductions** (relecture par des locuteurs natifs).
- L'adresse définitive (`SITE_URL`).

## Accessibilité et performance

- Navigation clavier, `aria-current`, onglets et menus conformes, lien d'évitement, `prefers-reduced-motion` respecté.
- Statuts jamais exprimés par la seule couleur (libellé textuel systématique).
- Polices système (aucune requête externe), CSS/JS sans framework, scripts chargés à la demande (graphiques et démo uniquement sur le simulateur).

# Plan Directeur Définitif — Portail Officiel KALIX

**Version :** 1.0 (alignée sur le Cahier des Charges V4.0 et l'audit du LOT H)  
**URL cible :** `https://kalix-site-presentation.pages.dev`  
**Hébergement :** Cloudflare Pages (statique, zéro dépendance runtime)

---

## 1. Architecture cible & Technologies recommandées
- **Générateur statique :** Conservation du moteur Node.js sans dépendance (`build.mjs`), rapide, auditable et 100 % compatible Cloudflare Pages.
- **Données centralisées (`src/data/`) :** Séparation stricte entre données (`site.mjs`, `platforms.mjs`, `features.mjs`, `faq.mjs`, `help.mjs`, `icons.mjs`) et gabarits (`src/pages/*.html`), permettant d'injecter ultérieurement les vrais téléchargements, captures et versions sans refonte.
- **Multilinguisme intégral (7 langues) :** `fr` (racine), `en`, `de`, `nl`, `es`, `pt`, `it` via `src/i18n/<lang>/dictionnaire.json` et vérification stricte `I18N_STRICT=1`. Extension prévue aux 7 pages secondaires actuellement en français uniquement.
- **Sécurité :** CSP stricte (`script-src 'self'`, aucun script inline), stockage 100 % local (`localStorage`), aucun compte ni traceur publicitaire.

---

## 2. Arborescence complète des pages (19 pages + évolutions)
- **Découvrir :** `index.html` (accueil immersif), `decouvrir.html`, `fonctionnalites.html`, `securite.html`, `compatibilite.html`, `telechargement.html`
- **Explorer le logiciel :** `ia.html` (*IA KALIX — analyse locale*), `banque.html` (*Banque KALIX — préparation*)
- **Démonstration & Outils :** `simulateur.html`, `laboratoire.html`, `formules.html`
- **Ressources & Actualités :** `documentation.html`, `tutoriels.html`, `aide.html`, `faq.html`, `journal.html`
- **Légal & Système :** `mentions.html`, `confidentialite.html`, `notfound.html` (404)

---

## 3. Système graphique (Design System) & Composants communs
- **Palette :** Noir profond / anthracite, blanc cassé / gris clair, gris métallique, or/champagne discret en accent.
- **Typographie :** `Outfit` (titres), `Work Sans` (corps), `Fira Code` (données techniques), chiffres tabulaires pour les montants.
- **Matière & Motion :** Verre dépoli (`backdrop-filter` avec repli), reflets métalliques, halo curseur desktop, tilt 3D, parallaxe, `IntersectionObserver` pour `.reveal`, respect strict de `prefers-reduced-motion` et `body.motion-off`.
- **Composants :** Boutons, cartes, badges de statut, modales, onglets, accordéons FAQ, tableaux, graphiques SVG/Canvas, notifications toast.

---

## 4. Plan de développement par phases et dépendances
1. **Phase 1 — Lot I (Direction artistique & Design System)** : Enrichissement de `kalix.css` (verre dépoli, reflets, profondeur, tokens). *Dépendance : aucune.*
2. **Phase 2 — Lot J (Accueil immersif)** : Séquence d'intro prisme KALIX, hero cinématique, sections modulaires. *Dépend de : Lot I.*
3. **Phase 3 — Lot K & P (Navigation, Recherche globale & Préférences)** : Recherche instantanée multilingue, commande rapide clavier, panneau de préférences locales (thème, intensité animations). *Dépend de : Lot I.*
4. **Phase 4 — Lot L, M & N (Présentation, Démo & Simulateurs)** : Enrichissement des fiches, visite guidée, extension du laboratoire d'outils. *Dépend de : Lot I.*
5. **Phase 5 — Lot O, Q & Multilinguisme intégral** : Documentation, tutoriels, journal/roadmap, traduction des 7 pages secondaires dans les 6 langues. *Dépend de : Lots J–N.*
6. **Phase 6 — Lot R & S (Performance, Accessibilité, SEO & Livraison)** : Audit WCAG 2.2 AA, `npm test`, `I18N_STRICT=1`, archive Cloudflare finale.

---

## 5. Critères de validation
- `I18N_STRICT=1 node build.mjs` : 0 segment non traduit.
- `SITE_URL=https://kalix-site-presentation.pages.dev npm test` : 0 erreur (liens, ancres, marque, images, boutons, CSP).
- Responsive vérifié (360 px à 1440 px), `prefers-reduced-motion` fonctionnel, aucune promesse de fonctionnalité non disponible.

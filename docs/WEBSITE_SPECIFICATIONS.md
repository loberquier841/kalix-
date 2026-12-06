# Site KALIX — spécifications de contenu

Le site présente KALIX et distribue les versions réellement publiées. Ce n'est **pas** une application financière Web. Langue : français.

## Pages
| Page | URL proposée | Contenu clé |
|---|---|---|
| Accueil | `/` | Navigation (Accueil, Découvrir, Fonctionnalités, Confidentialité, Téléchargement, FAQ), hero « Vos finances. Votre organisation. Votre contrôle. », captures **réelles**, avantages, modules, confidentialité, compatibilité, appel à l'action, pied de page |
| Découvrir | `/decouvrir/` | Vision, philosophie, local-first, modularité, autonomie |
| Fonctionnalités | `/fonctionnalites/` | Une carte par espace : présentation, utilité, fonctionnement, capture, statut (Disponible / En développement / Prévu / En préparation) |
| Confidentialité et sécurité | `/confidentialite/` | Stockage local, chiffrement **réellement implémenté** (champs AES-GCM, clé dans le trousseau), limites (fichier SQLite non chiffré à ce jour), sauvegardes, IA locale, services distants optionnels |
| Téléchargement | `/telechargement/` | Uniquement les versions publiées : version, date, compatibilité, taille, SHA-256, instructions, notes ; sinon statut « non disponible » |
| FAQ | `/faq/` | 14 questions du brief, réponses alignées sur KNOWN_ISSUES/SECURITY |
| Mentions légales / Confidentialité | `/mentions-legales/` | Contenu fourni par Loïs ; aucune entité, adresse ou SIREN inventés |
| Contact | à décider | Pas d'adresse inventée ; option sans backend (lien GitHub Issues) |
| 404 | `/404.html` | |

## Statuts à afficher aujourd'hui (à mettre à jour avant publication)
| Espace | Statut honnête |
|---|---|
| Comptes, transactions, budgets, épargne, statistiques, import CSV | En développement (application en stabilisation) |
| Documents | En développement |
| Organisation | Prévu |
| IA KALIX (analyse locale) | En préparation |
| Banque KALIX | En préparation |
| Synchronisation | Prévu |
| Android, macOS | Pas encore de version publique KALIX |
| iOS, Windows, Linux | Prévu |

## Interdits
Page Tarifs, prix, témoignages, statistiques d'usage, partenaires, réseaux sociaux, liens de téléchargement fictifs, captures retouchées, formulations « 100 % sécurisé », « compatible avec toutes les banques », « IA révolutionnaire », « synchronisation instantanée ».

## Classement des 28 routes de l'ancien `apps/web`
| Catégorie | Routes |
|---|---|
| Site de présentation (contenu réutilisable après réécriture KALIX) | `/` (page.tsx), `produit`, `faq`, `securite`, `compatibilite`, `download`, `mentions-legales`, `politique-confidentialite`, `contact`, `not-found`, `robots`, `sitemap` |
| Ancienne application financière Web — **ne pas publier** | `dashboard`, `transactions`, `budgets`, `categories`, `objectifs`, `recurrentes`, `import`, `exports`, `historique`, `sauvegardes`, `simulations`, `banking`, `assistant`, `audit`, `onboarding`, `famille`, `(auth)/login`, `api/auth`, `beta` |
| Obsolète / interdit par le brief | `tarifs` |
| Technique | `api/health`, `middleware.ts`, `auth.ts` (inutiles pour un site statique) |
Composants potentiellement réutilisables : `SiteNav`, `SiteFooter`, `ResponsiveNav` (styles à refaire).

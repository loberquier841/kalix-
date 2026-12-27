# Registre des décisions KALIX

Format : `DEC-NNN | date | statut | titre`. Statuts : **ACTIVE**, **REMPLACÉE** (par DEC-x), **OUVERTE** (à trancher par Loïs).
Une décision remplacée n'est jamais effacée. Les décisions DEC-001 à DEC-012 du 2026-11-21 sont archivées dans `docs/history/monorepo-docs/intelligence/DECISIONS.md` ; leur statut actuel est repris ci-dessous.

## Décisions actives

### DEC-013 | 2026-12-06 | ACTIVE | Référence produit
Le brief maître du 2026-12-06 (résumé dans SPECIFICATIONS.md et WEBSITE_SPECIFICATIONS.md) remplace les briefs antérieurs (`BRIEF_PRODUIT_REFERENCE.md`, offres Free/Plus/Pro/Premium, app Web personnelle).

### DEC-014 | 2026-12-06 | ACTIVE | Nom et identité
Nom public unique « KALIX », sans suffixe. TENΛ AI reste un projet distinct. Logo : prisme géométrique, `app/assets/kalix_icon.png` (1024×1024). Les identifiants techniques hérités (`tena1:`, `tena_pin`, classes `Tena*`) sont conservés tant qu'aucune migration de données n'est écrite. *(Reprend DEC-001.)*

### DEC-015 | 2026-12-06 | ACTIVE | Pile et plateformes
Flutter/Dart pour toutes les plateformes. Priorités : Android, macOS, iOS, Windows, Linux. Electron, Capacitor et l'app Web Next.js sont abandonnés. *(Remplace DEC-003.)*

### DEC-016 | 2026-12-06 | ACTIVE | Données et chiffrement
SQLite local, schéma versionné (v15), montants en centimes entiers. Chiffrement AES-256-GCM par champ avec clé dans Keychain/Keystore ; SQLCipher souhaité, à étudier (phase Sécurité). Pas de repli de clé en clair. *(Ajuste DEC-004 : la dérivation depuis une phrase secrète n'est utilisée que pour les sauvegardes portables.)*

### DEC-017 | 2026-12-06 | ACTIVE | Logique métier
La logique Dart de `app/` est la source de vérité. Les fixtures de parité issues de l'ancien Core TypeScript sont conservées dans `app/test/fixtures/`. *(Remplace DEC-005.)*

### DEC-018 | 2026-12-06 | ACTIVE | Banque
Libellé « Banque KALIX (préparation) ». Import manuel CSV/XLSX/OFX/CAMT prioritaire. Aucun fournisseur annoncé sans intégration réelle ; le registre refuse Powens et Enable Banking (`UnsupportedError`). Fournisseurs étudiés : Powens, Enable Banking, GoCardless. *(Reprend DEC-006.)*

### DEC-019 | 2026-12-06 | ACTIVE | IA
Libellé « IA KALIX (analyse locale) ». Moteur déterministe (`ai_tools.dart`) = source de vérité. LLM local envisagé : Qwen 2.5 0.5B ; runtime à confirmer par mesures (voir DEC-024). IA distante (Gemini) uniquement avec consentement explicite et clé utilisateur.

### DEC-020 | 2026-12-06 | ACTIVE | Site Internet
Site statique de présentation et de téléchargement, hébergé sur Cloudflare Pages, dans `website/`. Pas d'application financière Web, pas de page Tarifs, pas de prix, pas de domaine inventé. *(Remplace DEC-009.)*

### DEC-021 | 2026-12-06 | ACTIVE | Synchronisation
Wi-Fi local Mac ↔ Android, sans serveur central, appairage temporaire à usage unique. Développée seulement après validation du stockage sécurisé.

### DEC-022 | 2026-12-06 | ACTIVE | Compte utilisateur
Aucun compte central obligatoire ; PIN et biométrie locaux. *(Remplace DEC-007 : le lien e-mail / code n'est plus une exigence.)*

### DEC-023 | 2026-12-06 | ACTIVE | Dépôt et mémoire
`github.com/loberquier841/kalix-` est la mémoire permanente (structure `app/`, `connector/`, `installer/`, `website/`, `docs/`). Nouveau dépôt sans l'historique `tena-budget` (fichier de 491 Mo, monorepo abandonné) ; l'historique reste dans `loberquier841/tena-budget`. *(Remplace DEC-012 : `docs/intelligence/` et AGENTS.md / KILO / ANTIGRAVITY sont historiques.)*

### DEC-028 | 2026-12-06 | ACTIVE | Visibilité du dépôt
Le dépôt `loberquier841/kalix-` est **public**, par choix explicite de Loïs. Conséquence : `SECURITY.md` (faiblesses connues) et les chemins locaux de la documentation sont lisibles par tous ; aucun secret ne doit jamais y entrer.

### DEC-035 | 2026-12-13 | SUPERSEDED (voir DEC-037) | Fournisseur bancaire de référence : Powens
Décidé par Loïs : **Powens** (ex-Budget Insight) devient le fournisseur de données bancaires de référence pour KALIX (AIS, lecture seule), au lieu de GoCardless. Raison donnée : plus gros acteur français, meilleure couverture bancaire, programme Launchpad pour les startups. *(Révise DEC-018, qui ne citait Powens que comme fournisseur étudié mais refusé explicitement — `UnsupportedError` dans `bank_provider_registry.dart`.)*

Conséquences :
- Un connecteur Powens réel existe désormais dans `connector/` (`lib/powens_client.dart`, `lib/powens_normalizer.dart`, `bin/server_powens.dart`), bâti sur la documentation officielle (docs.powens.com) lue le 2026-12-13 — endpoints `/auth/init`, `/auth/token/code`, la webview `webview.powens.com/{lang}/connect`, `/users/{id}/connections`, `/users/{id}/accounts`, `/users/{id}/accounts/{id}/transactions`. Testé (35 tests, mocks HTTP) ; **jamais essayé avec un vrai compte Powens**.
- GoCardless reste dans le code (`connector/bin/server.dart`) : rien n'est supprimé. Le choix du fournisseur actif se fait en choisissant quel connecteur Loïs héberge (`server.dart` ou `server_powens.dart`), configuré côté app via `bank_provider_registry.dart`/l'URL du connecteur — aucun changement côté app Flutter n'est nécessaire, le protocole HTTP exposé par les deux connecteurs est identique.
- `PowensBankProvider` (`app/lib/services/banking/powens_bank_provider.dart`) et `bank_provider_registry.dart` doivent être mis à jour pour ne plus lever `UnsupportedError` sur Powens (reste à faire, voir `docs/KNOWN_ISSUES.md`).
- Accès production : nécessite que Loïs crée un compte développeur sur le portail Powens (console Powens), obtienne `client_id`/`client_secret` d'application, et demande l'accès production via le programme Launchpad en expliquant le projet. **Non gratuit en production** (tarif sur demande, selon le nombre de comptes connectés actifs) ; le sandbox de développement est gratuit. Claude ne demandera, ne recevra et ne saisira jamais ces identifiants lui-même.

### DEC-037 | 2026-12-14 | ACTIVE | Fournisseur bancaire de référence : Bridge (remplace Powens, DEC-035)
Décidé par Loïs : **Bridge** (bridgeapi.io, par Bankin'/Perspecteev) devient le fournisseur de données bancaires de référence, à la place de Powens. Raison : l'inscription développeur Powens (console.powens.com/auth/register) n'a jamais abouti — erreur serveur générique répétée sur deux navigateurs différents, tout au long de la session. Loïs a entre-temps créé un compte Bridge (en pensant initialement s'inscrire à Powens) et obtenu un sandbox fonctionnel ; décision de basculer plutôt que continuer à attendre Powens.

Conséquences :
- Connecteur Bridge réel dans `connector/` (`lib/bridge_client.dart`, `lib/bridge_normalizer.dart`, `bin/server_bridge.dart`), bâti sur la documentation officielle (docs.bridgeapi.io) lue le 2026-12-14 — endpoints `POST /v3/aggregation/users`, `POST /v3/aggregation/authorization/token`, `POST /v3/aggregation/connect-sessions`, `GET /v3/aggregation/accounts`, `GET /v3/aggregation/transactions`. Testé (mocks HTTP) **et testé réellement** avec le sandbox Bridge de Loïs (Demo Bank) : 6 comptes et 182 transactions lus avec succès le 2026-12-14 — première connexion bancaire réelle jamais réussie dans ce projet, tous fournisseurs confondus.
- `BridgeBankProvider` (`app/lib/services/banking/bridge_bank_provider.dart`) et `bank_provider_registry.dart` mis à jour (`BankProviderId.bridge`), testés.
- Powens et GoCardless restent dans le code (rien n'est supprimé) : le choix du fournisseur actif se fait en choisissant quel connecteur Loïs héberge, configuré côté app via l'URL du connecteur.
- Bridge sépare ses applications par capacité (« Paiements » vs « Agrégation ») : seule **Agrégation** est utile à KALIX (lecture de comptes/transactions, pas d'initiation de paiement — « les gens ne paient pas, c'est juste pour lire leur banque »). Une première appli sandbox créée en « Paiements » renvoyait 403 Forbidden sur les appels d'agrégation ; une seconde appli en « Agrégation » a fonctionné.
- Accès production : nécessite une appli Bridge de production équivalente (processus à refaire avec Bridge le moment venu). Claude ne demandera, ne recevra et ne saisira jamais les identifiants de production lui-même ; les identifiants sandbox donnés par Loïs en session n'ont jamais été écrits dans un fichier du dépôt ni affichés en clair dans les réponses.

### DEC-038 | 2026-12-15 | ACTIVE | Site : assistant IA embarqué, optionnel (étend DEC-036)
Décidé par Loïs, après qu'il a constaté que l'assistant par mots-clés (DEC-036) ne peut répondre qu'aux questions dont le contenu existe déjà sur le site (« il doit savoir répondre à tout type de question »). Claude a exposé 3 options (recherche élargie sans IA / IA embarquée dans le navigateur / IA externe par API) en expliquant le compromis de chacune ; Loïs a choisi l'IA embarquée dans le navigateur, gratuite, avec l'exigence explicite que ça ne ralentisse pas le site.

Décision : un petit modèle d'IA (`SmolLM2-360M-Instruct`, quantifié, ~230 Mo) tourne **entièrement dans le navigateur du visiteur** via WebLLM (bibliothèque open-source MLC-AI), **jamais chargé automatiquement** — seulement si le visiteur clique explicitement sur « Essayer la recherche intelligente (bêta) » (navigateurs compatibles WebGPU uniquement ; tous les autres gardent la recherche par mots-clés, inchangée). Tant que personne ne clique, le chargement et la vitesse du site restent identiques à avant. Ce que le visiteur tape n'est jamais envoyé à un serveur ; seuls le code de la bibliothèque et les poids du modèle (fichiers publics, génériques, non personnels) sont téléchargés depuis un CDN externe (`esm.run`/`cdn.jsdelivr.net`, poids sur Hugging Face) — **nuance apportée au principe « 0 dépendance externe » de DEC-036** : il n'est plus vrai pour cette fonctionnalité optionnelle précise, qui a donc sa propre entrée CSP (`src/cloudflare/_headers`).

Garde-fous appliqués pour rester honnête (CLAUDE.md) : le modèle ne répond qu'à partir du contenu réel du site (les 1 à 2 meilleurs résultats de la recherche par mots-clés existante lui sont fournis comme contexte, avec consigne explicite de dire qu'il ne sait pas plutôt que d'inventer une fonctionnalité KALIX qui n'existe pas) ; chaque réponse IA est étiquetée « IA (bêta) — vérifiez les informations importantes » et garde le lien vers la page source ; un délai limite de 20 s bascule automatiquement sur la recherche classique si la génération ne répond pas (bug trouvé et corrigé en testant en direct : une question hors sujet pouvait rester bloquée indéfiniment sans ce filet).

**Limite constatée en testant en direct (2026-12-15)**, à communiquer honnêtement, pas comme un défaut caché : un modèle aussi petit (360 millions de paramètres) produit parfois une réponse grammaticalement maladroite, et peut mettre 10 à 20 s à répondre à une question hors contexte — d'où le badge d'avertissement et le délai limite plutôt qu'une promesse de fiabilité totale. Voir `docs/KNOWN_ISSUES.md` et `docs/TESTING.md` (2026-12-15) pour le détail des tests réellement exécutés.

**Addendum du 2026-12-16 (par téléphone)** : Loïs a jugé le petit modèle (SmolLM2-360M) « éclaté » après avoir vu une réponse entièrement en anglais sur la page française. Claude a proposé deux options (modèle local plus gros, qui reste privé mais se télécharge plus longtemps, vs IA externe par API, meilleure mais qui envoie les questions à un serveur tiers et demande un serveur payant) ; Loïs a choisi le modèle local plus gros. Décision : remplacement de `SmolLM2-360M-Instruct` par `Llama-3.2-3B-Instruct-q4f16_1-MLC` (≈ 1,9 Go, toujours 100 % dans le navigateur, rien envoyé). Testé en direct sur le site réel avant de documenter : chargement réussi en 36 s, réponse en français correcte, ancrée dans le contexte, honnête sur ses limites — nette amélioration par rapport à l'ancien modèle sur la même question qui avait échoué. Compromis assumé : téléchargement nettement plus lourd (1,9 Go au lieu de 230 Mo), annoncé clairement dans le texte du bouton. Le filet de sécurité « mauvaise langue → recherche classique » (voir plus bas) reste actif par prudence, même si ce modèle est bien plus fiable.

**Addendum du 2026-12-15 (même jour)** : Loïs a demandé que l'IA marche « aussi pour Firefox », qui ne supporte pas WebGPU. Claude a expliqué le compromis (sans WebGPU, l'IA ne peut tourner que sur le processeur — beaucoup plus lent, 30 s à plus d'une minute par réponse, et qui sollicite fortement l'appareil pendant ce temps) ; Loïs a choisi d'ajouter ce mode lent malgré le compromis. Ajouté : un second moteur (`Xenova/LaMini-Flan-T5-77M` via la bibliothèque `@huggingface/transformers`, en secours uniquement quand `navigator.gpu` est absent), avec le même principe de confidentialité et le même ancrage au contenu réel du site. **Limite trouvée en testant en direct avant de livrer** : ce petit modèle ignore mal la consigne de langue et répond en anglais même sur une question posée en français — inutilisable tel quel pour 8 des 9 langues du site. Décision prise par Claude (argumentée, pas silencieuse) : le mode lent n'est proposé que sur la page anglaise (`en/`) ; sur les 8 autres langues, en l'absence de WebGPU, l'assistant garde la recherche par mots-clés sans IA, plutôt que d'afficher une « IA » qui répondrait dans la mauvaise langue.

### DEC-036 | 2026-12-13 | ACTIVE | Site : moins de pages, menu réduit à l'essentiel
Décidé par Loïs (« les pages ça sert à rien », « moins de texte et page inutile ») : priorité donnée à un site plus court plutôt qu'à l'exhaustivité. Compromis retenu par Claude (argumenté, car Banque KALIX et IA KALIX sont des statuts produit validés par CLAUDE.md, pas du remplissage à supprimer) : les concepts validés ne sont jamais supprimés, seulement raccourcis et sortis du menu principal ; seules les pages réellement redondantes (doublons de contenu) sont supprimées. Voir `CHANGELOG.md` du 2026-12-13 pour le détail technique.

Conséquences :
- Menu principal : Découvrir, Compatibilité, FAQ uniquement (+ accueil via le logo). Toutes les autres pages restent publiées et reliées (pied de page, liens internes) — rien n'est retiré du site, seulement de la barre de navigation du haut.
- Pages supprimées (doublons réels uniquement) : les 4 pages « modules » (budgets, comptes-transactions, epargne, statistiques — doublons de `fonctionnalites.html`) et la page « documentation » (simple table de liens, fusionnée dans `aide.html`). Redirections 301 en place pour toutes.
- **Assistant FAQ intégré à la page FAQ (fait le 2026-12-13)** : l'assistant (recherche locale par mots-clés, toujours sans IA) est intégré directement dans `faq.html` (plus seulement une bulle flottante sur les autres pages).
- **Relais email anonyme via Web3Forms : testé puis abandonné sur décision de Loïs (même jour)**. Avait été implémenté (formulaire de message libre affiché quand aucune réponse FAQ n'est trouvée, relayé par email sans exposer l'adresse de Loïs), puis retiré à sa demande explicite (« on enlève cette idée ») avant toute mise en production — aucune clé n'a jamais été configurée, aucun message n'a donc jamais pu être réellement envoyé. Code et exception CSP (`connect-src ... https://api.web3forms.com`) entièrement retirés. Le principe « 0 dépendance externe » reste donc intact.
- **FAQ masquée, renommée « Assistant KALIX »** : sur demande de Loïs (« plus de FAQ visible sur le site, tout est dans le chatbot »), la liste complète de questions/réponses n'est plus affichée sur `faq.html` — seul l'assistant de recherche y reste. Le libellé « FAQ » est remplacé par « Assistant KALIX » partout (menu, titres, 7 langues) sur sa demande explicite.
- **Vraie IA externe pour l'assistant : refusée, confirmée gratuite/locale (2026-12-13)**. Loïs a redemandé plusieurs fois un assistant qui « connaisse tout, même hors KALIX » — cela suppose un modèle d'IA externe payant. Question posée explicitement par Claude (compte à créer chez un fournisseur, clé API, facturation récurrente à sa charge, retrait du badge « pas d'IA, rien n'est envoyé ») ; réponse de Loïs : « comme tu veux tant que c'est gratuit ». **Décision : pas d'IA externe.** L'assistant reste une recherche locale par mots-clés (élargie à tout le site, avec repli « meilleure estimation » quand la correspondance est faible) — gratuite, privée, cohérente avec l'identité du site. Si Loïs accepte un jour explicitement le coût et la dépendance externe d'une vraie IA, cette décision sera révisée ici, pas changée silencieusement dans le code.
  - **Reposée et confirmée une seconde fois le même jour** : Loïs a redemandé « une vraie IA assez intelligente pour qu'elle réponde bien ». Claude a reposé le choix concrètement : IA locale gratuite (lourde, lente surtout sur mobile — contraire à la priorité mobile déjà demandée par Loïs) vs IA externe payante (compte/facturation à sa charge). Réponse : « gratuit, tu te débrouilles, c'est juste pour être assez bien ». Décision inchangée : recherche locale, renforcée par une table de synonymes courants (pas une vraie compréhension du langage) plutôt qu'un modèle d'IA, pour rester gratuite et légère sur mobile.
  - **9ᵉ langue ajoutée : russe (2026-12-13)**, sur demande de Loïs d'élargir à « toutes les langues les plus utiles ». Traduction complète (929+ chaînes), `ru` ajouté à `LANGS` dans `build.mjs`. À cette occasion, un bug réel a été trouvé et corrigé : l'assistant local ne répondait jamais en russe ni en polonais (regex de découpage en mots limitée aux lettres latines) — voir `docs/KNOWN_ISSUES.md` et `CHANGELOG.md` du 2026-12-13. D'autres langues (arabe, chinois…) restent à ajouter ; l'arabe introduirait une vraie complexité d'affichage RTL non encore gérée par le CSS du site, à traiter séparément et pas en l'ajoutant à la volée.

### DEC-024 | 2026-12-06 | ACTIVE | Retrait temporaire de `flutter_llama`
Sur instruction de Loïs (« faire l'app »), `flutter_llama` 1.2.1 est retiré de `app/pubspec.yaml` : il bloquait les builds macOS et Android et aucun fichier de `lib/` ne l'utilisait. Son test optionnel est archivé dans `docs/history/ai/`. L'IA reste en mode outils déterministes ; le runtime LLM sera réévalué en phase IA, avec mesures sur M2 et Redmi.

### Repris sans changement
- DEC-010 (tests) : cible `flutter analyze` 0 erreur et `flutter test` vert avant toute livraison ; couverture chiffrée non mesurée à ce jour.
- DEC-011 (versions) : SemVer `x.y.z+build`, tags annotés, CHANGELOG, artefacts sur GitHub Releases après accord.
- DEC-008 (design) : un seul système de tokens ; palette noir profond, anthracite, blanc, gris clair, or discret ; Outfit / Work Sans / Fira Code.

### DEC-039 | 2026-12-15 | ACTIVE | Cahier des charges KALIX V3 (80 lots) adopté comme référence de priorité, sans dupliquer la documentation existante
Loïs a transmis `KALIX_Cahier_des_Charges_MAITRE_V3_Complet.docx` (identique en deux exemplaires, même hash) : vision, architecture cible, 80 lots ordonnés par dépendance, et une annexe V3 (NFC, connecteurs bancaires, moteur d'automatisation, parcours écran par écran, matrice de tests). Lu en entier.

Ce document décrit une **cible**, pas un état constaté — il le dit lui-même (« il ne prouve pas que ces fonctions existent déjà »). Il ne remplace donc aucune décision ni aucun document déjà en vigueur ; il sert de grille de priorité et de check-list de complétude pour le travail déjà en cours (audit → correction vérifiée → test → documentation), qui suit déjà sa méthode (jamais de résultat de test inventé, jamais de fonction présentée comme opérationnelle sans preuve, aucun `git reset`/`clean`/`commit`/`push` sans autorisation précise).

**Décision : ne pas créer les fichiers `docs/SYNC_PROTOCOL.md`, `docs/DATA_MODEL.md` ni `docs/SESSION_HANDOFF.md` que le document suggère.** CLAUDE.md fixe déjà la structure documentaire du dépôt (« une information = un seul endroit ») : l'architecture et le modèle de données vont dans `docs/ARCHITECTURE.md`, la sécurité (y compris le protocole de sync) dans `SECURITY.md`, l'avancement dans `docs/ROADMAP.md`/`docs/SPECIFICATIONS.md`. Créer des fichiers parallèles fragmenterait l'information plutôt que de la centraliser. Si le protocole de synchronisation devient suffisamment détaillé pour mériter son propre fichier, il sera ajouté à la table de CLAUDE.md, pas créé silencieusement.

Priorité confirmée par ce document et déjà suivie sans qu'il soit nécessaire de le relire à chaque session : intégrité des données > sécurité > synchronisation Mac-Android > modules financiers > automatisations > IA locale > UX > autres plateformes. Les 80 lots ne seront pas traités comme 80 tâches mécaniques à cocher une par une (ce serait du théâtre, contraire à l'esprit du document lui-même : « ne jamais annoncer tout terminé si seuls des documents ou écrans ont été créés ») ; le vrai travail (ex. correction de `SecurePairingService`, carte « Prévisions de fin de mois ») continue d'être rattaché aux identifiants réels de `docs/FUNCTIONAL_CATALOGUE.md`.

## Décisions ouvertes
- **SQLCipher** (2026-12-16) : chiffrer ou non le fichier de base entier. Étude et recommandation (« pas maintenant ») dans [SQLCIPHER_STUDY.md](SQLCIPHER_STUDY.md). À trancher par Loïs.
| # | Sujet | Options | Recommandation |
|---|---|---|---|
| DEC-025 | `applicationId` Android `fr.tena.tena_budget` → `fr.kalix.kalix` | migrer maintenant / avant la 1re publication | Avant la 1re publication publique, avec export/import guidé |
| DEC-026 | Hébergement du modèle GGUF (491 Mo) | GitHub Releases / Hugging Face / fichier local | Fichier choisi par l'utilisateur + somme SHA-256 |
| DEC-027 | Licence du dépôt | propriétaire / libre | À décider rapidement : le dépôt est public sans licence (tous droits réservés par défaut) |
| DEC-029 | Paiement / Premium (`PaymentService`, `PaywallPage` non branchés) | conserver / archiver | Conserver sans l'activer ; aucune tarification |
| DEC-030 | Application web KALIX (révise DEC-020) | rester site seul / app web locale / app web + compte | Voir [WEB_APP_STUDY.md](WEB_APP_STUDY.md) : app web **locale** en Flutter Web après phase 0 de faisabilité |
| DEC-031 | Compte central et synchro distante (révise DEC-021/022) | **Décidé le 2026-12-12 par Loïs : comptes prioritaires pour KALIX Web, chiffrés de bout en bout** (Worker + D1 Cloudflare ; clé de secours ; serveur aveugle) | Serveur : implémenté et testé (28 essais, SQLite réel). Client Flutter (inscription, connexion, synchro) : **à faire**. Perte du mot de passe + de la clé de secours = données synchronisées perdues, assumé |
| DEC-032 | Domaine de l'application web | choisir un domaine / `*.pages.dev` | `*.pages.dev` tant qu'aucun domaine n'est choisi (aucun domaine inventé) |
| DEC-033 | KALIX Studio (espace privé de pilotage) et périmètre « Web léger » | pas de Studio / Studio = vue statique de `docs/` / application dédiée | Vue statique générée depuis `docs/` et protégée par accès restreint ; `docs/` reste l'unique source de vérité |
| DEC-034 | Hébergement : site de présentation sur **Cloudflare Pages**, KALIX Web sur **Cloudflare Workers** (ressources statiques + entêtes) | — | Décidé par Loïs le 2026-12-12 ; deux origines distinctes (isolation des données du navigateur) ; adresse de l'app à renseigner dans `APP_URL` du site |

## 2026-12-16 — Synchronisation et IA locale : choix techniques
- Synchronisation directe entre deux appareils sur le réseau local, sans serveur (cohérent avec « serveurs minimum »), active seulement application ouverte et déverrouillée.
- IA locale sur macOS via Ollama déjà installé par l'utilisateur, adresse figée sur `127.0.0.1` : aucun modèle téléchargé ni embarqué par KALIX.

## 2026-12-26 — Décisions de Loïs (plan « Jour 1 », recommandations acceptées)
| # | Décision |
|---|---|
| DEC-040 | Menus « Famille » et « Entreprise » retirés. Les espaces correspondants ne sont pas prévus. |
| DEC-041 | Pas de mot de passe maître séparé : hors périmètre (KALIX-F00451–00500). |
| DEC-042 | Pas de phrase ni de clé de récupération supplémentaire : sauvegarde portable et compte chiffré. |
| DEC-043 | Argon2id pour le condensat du PIN, mot de passe long en option. La clé de la base reste indépendante du code. |
| DEC-044 | Pas de réinitialisation du code par email ni de clé séquestrée. |
| DEC-044 bis (2026-12-27, à trancher par Loïs) | Le cahier du Jour 8 (lot 4) demande au contraire l'oubli du mot de passe du compte par email. Le code existe mais reste éteint : sans le secret `ESCROW_KEY` sur le serveur, rien n'est proposé et DEC-044 s'applique. Le code PIN de l'application n'est pas concerné. |


## 2026-12-26 — Synchronisation (plan « Jour 2 ») : choix pris en autonomie, à confirmer par Loïs
| # | Choix |
|---|---|
| DEC-045 | Transport : on garde le canal existant (HTTP sur le réseau local, contenu chiffré AES-256-GCM avec un code de 80 bits, anti-rejeu 5 min) plutôt que TLS ou Noise. Limite : pas de confidentialité persistante ; un code divulgué permet de relire des échanges capturés. |
| DEC-046 | Conflits : la version la plus récente gagne toujours, et le nombre de transactions modifiées des deux côtés est affiché et journalisé. Les horloges sont bornées à 5 min d'écart par le protocole. |
| DEC-047 | Découverte : diffusion UDP (port 47654) authentifiée par le code de liaison, plutôt que mDNS. |
| DEC-048 | Envoi incrémental pour les transactions seulement ; les autres rubriques, petites, sont renvoyées en entier. |

## 2026-12-27 — décisions demandées par Loïs (« comme les concurrents », « automatisé »)

- DEC-040 revue : le menu « Famille » revient, avec un vrai partage chiffré (cahier Jour 12).
- La session du compte est gardée sur l'appareil, chiffrée avec la clé locale ; « Se déconnecter » l'efface.
- Les opérations bancaires sont ajoutées sans validation ; une saisie manuelle identique est rapprochée.
- Une invitation famille contient un secret que le serveur ne voit pas ; l'administrateur n'a rien à confirmer.
- « La crypto » comprise comme les cryptomonnaies : suivi seulement, ni achat ni vente.

## 2026-12-27 — DEC-045

Décidé par Loïs : Bridge est la seule connexion bancaire. Les autres fournisseurs ne sont plus proposés ni construits par l'application ; leurs fichiers restent dans le dépôt, inutilisés.

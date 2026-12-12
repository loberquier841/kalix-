# Étude — KALIX Web (application web) : parité, architectures, feuille de route

Date : 2026-12-12. Statut : **ÉTUDE POUR VALIDATION — aucun code d'application web n'a été écrit.**
Méthode : lecture ciblée de `docs/` (SPECIFICATIONS, ARCHITECTURE, DECISIONS, FUNCTIONAL_CATALOGUE, SECURITY), de `app/pubspec.yaml`, des modèles et de `financial_rules.dart`. Ce qui n'a pas été lu en détail est marqué **à vérifier**. Aucune estimation de durée n'est mesurée : ce sont des ordres de grandeur.

## 1. Conflits avec les décisions en vigueur (à trancher par Loïs)
La mission « KALIX Web » contredit trois décisions actives. Elles ne sont pas modifiées sans validation.

| Décision | Texte actuel | Mission demandée | Conséquence |
|---|---|---|---|
| DEC-015 | Flutter partout ; « l'app Web Next.js est abandonnée » | Application web | Compatible si l'app web est **Flutter Web** (pas Next.js) |
| DEC-020 | Site statique ; « pas d'application financière Web » | Application financière web | À remplacer par une nouvelle décision |
| DEC-022 / DEC-021 | Aucun compte central obligatoire ; synchro Wi-Fi local sans serveur | Inscription, connexion, synchro distante | Un compte/serveur devient **optionnel** ; la synchro distante est un nouveau périmètre |

Autres bloquants connus : `SECURITY.md` S1 (déverrouillage par défaut si le trousseau échoue), S2 (clé éphémère silencieuse), S5 (code de secours en clair), S8 (aucune synchro chiffrée implémentée). Ils doivent être corrigés **avant** d'exposer quoi que ce soit sur le web.

## 2. Ce que contient réellement l'application Flutter
41 000 lignes Dart, 28 écrans, ~50 services, SQLite schéma v15, montants en centimes, suppression logique, chiffrement AES-GCM par champ, 389 tests au vert (revue du 2026-12-06). Catalogue : 28 domaines faits / 71 incomplets / 61 absents sur 160. Aucune fonction n'a été essayée sur appareil réel.
Le dossier `app/web/` existe (index.html, manifest), mais **aucune compilation web n'a été tentée** : sa faisabilité est inconnue (voir phase 0).

## 3. Matrice de parité Flutter ↔ Web
Statuts Flutter issus du code et des docs (pas d'essai sur appareil). « Web » = faisabilité technique dans un navigateur.

| Fonction demandée | État dans Flutter | Faisabilité Web | Statut cible |
|---|---|---|---|
| Tableau de bord | Présent (non personnalisable) | Oui | Flutter + Web |
| Comptes (8 types, archivage) | Présent côté service ; **écran non ouvert** par la navigation | Oui | Flutter + Web (corriger l'accès d'abord) |
| Transactions, virements, catégories | Présent (virement = type propre, exclu des revenus/dépenses) | Oui | Flutter + Web |
| Budgets (global + catégorie, alerte à 80 %) | Présent ; comparaison à vérifier | Oui | Flutter + Web |
| Épargne / objectifs | Présent | Oui | Flutter + Web |
| Statistiques, analyses | Présent (statistics, insight, finance360, health_center) | Oui | Flutter + Web |
| Patrimoine / actifs | Partiel : `finance_entries` = seconde source de vérité (à réconcilier) | Oui | En développement |
| Dettes | Partiel : types `creditCard` et `loan` seulement | Oui | En développement |
| Factures, abonnements, récurrences | Partiel (recurring_*) ; à vérifier | Oui | En développement |
| Simulations / prévisions | forecast_service ; à vérifier | Oui | À vérifier |
| Calendrier financier | Non trouvé dans le code lu | Oui | Prévue |
| Documents / justificatifs | Partiel | Oui (fichiers via OPFS/IndexedDB) | En développement |
| Rapports, exports | report_service ; à vérifier | Oui (téléchargement) | À vérifier |
| Import CSV/XLSX/OFX/CAMT + doublons | Présent | Oui (lecture locale du fichier) | Flutter + Web |
| Banque connectée | Code non essayé, fournisseurs refusés (DEC-018) | Non sans agrégateur agréé | Prévue / bloquée fournisseur |
| IA : outils déterministes | Présent | Oui | Flutter + Web |
| IA : conversations, profil | Tables et modèles présents ; à vérifier | Oui | En développement |
| IA : modèle local (LLM) | **Non intégré** (flutter_llama retiré, DEC-024) | WebGPU/WASM possible mais non étudié ; lourd | Prévue |
| IA : fournisseur distant (Gemini) | Présent, consentement + clé utilisateur | Oui, mais clé dans le navigateur = risque | Flutter + Web sous conditions |
| NFC lecture/écriture | **Aucun code NFC dans Flutter** (seulement `WalletCard`) | Web NFC : NDEF seulement, Chrome Android, HTTPS, geste utilisateur ; **pas iOS, pas desktop** | Prévue ; natif obligatoire sur iOS |
| Cartes de fidélité, QR/codes-barres | `WalletCard` + wallet_page ; à vérifier | Oui (caméra + détection de codes) | À vérifier |
| Paiement par NFC / carte | `PaymentService` non branché (DEC-029) | **Impossible** dans le navigateur | Impossible hors intégrations officielles |
| PIN / biométrie | Présent avec faiblesses S1–S7 | WebAuthn (passkey) possible ; pas de Keychain | À concevoir |
| Chiffrement des données | AES-GCM par champ, clé Keychain/Keystore | WebCrypto OK ; **protection de la clé plus faible** | À concevoir |
| Sauvegarde chiffrée / restauration | Présent (portable, phrase secrète) | Oui (fichier) | Flutter + Web |
| Synchro Wi-Fi local Mac↔Android | Partiel, **sans transport** | Impossible (pas de mDNS/sockets) | Flutter uniquement |
| Synchro distante, appareils, révocation | Absent (modèle `Peer` seul) | Oui avec serveur | Prévue (nouveau périmètre) |
| Compte, inscription, connexion | Absent par décision | Oui avec serveur | Prévue, optionnelle |
| Mode démonstration | Absent côté app (le site a un simulateur JS) | Oui | Voir §5 |
| PWA, hors ligne | — | Oui | Web uniquement |

## 4. Limites propres au navigateur
- **Stockage** : IndexedDB/OPFS. Safari peut effacer les données d'un site peu utilisé (ITP, ~7 jours hors installation) ; le stockage persistant n'est pas garanti : sauvegardes chiffrées régulières indispensables.
- **Clé de chiffrement** : pas de Keychain/Keystore. Options : phrase secrète (dérivation PBKDF2/Argon2) ; `CryptoKey` non extractible en IndexedDB (protège contre l'export, pas contre un script injecté) ; WebAuthn PRF (support partiel). Aucune ne vaut le trousseau natif : à documenter honnêtement.
- **Intégrité du code** : une web app est servie à chaque visite ; une compromission du serveur ou d'une dépendance toucherait les données locales. Exige CSP stricte, SRI, aucune dépendance tierce chargée à distance.
- **Réseau local** : pas de mDNS ni de sockets bruts : la synchro Wi-Fi de DEC-021 est impossible depuis le web.
- **NFC** : voir matrice. **Paiements** : jamais.

## 5. Architectures comparées
| Option | Principe | Pour | Contre |
|---|---|---|---|
| **A. Flutter Web** | Compiler `app/` pour le web, un seul code métier | Cohérent avec DEC-015/017 ; zéro duplication des règles ; 29 écrans réutilisés | Faisabilité non testée (sqflite, `dart:io`, `connect/` qui ne compile pas) ; poids initial important (CanvasKit) ; accessibilité/SEO moindres (acceptable pour une app) |
| B. Réécriture web (TypeScript) | Nouvelle app web + règles recopiées | Léger, très accessible | **Duplique** la logique financière (interdit par la mission) ; double maintenance ; dérive garantie |
| C. Noyau partagé | Extraire les règles dans un package Dart compilé en JS/WASM, UI web native | Une seule logique, UI web sur mesure | Gros chantier de refonte de Flutter ; Dart→JS interop à maintenir |
| D. App web + API serveur | Calculs côté serveur | Centralise | Contredit « local-first », expose des données financières : rejeté |

**Recommandation : A, avec une phase 0 de faisabilité.** Si la phase 0 échoue (dépendances natives bloquantes), repli sur C. B et D sont écartées.
Pile web cible (option A) : SQLite WASM sur OPFS (ou drift), `cryptography` (s'appuie sur WebCrypto), service worker pour le hors-ligne, WebAuthn pour le déverrouillage quand disponible.

## 6. Architecture cible
```
kalix-site (Cloudflare Pages, statique)       app web (2e projet Cloudflare Pages, Flutter Web)
  présentation, docs, téléchargement   →        mode DÉMO : base en mémoire, données fictives, même code que l'app
  (existant, rapide)                            mode LOCAL : SQLite WASM/OPFS chiffré, aucun serveur, sauvegarde fichier
                                                mode COMPTE (plus tard) : relais synchro chiffré de bout en bout
```
- **Deux déploiements, une identité** (thème, logo, polices partagés). Sous-domaine `app.` seulement quand le domaine sera choisi (DEC-020 interdit d'en inventer) ; d'ici là, un second projet `*.pages.dev`.
- **Mode démo = l'application réelle** avec une base jetable : il remplace à terme le simulateur JavaScript du site, qui duplique les règles. D'ici là le simulateur du site reste, étiqueté « démonstration ».
- **Mode local** : défaut. Aucun serveur.
- **Mode compte (optionnel)** : le serveur ne voit que des blocs chiffrés. Authentification par passkeys/lien e-mail (aucun mot de passe stocké chez nous). Synchro **par journal d'opérations** (enregistrement par enregistrement, horloges, journal des conflits), jamais par copie d'une base SQLite. Clés d'appareil, appairage, révocation à spécifier **avant** tout code.
- **IA** : moteur déterministe = source de vérité ; l'IA propose, l'utilisateur valide toute action sensible ; local d'abord ; distant seulement avec consentement et clé utilisateur ; aucun faux « modèle local ».

### Coûts de maintenance (qualitatif)
| Poste | Option A | Mode compte |
|---|---|---|
| Règles métier | 0 duplication | 0 |
| Plateformes à tester | +1 (navigateurs : Chrome, Safari, Firefox) | +1 (serveur) |
| Exploitation | Hébergement statique, quasi nul | Serveur, sauvegardes, supervision, incidents |
| Juridique | Faible (tout local) | **RGPD, DPO/registre, notification d'incident, CGU** |
| Sécurité | CSP stricte, chaîne d'approvisionnement | Audit cryptographique externe recommandé |

## 7. Feuille de route proposée (une phase = un résultat concret)
| Phase | Résultat | Prérequis |
|---|---|---|
| 0. Faisabilité | `flutter build web` essayé sur une copie ; liste exacte des bloquants ; mesure du poids ; rapport | Validation de ce document |
| 1. Sécurité préalable | S1, S2, S5 corrigés côté Flutter ; spécification de la clé web | Autorisation de toucher à `app/` |
| 2. Démo web réelle | Mode démo avec le vrai code et données fictives ; réinitialisation | Phase 0 réussie |
| 3. Mode local | OPFS + chiffrement + sauvegarde/restauration testées sur données existantes | Phases 1–2 |
| 4. PWA | Installable, hors ligne, états réseau | Phase 3 |
| 5. Parité des modules | Écran par écran selon la matrice ; tests de parité sur les fixtures existantes | Phase 3 |
| 6. NFC/QR | QR/codes-barres ; Web NFC NDEF sur Chrome Android seulement ; reste en natif | Phase 5 |
| 7. Compte + synchro | Spécification cryptographique validée, puis relais chiffré, appareils, conflits | Décision DEC-022 révisée ; audit |
| 8. Banque | Import CSV avancé ; agrégateur seulement si autorisé et agréé | Hors navigateur pour l'agrément |

## 8. Décisions demandées à Loïs
1. Autoriser la **phase 0** (essai de compilation web sur une copie, sans toucher `app/`) ?
2. Réviser DEC-020 : accepter une application financière web **locale** (sans serveur) ?
3. Le **mode compte** : reporté après le mode local (recommandé) ou prioritaire ?
4. Domaine : en choisir un (le site n'en a pas) ou rester sur `*.pages.dev` pour l'instant ?
5. Autoriser la correction de S1/S2/S5 dans `app/` (phase 1) ?

## 9. État du travail précédent sur le site
- Le simulateur du site (80 simulateurs du laboratoire + démo JavaScript) est livré et reste, étiqueté démonstration.
- `website-src/src/assets/js/app-core.js` : moteur JavaScript commencé pour une démo plus fidèle (règles Flutter : virements, budgets à 80 %, objectifs). **Non branché, non testé, conservé sans suppression.** Il duplique des règles Dart : il ne devrait servir que si la phase 0 échoue ; sinon à archiver.

## 10. Résultat de la phase 0 (essai réel du 2026-12-12)
Essai sur une **copie** de `app/` (dossier temporaire ; `app/` non modifié), Flutter 3.47.7, `flutter build web --release`.

| Mesure | Résultat |
|---|---|
| Compilation | **Réussie** en 24 s, sans modification du code |
| Dossier produit | 43 Mo, 53 fichiers (dont `canvaskit/` 36 Mo, chargé en partie seulement) |
| `main.dart.js` | 4,2 Mo (1,2 Mo compressé gzip) |
| Démarrage dans le navigateur | **Échec : page blanche**, exception non gérée au démarrage |
| Cause probable (non confirmée par une correction) | 15 fichiers importent `dart:io` ; `main.dart` appelle `Platform.isMacOS`/`Platform.isLinux`, interdit sur le web ; la base utilise `sqflite_common_ffi` (`database_service.dart:154`), absent du web |

Conclusion : **la voie A (Flutter Web) est viable mais demande un vrai travail de portage** : remplacer `Platform` par `defaultTargetPlatform`/`kIsWeb`, isoler les 15 fichiers `dart:io` derrière des imports conditionnels, brancher SQLite WASM (OPFS) à la place de FFI, remplacer le stockage de clé. Ce n'est pas une simple option de compilation. Le poids (1,2 Mo gzip de JS + CanvasKit) est acceptable pour une application, pas pour le site vitrine : **c'est la raison technique de garder deux déploiements séparés**. Le web de Flutter ne démarre pas encore ; aucune fonction web n'est donc disponible.

## 11. Extension : mobile d'abord, questionnaire, notifications, PWA
### Faits inspectés
- Questionnaire : **deux implémentations non reliées** (déjà noté dans ARCHITECTURE.md). `OnboardingPage` est branchée à `main.dart` ; `ConfigurationService` (ChangeNotifier) + `UserPreferencesBuilder` + `QuestionnaireState` (états notStarted/inProgress/completed) ne sont **appelés par aucun écran**. `UserPreferences` contient déjà : pseudonyme, région, langue, fuseau, devise, plateformes, niveau d'assistance IA, thème, densité. Aucun `ConfigurationProvider` n'existe dans le code.
- Modules : `KalixModule`/`ModuleRegistry` (core/) existent mais **non branchés** ; la navigation réelle utilise `TenaNavItem`.
- Navigation mobile : `NavigationBar` à 5 entrées dans `main.dart` (Accueil, Budget, Opérations, Épargne, Plus) ; sidebar sur ordinateur.
- Notifications : `notifications_page.dart` et `notification_service.dart` existent (**à vérifier** : catégories, lu/non-lu, push).
- Aucun appareil réel (Redmi Note 14 5G, iPhone) n'a servi à tester ; je n'en ai pas.

### Décisions de conception proposées
1. **Un seul questionnaire** : brancher `ConfigurationService` + `QuestionnaireState` sur l'onboarding existant (ne pas en créer un troisième), avec reprise de la configuration interrompue et sauvegarde à chaque réponse. Même modèle `UserPreferences` pour Flutter et Web.
2. **Quatre niveaux de préférences** : compte (global, synchronisable), application, appareil (thème, densité, notifications push), locales. Seuls les deux premiers voyagent entre appareils.
3. **Modules tous activés par défaut**, désactivables dans les paramètres : nécessite de brancher `ModuleRegistry` (aujourd'hui inutilisé).
4. **Mobile d'abord** : barre basse Tableau de bord · Comptes · Opérations · Budgets · « Plus » (épargne, statistiques, documents, IA, paramètres) ; zones tactiles ≥ 48 px, clavier numérique pour les montants, zones sûres (encoche), aucune dépendance au survol ; tablette 2 colonnes ; ordinateur avec barre latérale.
5. **Hors ligne** : l'app est locale d'abord, donc consultation et saisie hors ligne sont natives. La « file d'opérations en attente » n'a de sens que pour la synchro distante (phase 7) et exige le journal d'opérations décrit au §6 ; **elle n'existe pas** aujourd'hui. Le service worker ne met en cache que le code de l'application, **jamais** les données financières.
6. **Notifications** : catégories demandées reprises ; le push web n'est pas fiable sur iPhone hors installation PWA et demande un serveur : reporté à la phase 7 ; d'ici là, notifications locales dans l'application.

### Matrice des capacités (navigateur vs natif)
| Capacité | Navigateur | Natif Flutter |
|---|---|---|
| NFC | Chrome Android seulement, NDEF, HTTPS | Android et iOS (code à écrire, aucun aujourd'hui) |
| Appareil photo / QR | Oui (permission), détection de codes selon navigateur | Oui |
| Biométrie | Passkey WebAuthn selon appareil | `local_auth` (présent) |
| Notifications push | Android Chrome oui ; iPhone seulement PWA installée ; serveur requis | Oui |
| Fichiers | Sélecteur/téléchargement ; accès disque limité | Oui |
| Partage | Web Share API selon navigateur | Oui |
| Stockage | IndexedDB/OPFS, peut être effacé (Safari) | SQLite + trousseau |
| Hors ligne | Oui via service worker + stockage local | Oui |

### Tests obligatoires : état
Aucun n'a été exécuté (pas d'appareils, pas de version web qui démarre). Seuls la compilation web et le chargement dans le navigateur intégré ont été essayés (résultat §10).

## 12. Périmètre révisé : « KALIX Web léger » (demande du 2026-12-12) et KALIX Studio
**Nouveau cadrage de Loïs** : KALIX Web n'est **pas** l'application complète, c'est une version **complémentaire, simplifiée et rapide** ; l'application native reste le produit principal. Cela **réduit** la matrice du §3 : seuls sont visés tableau de bord, comptes, transactions, budgets, épargne/objectifs, statistiques essentielles, documents, notifications, préférences/profil, import CSV et IA compatible. NFC avancé, IA locale complète, synchro locale et intégrations natives restent natifs, avec renvoi vers l'application.

Points de vigilance :
- « Connexion, création et récupération de compte » exige un **serveur d'authentification et de synchronisation qui n'existe pas** ; la consigne « ne pas inventer de serveur » interdit de le simuler. Réaliste tout de suite : **démo + mode local**. Le compte vient avec le relais chiffré (phase 7, DEC-031).
- « Ne pas dupliquer la logique métier » : toujours cohérent avec l'option A (Flutter Web), dont le démarrage doit d'abord être rendu possible (§10).

**Proposition « KALIX Studio »** (reçue le 2026-12-12) : trois espaces — site officiel, KALIX Web, Studio privé de pilotage (vision, cahier des charges, état des fonctionnalités, décisions, bugs, roadmap, tests) qui fournit aussi le contexte à Claude Code. Avis technique :
- Le besoin est réel et **déjà couvert pour l'essentiel** par `CLAUDE.md` + `docs/` versionnés dans Git (DEC-023). Un Studio ne doit **pas** devenir une seconde source de vérité : il doit seulement **afficher** les fichiers Markdown du dépôt (génération statique à partir de `docs/`).
- Privé = hébergement protégé (par ex. Cloudflare Access) ; sinon ne rien publier de sensible : `SECURITY.md` détaille des faiblesses.
- Règle des trois niveaux (souhaité / en développement / réalisé et vérifié) : déjà l'esprit des statuts du catalogue (FAIT/INCOMPLET/CASSÉ/ABSENT) ; à unifier avec le vocabulaire de la matrice §3.
- Ordre proposé par Loïs : référentiel central → site stabilisé (« problème de déploiement 404 » : **non diagnostiqué ici**, à préciser) → KALIX Web → Studio → natif. Compatible avec cette étude, sauf que la phase 0 (démarrage web) conditionne KALIX Web.
- Décision ouverte DEC-033 (voir `DECISIONS.md`). Aucun développement de Studio sans validation.

## 13. Phase 2 — résultat (2026-12-12)
L'application Flutter **démarre dans le navigateur** : onboarding, tableau de bord et formulaire d'ajout vérifiés, profil conservé après rechargement (SQLite WASM/IndexedDB). Corrections : `PlatformInfo`, fabrique SQLite web, bugs du formulaire d'ajout (aussi présents sur natif), build sans CDN (le moteur graphique et la police étaient chargés depuis Google : contraire à « zéro suivi »).
Build : `app/tool/build_web_worker.sh` (génère `sqlite3.wasm`/`sqflite_sw.js` avec `dart run sqflite_common_ffi_web:setup`, fichiers non versionnés). Déploiement : `deploy/web-worker/` (Cloudflare Worker, DEC-034).
**Reste** : parcours complet (saisie → budget → statistiques), mobile réel, Safari/Firefox, hors ligne, import CSV, mode démo (données fictives isolées), sauvegarde/restauration web, déverrouillage web (S1 testé en natif seulement), clé de chiffrement web (aujourd'hui trousseau web/préférences : protection moindre, annoncée dans l'onboarding).

## 14. Cahier des charges « KALIX Web — version complète » v2.0 (12 déc. 2026) confronté à l'état réel
Source : `docs/KALIX_Web_cahier_des_charges_v2.docx` (fourni par Loïs ; remplace le périmètre « trop réduit » précédent). Il confirme : site de présentation séparé, KALIX Web = vraie interface (pas une maquette), plus léger que le natif, démo isolée, aucune fausse promesse (banque, NFC, IA, synchro). Niveaux de vérité du §23 : souhaité / en étude / en développement / implémenté / vérifié / bloqué.

| Domaine du cahier (priorité) | État réel au 2026-12-12 |
|---|---|
| Accueil, comptes, transactions, budgets (P0) | Implémenté (c'est l'app Flutter). **Vérifié sur web** : démarrage, onboarding, tableau de bord, ouverture du formulaire d'ajout. Reste à vérifier : saisie complète, comptes, budgets, mobile réel |
| Profil, préférences, questionnaire court (P0/P1) | Implémenté côté natif (onboarding vérifié sur web). Questionnaire « court » web : en étude |
| Mode démo isolé (P0) | **Souhaité, non fait.** Plan : même app, base `kalix-demo` séparée, données fictives, bandeau permanent |
| Connexion, compte, sessions, appareils (P0) | **Bloqué** : aucun serveur (DEC-031) ; pas simulé |
| Synchronisation multi-appareils, notifications push (P1) | **Bloqué** (même cause) ; ne pas annoncer |
| Épargne, statistiques (P1) | Implémenté natif ; non vérifié sur web |
| Import CSV (P1) | Implémenté natif ; web non testé (`dart:io` probable) |
| Documents, sauvegarde, export (P2) | Natif via `dart:io File` : très probablement **cassé sur web**, à étudier |
| Cartes de fidélité consultables (P1) | En étude (données natives locales ; rien à synchroniser sans serveur) |
| NFC avancé, paiement (natif) | Natif requis ; une page web ne doit jamais afficher « NFC disponible » sans détection réelle |
| IA KALIX | IA locale native (Qwen) non exécutable dans le navigateur ; IA web distante : en étude + consentement ; sinon fonction désactivée |
| Banque KALIX | Préparation seulement ; aucune connexion annoncée ; import CSV en repli |
| PWA / hors ligne (P2) | Service worker Flutter généré, non vérifié |
| Design premium, mobile/tablette/PC (P0) | Thème de l'app existant ; alignement sur le style du site : à faire écran par écran. Test Redmi Note 14 5G : à faire |

Proposition d'ordre (à valider par Loïs) : 1) mode démo isolé ; 2) parcours complet vérifié sur web (saisie → budget → stats) ; 3) mobile (viewport + vrai téléphone) ; 4) import/sauvegarde web ; 5) habillage visuel ; 6) compte/synchro seulement après décision DEC-031.

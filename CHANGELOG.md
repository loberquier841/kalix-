# Changelog KALIX

Format : date — description. Les versions publiées seront ajoutées avec leur numéro.

## 2026-12-13 — Banque : Powens devient le fournisseur de référence (DEC-035)
- Sur décision de Loïs, **Powens** remplace GoCardless comme fournisseur bancaire de référence pour KALIX.
- Connecteur réel écrit dans `connector/` (`lib/powens_client.dart`, `lib/powens_normalizer.dart`, `bin/server_powens.dart`), construit à partir de la documentation officielle de Powens (docs.powens.com, lue le 2026-12-13) : création d'utilisateur permanent, webview de connexion, lecture des comptes et transactions. Le paquet `connector/` est renommé `kalix_bank_connector` (il n'héberge plus seulement GoCardless).
- Le connecteur Powens expose exactement le même protocole HTTP que le connecteur GoCardless existant (`/sessions`, `/accounts/{id}/...`) : **aucun changement côté app Flutter n'était nécessaire** pour la connexion elle-même.
- Côté app : `bank_provider_registry.dart` ne refuse plus Powens (`UnsupportedError` retiré) ; `bank_provider_page.dart` ne prétend plus un succès non vérifié (« Déjà testé et opérationnel avec GoCardless sandbox » → texte honnête pour les deux fournisseurs).
- Testé : `dart analyze`/`dart test` dans `connector/` → 0 souci, 35 tests réussis (HTTP simulé). `flutter analyze` : 43 (identique). `flutter test` : 405 réussis, 0 échec.
- **Jamais essayé avec un vrai compte ni un bac à sable Powens** : nécessite que Loïs crée un compte développeur sur le portail Powens et obtienne `client_id`/`client_secret` — identifiants que Claude ne demandera, ne recevra ni ne saisira jamais lui-même. Accès production non gratuit (tarif sur demande).

## 2026-12-13 — App : gestion multi-profils locale (audit 1)
- `AppScope` (`lib/services/app_scope.dart`) : `activeUserId` n'est plus une constante — création de profils locaux, bascule entre profils, persistée (`SharedPreferences`), isolation stricte des données par profil (comptes, transactions, budgets) réutilisant l'isolation `userId` déjà en place dans la base.
- `ProfilePage` : carte « Profils locaux » (créer, choisir le profil actif).
- Services mis à jour pour lire le profil actif au moment de l'appel plutôt qu'une valeur figée (`account_service.dart`, `ai_tools.dart`, `crypto_pairing_service.dart`, `category_service.dart`, `notification_service.dart`, `wallet_service.dart`, `backup_service.dart`, `recurring_rule_service.dart`, `recurring_transaction_service.dart`, `document_service.dart`, `health_service.dart`, `local_sync_service.dart`, `user_profile_service.dart`, `category_repository.dart`).
- Travail commencé par un agent externe (Antigravity), terminé ici : 2 tests (`multi_profile_test.dart`) corrigés (clé de test manquante, chemin de base de test manquant, `pumpAndSettle` qui ne se termine jamais sur un écran avec chargement réel — pattern déjà rencontré dans ce dépôt) ; une régression introduite pendant le nettoyage des avertissements corrigée avant commit (`listPeers` aurait reçu `userId` nul).
- `flutter analyze` : 43 (identique à avant, 0 nouveau souci). `flutter test` : 404 réussis, 0 échec (2 nouveaux tests).

## 2026-12-13 — site : curseur personnalisé + accueil allégé (demande « façon Lusion/Active Theory », non publié)
- Nouveau curseur personnalisé site-wide (`website-src/v2/assets/js/cursor.js` + styles dans `kalix-v2.css`) : point + anneau qui suit la souris avec un léger retard, anneau qui grossit sur les liens/boutons (`mix-blend-mode:difference`). Désactivé sur tactile, sous « réduire les animations », et sur les champs de saisie (curseur texte normal conservé). Ajouté à l'injection de scripts commune (`v2/build-v2.mjs`), donc présent sur les 187 pages/8 langues sans toucher aux gabarits. Vérifié au navigateur (desktop) : suit la souris, grossit au survol d'un bouton.
- Accueil (FR, répercuté dans les 7 autres langues au build) : suppression de la section « Concept d'interface » (deux maquettes laptop/téléphone, ~45 lignes) qui répétait en statique ce que montrent déjà le tableau de bord du hero et la section « Aperçu de l'application » (onglets interactifs) juste en dessous. Pure suppression, aucune réécriture : pas de nouveau texte à traduire, 0 segment non traduit après build. Vérifié : `node tests/verify.mjs` → 131 pages, 0 lien/ancre cassé.
- Les références Lusion/Active Theory/Igloo (scènes WebGL/Three.js sur mesure) n'ont pas été reproduites telles quelles : ce sont des sites d'agence sans contrainte d'accessibilité, de CSP `script-src 'self'` ni de traduction en 8 langues. Décision pragmatique : garder le style déjà en place (sobre, sombre, doré) et pousser les interactions existantes (curseur, texte réduit) plutôt qu'ajouter une dépendance externe (Three.js) non conforme à la politique « 0 traceur, tout en local ».
- Rien commité ni publié.

## 2026-12-13 — Docs : cahier des charges pour un agent délégué (Antigravity)
- `docs/CAHIER_DES_CHARGES_ANTIGRAVITY.md` : brief autonome pour un autre outil/agent IA travaillant sur ce dépôt — règles absolues copiées de `CLAUDE.md`, 5 tâches priorisées avec constat vérifié et critère d'acceptation (fausse affirmation GoCardless à retirer, premier essai bancaire réel, IA locale réelle, écran d'appairage orphelin, étude SQLCipher), et rappel de ne pas dupliquer la documentation existante.

## 2026-12-13 — App : écran de gestion des comptes enfin accessible
- `accounts_page.dart` (créer/modifier un compte, solde initial) existait dans le code depuis longtemps mais aucun écran ne l'ouvrait — relevé par la revue du 2026-12-06 (`docs/FUNCTIONAL_CATALOGUE.md`). Ajouté : un bouton « Gérer les comptes » dans l'écran Comptes (celui réellement utilisé) qui l'ouvre, et dedans un bouton archiver/restaurer par compte (`AccountService.archive`/`restore` existaient déjà côté service mais sans aucune interface).
- Testé avec un vrai parcours (création → ouverture de la gestion → compte visible → icône d'archivage visible). `flutter analyze` : 0 nouveau souci. `flutter test` : 402 réussis, 0 échec.

## 2026-12-13 — site : correctif de build (8e langue polonaise) + livraison ZIP
- `node website-src/build-all.mjs` plantait (`TypeError: Cannot read properties of undefined (reading 'title')`) : le bloc « Modules » du pied de page (`website-src/v2/build-v2.mjs` ligne 138) lisait `GU[lang].title` sans repli, alors que `GU` (dictionnaire du glossaire) n'a pas d'entrée `pl` — seule la liste `LANGS` de `build.mjs` avait été mise à jour lors de l'ajout du polonais (cf. entrée du 2026-12-13 ci-dessous). Corrigé par `(GU[lang]||GU.fr).title`, même repli que les deux dictionnaires voisins sur la même ligne (`PL`, `PAGES`). Rebuild complet après correctif : 187 pages générées, 0 lien cassé signalé par le build, 80 simulateurs/1188 exécutions limites sans plantage (8 avertissements attendus et déjà documentés plus haut dans ce fichier comme un comportement correct, pas des bugs).
- Site reconstruit (`website/`) à la demande de Loïs et livré en ZIP (hors dépôt, aucun commit/push). Aucun autre changement de contenu : les demandes « moins de texte », « plus d'animations façon meilleurs sites » sont déjà couvertes par `text-lite.js` et `wow.js`/`effects.js` (sessions précédentes, voir `website/KALIX_AUDIT.md`) ; reste ouvert (polices auto-hébergées, optimisation d'images, retrait de `unsafe-inline`) : voir « Restant à faire » dans cet audit.

## 2026-12-13 — site : effet 3D sur les transitions de page et le simulateur (non publié)
- Changement de page (navigation classique) : la transition existante (fondu + léger déplacement vertical) devient un effet de profondeur — `::view-transition { perspective: 1800px }` + `rotateY`/`translateZ` sur `::view-transition-old/new(root)` (`src/assets/css/kalix.css`). Même mécanisme qu'avant (View Transitions natif, dégradation normale sans support, annulé si « Réduire les animations » est actif) : aucun nouveau script, juste les deux keyframes changées.
- Changement d'écran dans le simulateur (tableau de bord ↔ comptes ↔ opérations…) : jusqu'ici instantané (juste un remplacement de `innerHTML`). `demo.js` utilise maintenant une transition de vue **même document** (`document.startViewTransition`) sur `#demo-view`, avec un effet 3D similaire (`rotateX` + léger fondu, ~300 ms) défini dans `kalix.css`. Ignoré proprement si le navigateur ne supporte pas l'API ou si « Réduire les animations » est actif (`SITE.reduceMotion()`, même préférence que le reste du site) : aucun changement de comportement dans ce cas, juste pas de transition.
- Vérifié au navigateur (Chrome, serveur local) : navigation entre pages, changement d'écran dans le simulateur (plusieurs écrans, clics rapprochés), bascule « Réduire les animations ». Aucune nouvelle erreur console (le seul message `InvalidStateError: Page already revealed` est l'artefact préexistant déjà documenté le 2026-12-12, pas lié à ce changement). `npm test` : 0 erreur, 0 avertissement, 1070 entrées/langue (7 langues).
- Rien commité ni publié.

## 2026-12-13 — App : démarrage plus rapide (chargements en parallèle)
- `main()` attendait l'un après l'autre `PaymentService.load()`, `AppearanceService.load()`, `CloudServerSettings.load()` et `AiConversationService.migrateLegacyIfNeeded()` : aucun ne dépend du résultat d'un autre. Lancés en parallèle (`Future.wait`), le temps de démarrage est désormais celui du plus lent des quatre au lieu de leur somme.
- Vérifié qu'aucun autre point chaud évident n'existe : les listes potentiellement longues (transactions) utilisent déjà `ListView.separated` (construction différée) ; les boucles avec requêtes répétées trouvées dans `database_service.dart` sont soit des migrations de schéma exécutées une seule fois, soit bornées par le nombre de règles récurrentes — pas de changement fait là, le risque (données chiffrées, migration) dépasse le gain.
- `flutter analyze` : 0 nouveau souci. `flutter test` : 401 réussis, 0 échec.

## 2026-12-13 — site : ajout du polonais, 8e langue (non publié)
- Ajouté le polonais (`pl`) comme nouvelle langue du site : `website-src/src/i18n/pl/{dictionnaire.json, doc.json, lab.json, legal.json, tuto.json}` (919 + 16 + 15 + 71 + 42 entrées), `pl` ajouté au tableau `LANGS` de `build.mjs`. Les 16 pages déjà traduites dans les 6 autres langues (index, découvrir, fonctionnalités, IA, banque, sécurité, compatibilité, téléchargement, FAQ, aide, simulateur, mentions légales, confidentialité, laboratoire, tutoriels, documentation) sont donc maintenant aussi disponibles en polonais. Même réserve que les traductions existantes (dont celles des mentions légales et de la politique de confidentialité) : **écrites par Claude, non relues par un locuteur natif — à faire vérifier avant toute publication**, d'autant plus pour les pages légales.
- Traduction faite manuellement, phrase par phrase, en vérifiant systématiquement par script chaque lot de ~100 entrées (comparaison clé française / traduction, côte à côte) avant de passer au lot suivant : le tout premier lot contenait une traduction oubliée, qui avait décalé d'une position toutes les entrées suivantes du lot — repérée et corrigée grâce à cette vérification. Sans ce contrôle systématique, l'erreur serait passée inaperçue.
- `tests/verify.mjs` était codé en dur pour 7 langues (`lang="pl" absent` sur toutes les pages polonaises) : `LANGS` et l'expression régulière de détection de langue mis à jour pour inclure `pl`.
- Ajout de la 8e langue a introduit deux nouveaux segments à traduire dans **toutes** les langues (le sélecteur de langue affiche désormais aussi « Polski » et le badge « PL ») : ajoutés en toute fin de dictionnaire dans les 7 langues existantes (`en`, `de`, `nl`, `es`, `pt`, `it`, `pl`), chacun traduit par lui-même comme les entrées « English », « FR », etc. déjà présentes.
- Vérifié : `npm run build` et `npm test` dans `website-src/` — 0 erreur, 0 avertissement, 1070 entrées/langue (7 langues), 0 segment non traduit.
- Pas fait (laissé de côté, voir entrée du 2026-12-12) : simulateur/laboratoire « plus réaliste », effet 3D sur les transitions de page.
- Rien commité ni publié.

## 2026-12-13 — App : choix du pays pour les banques (GoCardless)
- `banking_page.dart` était figé sur la France (`listInstitutions()` sans paramètre, libellé « Banques FR »). Ajouté un sélecteur de pays (France, Belgique, Allemagne, Espagne, Italie, Pays-Bas, Portugal, Autriche, Irlande, Luxembourg — les pays déjà couverts par les traductions du site) : la liste d'établissements, le bouton et le message de configuration suivent maintenant le pays choisi.
- Audité le reste de la connexion bancaire (service app + connecteur GoCardless) : déjà solide (délais d'attente, erreurs HTTP typées, remise à zéro de l'état « occupé » en cas d'échec). `dart analyze`/`dart test` du connecteur : 0 souci, 19 tests verts. Ce qui manque n'est pas du code : aucun essai n'a encore été fait avec une vraie connexion ni le bac à sable GoCardless (`SANDBOXFINANCE_SFIN0000`), faute d'identifiants d'API — à obtenir par Loïs.
- `flutter analyze` : 0 nouveau souci (43, identique). `flutter test` : 401 réussis, 0 échec.

## 2026-12-12 — App : nettoyage des avertissements flutter analyze (sans changement de comportement)
- Corrigé 20 des 63 avertissements/infos relevés par `flutter analyze` : imports inutiles ou dupliqués (`database_service.dart`, `document_service.dart`, `secure_pairing_service.dart`, `main.dart`, `user_preferences.dart`, `secure_key_store.dart`, `tena_sidebar.dart`, et 4 fichiers de test), une comparaison toujours vraie à `null` et une variable locale inutilisée dans `local_device_discovery.dart`, une concaténation de chaîne superflue dans `transaction_quick_sheet.dart`, un `!` sans effet dans `banking_page.dart`, deux conversions de type inutiles et 3 variables locales inutilisées dans des tests.
- Aucun comportement changé. `flutter analyze` : 63 → 43 (0 erreur avant/après). `flutter test` : 401 réussis, 0 échec.
- Le site (`website-src`) a été vérifié (`npm test`) : aucun souci trouvé à corriger pour cette passe.

## 2026-12-12 — site : textes allégés (accueil, découvrir) + leurs 6 traductions (non publié)
- Allégé le texte de l'accueil (hero, « État du projet », « Pourquoi KALIX », bloc IA) et de la page Découvrir (chapeau, « Pourquoi KALIX existe ») : phrases raccourcies, redites supprimées, sens inchangé — aucun statut ni avertissement retiré.
- Les 12 phrases changées ont été traduites dans les 6 dictionnaires (`src/i18n/*/dictionnaire.json`) pour éviter tout texte français résiduel dans les pages traduites (même réserve que les traductions existantes : écrites par Claude, à faire relire par un locuteur natif avant publication).
- Incident constaté en cours de session : une réécriture d'historique Git (`.git-rewrite/`, tous les hash de commit changés) exécutée ailleurs sur ce même dépôt a réinitialisé l'arbre de travail et effacé une première version de ces modifications de texte, pas encore commitée. Refaites à l'identique ensuite. **Aucune action Git n'a été prise ici** (conforme à l'interdiction d'utiliser reset/clean/checkout sans autorisation) ; signalé pour que Loïs sache qu'une session concurrente sur le même dossier peut faire perdre du travail non commité.
- Vérifié : `npm run build` et `npm test` dans `website-src/` — 0 erreur, 0 avertissement, 1068 entrées/langue, 0 segment non traduit.
- Pas fait (demandé par Loïs, pas commencé par prudence) : simulateur/laboratoire « plus réaliste » et allégé, effet 3D sur les transitions de page, langues supplémentaires au-delà des 7 actuelles — chacun touche soit à un moteur de calcul financier existant (2500 lignes), soit demande un vrai temps de traduction/relecture ; je préfère le faire posément plutôt que vite et mal.
- Rien commité ni publié.

## 2026-12-12 — Observabilité de la synchronisation (cahier 300 pages, chapitre 21)
- Nouveau cahier des charges archivé : `docs/history/cahiers/KALIX_Cahier_des_charges_300_pages.docx` (30 chapitres + 5 annexes). **Constat important :** le texte détaillé sous chaque titre de fiche (300 fiches) est un paragraphe générique identique recopié partout — seuls les titres sont spécifiques. Les titres restent une liste de sujets valable ; le contenu n'est pas un vrai cahier détaillé par fonctionnalité.
- Chapitre 21 « Synchronisation et multi-appareils » : la version du compte connue par l'appareil n'existait qu'en mémoire (effacée à chaque redémarrage) et rien n'indiquait quand la dernière synchronisation avait eu lieu. `services/cloud_sync_state.dart` la persiste par e-mail (SharedPreferences) ; la page Compte KALIX affiche maintenant « Dernière synchronisation : date, version » ou « Aucune synchronisation effectuée ».
- `flutter analyze` : 0 problème sur les fichiers modifiés. `flutter test` : 401 tests, tous verts.

## 2026-12-12 — Compte KALIX utilisable sur Mac/Linux/Windows + sécurité renforcée
- **Compte KALIX enfin accessible hors du web (ta demande : « connexion entre portable et PC du même compte ») :** sur Mac/Linux/Windows, la page affichait un simple message « vos données restent sur l'appareil » et le formulaire de connexion était invisible — le service utilisait `Uri.base.origin`, une notion propre au web, qui n'existe pas sur ces plateformes. Nouveau : `services/cloud_server_settings.dart` fixe une adresse de serveur par défaut (`kalix-app.loberquier.workers.dev`) utilisable sur toutes les plateformes, modifiable depuis l'app (icône serveur dans la page Compte KALIX) si l'adresse change un jour. **Pas testé en conditions réelles** : il faut que le serveur soit déployé pour de vrai (D1 créée) pour vérifier la connexion entre deux appareils.
- **Sécurité renforcée (trouvé en revue `/security-review`) :** le client faisait confiance au nombre d'itérations PBKDF2 renvoyé par le serveur sans aucune borne. Un serveur malveillant ou compromis pouvait répondre « 1 itération » pour casser le mot de passe hors ligne à grande vitesse. `kalix_cloud_service.dart` refuse maintenant toute valeur hors de la fourchette 200 000–5 000 000 (mêmes bornes que le serveur) avant de dériver la moindre clé.
- `flutter analyze` : aucune nouvelle erreur (63 problèmes pré-existants, aucun nouveau). `flutter test` : 401 tests, tous verts.
- Reste en attente d'autorisation : purge de l'historique Git pour le fichier de cache Wrangler contenant des données personnelles (voir `docs/KNOWN_ISSUES.md`, P0).

## 2026-12-12 — site : transitions de page natives + barre de progression (non publié)
- `website-src/src/assets/css/kalix.css` : `@view-transition { navigation: auto; }` (sous `prefers-reduced-motion: no-preference`) pour un vrai fondu/glissement natif entre les pages du site statique (multi-pages, sans framework). En-tête et pied de page nommés (`view-transition-name`) pour rester stables pendant la transition plutôt que de re-clignoter.
- Ajout d'une fine barre de progression en haut de l'écran (`#nav-progress`, `build.mjs` + `kalix.css` + `site.js`), avec son propre `view-transition-name` : elle continue visuellement d'une page à l'autre au lieu de réapparaître de zéro (effet « navigateur professionnel »).
- `website-src/src/assets/js/site.js` : écoute `pageswap` qui annule la transition et cache la barre (`skipTransition`) si « Réduire les animations » est actif ou si le système le demande déjà — cohérent avec le reste de l'accessibilité du site.
- Dégradation normale sur les navigateurs sans support (Safari/Firefox à ce jour) : navigation classique, sans erreur.
- Vérifié : `npm run build` et `npm test` dans `website-src/` (0 erreur, 1056 entrées/langue, 0 segment non traduit) ; navigation testée au navigateur (Chrome), barre et fondu visibles. Un message console `InvalidStateError: … Page already revealed` apparaît sur Chrome même sur une page minimale sans aucun code du projet — artefact connu du moteur, pas un bug introduit ici.
- Investigation faite sur « trop de questions » : ça vient très probablement du laboratoire de simulations (80 calculateurs financiers, `website-src/src/assets/js/sim/*.js`, ~2500 lignes) — chacun demande plusieurs champs avant un résultat. C'est volontaire et déjà bien construit (moteur testé, formules documentées) : je n'y ai rien changé pour l'instant, une modification mal faite casserait des calculs financiers.
- Reste à faire (demandes de Loïs, pas commencé) : alléger/condenser le texte de présentation, revoir l'ergonomie du laboratoire (valeurs par défaut, regroupement des champs) sans toucher aux formules, envisager d'autres langues (chaque langue ajoutée doit reprendre la méthode `src/i18n/` existante et sera, comme les 6 actuelles, à relire par un locuteur natif avant publication).
- Rien commité ni publié.

## 2026-12-12 — app macOS native + connexion bancaire mémorisée
- **macOS (vraie app, pas le web) :** le menu natif « Aller » et le menu du Dock pointaient vers les mauvais écrans depuis l'ajout de « Compte KALIX » (Cmd+1…0 décalés d'un cran pour Sauvegardes/Paramètres/Mon profil/Sécurité) — corrigé dans `AppDelegate.swift`. Les liens obsolètes « tena-budget.com » et « github.com/tena-budget » (Documentation, Signaler un problème) pointent maintenant vers le site et le dépôt réels.
- **Connexion bancaire → compte local :** elle était à refaire à chaque synchronisation (`_AccountPickerDialog` redemandé à chaque fois). Le choix est maintenant mémorisé sur la connexion (`BankConnection.linkedAccountId`) ; la synchronisation suivante est automatique, avec un bouton dédié pour changer de compte lié. Le nom réel de la banque s'affiche à la place de son identifiant technique.
- **Revue de sécurité (`/security-review`)** sur ces changements + le commit des comptes chiffrés (52b039c) : aucune vulnérabilité HIGH ; 1 MEDIUM confirmée (voir `docs/KNOWN_ISSUES.md`) — un fichier de cache Wrangler contenant des données personnelles (ville, FAI, empreinte TLS) a été commité par erreur dans `deploy/web-worker/.wrangler/cache/cf.json` (commit 52b039c, dépôt public). Ajouté à `.gitignore` ; la purge de l'historique Git doit être autorisée par Loïs avant toute nouvelle publication.
- `flutter analyze` : aucune nouvelle erreur. `flutter test` : 401 tests, tous verts.

## 2026-12-12 — mouvement de l'app
- `kalix_motion.dart` : transitions de page (fondu + glissement + zoom léger) et apparition des cartes (`TenaCard`), coupées si « réduire les animations ». Vérifié au navigateur : onboarding 4 étapes → tableau de bord, pas de questionnaire après rechargement.

## 2026-12-12 — fin de session
- Questionnaire en 4 étapes + bouton « J'ai déjà un compte KALIX » (web) ; logo prisme dans l'app/web ; `/api/status` + bandeau d'aide comptes ; section PWA/navigateurs sur la page Compatibilité du site ; `deploy/web-worker/make_pages_bundle.sh` (App + comptes pour Pages, `_worker.js`).

## 2026-12-12 — Compte KALIX dans l'app web + site plus animé (non commité)
- App : `kalix_cloud_service.dart` (PBKDF2+HKDF+AES-GCM, clé de secours, sessions en mémoire), page « Compte KALIX » (connexion, création, oubli, envoyer/récupérer la sauvegarde chiffrée, appareils, suppression), `BackupService.restoreFromJsonDetailed` (restauration sans fichier).
- Serveur : sel factice valide pour e-mail inconnu.
- Site : `lite.js` (sections repliées sur accueil/découvrir, paragraphes longs repliés, entrée en cascade des blocs, transitions de page renforcées), correction des bandes `section-alt` claires en thème sombre, prisme d'origine rétabli, lien « Ouvrir l'app » (APP_URL) sur l'accueil.

## 2026-12-12 — API de comptes chiffrés de bout en bout (serveur seulement)
- `deploy/web-worker/src/api.js`, `migrations/0001_comptes.sql`, `test/api.test.mjs` : inscription, connexion, sessions/appareils, synchro par blob chiffré avec versions (409 en cas de conflit), clé de secours, suppression. Liaison D1 dans `wrangler.jsonc`.

## 2026-12-12 — KALIX Web : l'application Flutter démarre dans le navigateur (phase 2, non commité)
- `PlatformInfo` (natif : `dart:io`, web : constantes) remplace `Platform.is*` ; fabrique SQLite web (WASM/IndexedDB) ; `sqflite_common_ffi_web`.
- Corrections trouvées à l'essai réel : formulaire d'ajout d'opération (FormatException « Montant illisible » à l'ouverture, ligne « , 0 ⌫ » du clavier absente) — vaut aussi pour le natif. Test de régression `test/widgets/transaction_quick_sheet_test.dart`.
- Build web sans CDN (`--no-web-resources-cdn`) : plus aucune ressource chargée depuis Google (moteur graphique, police) ; écran de chargement sombre ; avertissement « version web » à l'onboarding.
- Projet Worker : `deploy/web-worker/` (wrangler.jsonc, entêtes de sécurité dans `src/worker.js`), script `app/tool/build_web_worker.sh`.
- Site : page « KALIX Web » en 7 langues, carte d'accueil, lien configurable (`APP_URL`, vide = « Bientôt disponible »).

## 2026-12-12 — Sécurité : S1, S2, S5 (phase 1, non commité)
- `security_service.dart` : stockage injectable (`SecurityStorageBackend`), échec fermé (`SecurityStorageException`), code de secours haché, migration de l'ancien code en clair.
- `crypto_service.dart` : plus de clé éphémère silencieuse ; `KEYSTORE_NOT_CONFIGURED` si aucun trousseau.
- `main.dart`, `lock_screen.dart`, `backups_page.dart` : en cas d'erreur du trousseau, l'app reste verrouillée (« Réessayer ») et les actions sensibles sont refusées.
- Tests : `test/services/security_fail_closed_test.dart` (9), `test/helpers/memory_key_store.dart` ; 4 fichiers de tests existants installent désormais un trousseau en mémoire.
- Étude KALIX Web : `docs/WEB_APP_STUDY.md` (phase 0 : compilation web réussie, démarrage en échec).

## 2026-12-06 — Revue du catalogue fonctionnel (documentation seule, non commité)
- `docs/FUNCTIONAL_CATALOGUE.md` : les 160 domaines « NON VÉRIFIÉ » reçoivent un statut établi par lecture du code (`app/lib/`, `app/test/`, projets natifs, `installer/`), avec fichiers de preuve et note : **28 FAIT, 64 INCOMPLET, 7 CASSÉ, 61 ABSENT** ; synthèse chiffrée en tête du fichier.
- Constats principaux : opérations GoCardless enregistrées dans `bank_transactions` mais affichées par aucun écran ; `accounts_page.dart` (modifier/archiver un compte) inaccessible ; menu « Aller » macOS aux index décalés ; biométrie Android incompatible avec `FlutterActivity` ; installeur Windows pointant vers `tena_app/` ; paquets RPM et Flatpak invalides ; « Synchroniser » (menu Dock) affiche un faux succès.
- Aucun code modifié. `flutter test` relancé : 389 réussis, 0 échec.

## 2026-12-06 — Correction des 7 domaines « CASSÉ » du catalogue
- Android : `MainActivity` → `FlutterFragmentActivity` (exigé par `local_auth`).
- macOS : tags des menus « Aller » et Fichier alignés sur la liste `pages` de `main.dart` ; « Annuler/Rétablir » désactivés (pas de pile d'annulation) ; libellé « IA KALIX (analyse locale) » (menu et navigation).
- Synchronisation : le message « Synchronisation déclenchée » est remplacé par « pas encore disponible (en préparation) ».
- Windows : `build_windows.ps1` et `tena_budget.iss` pointent vers `app\` au lieu de `tena_app\`.
- Linux : `kalix.spec` installe le bundle complet ; manifeste Flatpak réécrit (`build-commands`, chemins relatifs au manifeste).
- Vérifié : `flutter analyze` 0 erreur et `flutter test` 389/389 sur une copie contenant uniquement ces corrections. Non vérifié : exécution sur Redmi/macOS, builds Windows (.iss), RPM et Flatpak.

## 2026-12-06 — Builds natifs débloqués (DEC-024)
- `flutter_llama` 1.2.1 retiré de `app/pubspec.yaml` (inutilisé dans `lib/`, bloquait macOS et Android) ; test d'inférence réelle archivé dans `docs/history/ai/`.
- Résultats : `flutter analyze` 0 erreur ; `flutter test` 389/389 ; `flutter build apk --release` et `flutter build macos --release` réussis. APK signé avec la clé de débogage (essais uniquement).

## 2026-12-06 — Catalogue fonctionnel
- Ajout de `docs/reference/KALIX_Catalogue_8000_Fonctions_Integral.docx` (catalogue cible fourni par Loïs) et de `docs/FUNCTIONAL_CATALOGUE.md` (analyse et tableau de suivi des 160 domaines, tous « NON VÉRIFIÉ » à ce jour).
- `docs/DECISIONS.md` : DEC-028 (dépôt public, choix de Loïs) ; DEC-027 (licence) marquée urgente.

## 2026-12-06 — Publication sur GitHub
- Dépôt public `github.com/loberquier841/kalix-`, branche `main` : commit `3d95c38` (import initial, 521 fichiers) fusionné avec le commit « Initial commit » créé par GitHub (README `# kalix-` remplacé par celui du projet) → `bdf76ed`. Aucune réécriture d'historique.

## 2026-12-06 — Préparation du dépôt `kalix-`
- Création de la structure `app/`, `connector/`, `installer/`, `website/`, `docs/` dans `/Users/loisberquier/kalix-repo` par copie (aucun fichier déplacé de `KALIX/`).
- Ajout de `CLAUDE.md`, `README.md`, `docs/DECISIONS.md` (DEC-013 à DEC-029), `docs/PUBLISHING_GIT.md`, `docs/history/` (archives).
- Tests rendus autonomes : fixtures dans `app/test/fixtures/`, test de packaging Windows indépendant du nom du dossier.
- Vérifications : `flutter analyze` 0 erreur, `flutter test` 391/391 dans `app/` ; aucun fichier > 2 Mo ; aucun motif de secret (seul résultat : la commande de recherche documentée dans PUBLISHING_GIT.md) ; simulation `git add -n` : 521 fichiers.

## 2026-12-06 — Rétablissement de la compilation (non commité)
- Restauration de l'API des comptes (`Account`, `AccountType`, `AccountBalance`, `AccountService`) depuis `b8f688c` ; abandon de la version qui ouvrait une base `kalix.db` séparée et non chiffrée.
- `main.dart` : import `flutter/services.dart` rétabli.
- `bank_provider_page.dart` : structure de classe réparée.
- Banque : constructeurs Powens / Enable Banking corrigés ; le registre refuse ces fournisseurs tant qu'aucune intégration réelle n'existe.
- Sécurité : `CryptoPairingService.registerPeer` rejette une clé publique qui n'est pas une clé Ed25519 de 32 octets.
- `UserPreferences` : constructeur non-const (valeur par défaut `DateTime.now()`).
- `secure_pairing_service.dart` : imports corrigés, modèle `PeerInfo` partagé.
- `mdns_service.dart`, `account_balance.dart`, `account_type.dart`, `account_balance_test.dart` déplacés dans `_archives/2026-12-06_avant_correction_compilation/retires_de_lib/`.
- Test d'audit de la clé privée adapté au chiffrement intégral de l'enregistrement.
- `pubspec.yaml` : `permission_handler` retiré (inutilisé, incompatible Flutter 3.47, bloquait Android).
- Résultat : `flutter analyze` 0 erreur ; `flutter test` 391/391.
- Builds natifs encore bloqués par `flutter_llama` 1.2.1 (macOS : téléchargement 404 ; Android : édition de liens Vulkan) — décision en attente.

## 2026-12-06 — Audit de reprise (aucune modification du code)
- Audit complet de `/Users/loisberquier/KALIX` (app Flutter `kalix/`, copie `tena_app/`, monorepo TypeScript, site, sauvegardes, artefacts).
- Constat : HEAD `8b39e8d` ne compile pas (265 erreurs) ; `b8f688c` est le dernier état compilable (322 tests réussis hors fichiers externes).
- Création de la documentation de reprise (première version dans `KALIX/kalix-repo-staging/`, désormais remplacée par ce dépôt).

## Historique antérieur (résumé depuis Git)
- 2026-11-29 `8b39e8d` — « Fix compilation » : ajout modules, préférences, synchro, IA locale, banque, nouvelle API Account (régression de compilation).
- 2026-11-22 `b8f688c` — Checkpoint local KALIX.
- Nov. 2026 — Mission 6 : transferts, import/export CSV, objectifs.
- Oct.–nov. 2026 — Lots 5 à 8 TENΛ Budget : SQLite v2, chiffrement, design doré, coffre local, onboarding.

## 2026-12-13 — site : correctif visuel (carte flottante qui recouvrait les chiffres du hero)
- Sur grand écran (≥1100 px), la carte flottante « Données locales » (`.float-card-b`, repositionnée en session « wow » du 2026-12-12) recouvrait partiellement le montant « Dépenses » du tableau de bord illustratif de l'accueil (vérifié dans le navigateur, capture avant/après). Cause : `bottom:34%; right:-30px` la plaçait au milieu du panneau au lieu de le laisser en dehors. Corrigé (`website-src/v2/assets/css/kalix-v2.css`) en la posant sous le panneau, symétrique à l'autre carte flottante (`bottom:-40px; right:-20px`), comme son pendant « Vacances d'été » déjà positionné sous le panneau à gauche. Pas de régression : masquée sous 640 px comme avant, testé 1440 px et 375 px (mobile) dans le navigateur, 0 recouvrement.
- Rebuild + rezip livré à Loïs (hors dépôt, aucun commit/push).

## 2026-12-13 — site : correctif SEO — hreflang absent + URLs sitemap incohérentes (objectif "être trouvé sur Google")
- Audit du site réellement en ligne (`https://kalix-site-presentation.pages.dev`, fetch direct) demandé par Loïs suite à une erreur « Impossible de récupérer le sitemap » dans Search Console. Constat : `sitemap.xml` en ligne est en fait bien formé (déclaration XML, espace de noms, 187 URLs, 0 `<loc>` vide, type MIME `application/xml`, 200 OK) — l'erreur de Search Console est probablement une erreur affichée avant le dernier déploiement, à revérifier dans Search Console (bouton « Nouvelle validation »), pas un bug de ce dépôt.
- Bug réel trouvé en creusant : **aucune page du site (dans les 8 langues) n'a jamais eu de balises `<link rel="alternate" hreflang="…">` dans `<head>`**. Cause : `website-src/build-all.mjs` appelait `build.mjs` (le générateur natif, qui sait écrire ces balises) sans jamais lui passer `SITE_URL` — seule la version `v2` (appliquée ensuite) recevait l'URL, et elle ne sait reconstituer que `canonical`/`og:url`, pas le hreflang réciproque. Résultat en production : 0 hreflang sur 187 pages, un vrai problème pour un site en 8 langues (Google ne peut pas relier les versions linguistiques entre elles).
- Corrigé : `build-all.mjs` lit maintenant `siteUrl` dans `v2/site.config.json` et le transmet en `SITE_URL` à `build.mjs`, qui génère alors nativement canonical + hreflang (9 balises/page : 8 langues + x-default) avec des URLs « propres » (`/pt/`, pas `/pt/index.html`).
- Deuxième incohérence corrigée par la même occasion : le sitemap généré par la couche `v2` listait les pages d'accueil en `/pt/index.html` alors que canonical/hreflang disent `/pt/`. `v2/build-v2.mjs` normalise maintenant ces URLs (suppression de `index.html` final) pour que sitemap et balises `<head>` soient identiques partout.
- Vérifié : rebuild complet, `sitemap.xml` validé par un parseur XML Python (187 URLs, 0 vide, bien formé), `node tests/verify.mjs` → 131 pages, 0 lien/ancre cassé. Hreflang vérifié présent et cohérent sur `index.html` (FR) et `pt/index.html` (9 balises chacun).
- Rien commité ni publié ; nouveau ZIP livré à Loïs pour republier en Production sur Cloudflare Pages (`kalix-site-presentation`) quand il le décide.

## 2026-12-13 (suite) — site : audit SEO complet demandé par Loïs, 3 bugs réels trouvés et corrigés
- Prise en charge autonome de l'audit sitemap/référencement complet demandé. Sweep systématique sur les 187 pages / 9530 liens internes du site final (pas seulement le dossier de pré-build), au-delà de ce que `tests/verify.mjs` couvre (qui ne valide que `dist/`, avant la couche `v2`).
- **Bug 1 — canonical/hreflang incorrects sur 8 pages (×7-8 langues)** : `kalix-web.html`, `planificateur.html`, `glossaire.html` (générées par `v2/build-v2.mjs`) et `comptes-transactions.html`, `budgets.html`, `epargne.html`, `statistiques.html`, `a-propos.html` (générées par `v2/pages.mjs`) sont toutes construites à partir du gabarit `faq.html` de chaque langue, mais leur `<head>` (canonical, hreflang, og:url) n'étaient jamais corrigés après copie — ces 35+ pages déclaraient toutes `faq.html` comme leur propre URL canonique. Corrigé avec une fonction `fixSelfRefs`/équivalent qui réécrit ces balises pour qu'elles pointent sur la page elle-même, dans les deux fichiers.
- **Bug 2 — liens morts (404) en polonais** : ces 8 mêmes pages n'existent pas encore en polonais (langue ajoutée plus tard, jamais étendue à ces générateurs). Le sélecteur de langue et le pied de page « Modules » de chaque page du site y renvoyaient quand même (`pl/budgets.html`, `pl/glossaire.html`, etc. — 404). Corrigé : le pied de page polonais renvoie désormais vers la version française (`../budgets.html`, convention déjà utilisée ailleurs sur le site pour le contenu resté en français), et l'option « Polski » est retirée du sélecteur de langue sur ces 8 pages précises (plutôt que d'atterrir sur une page française en cliquant « Polski », ce qui serait trompeur). Sweep final sur les 9530 liens internes du site : 0 lien cassé (contre 58 avant correction).
- **Bug 3 — hreflang totalement absent** (déjà corrigé plus tôt la même session, voir entrée précédente) : confirmé qu'il touchait les 187 pages avant correction, 0 après.
- Vérifié : sitemap.xml validé par un parseur XML (187 URLs, 0 doublon, 0 vide), 0 incohérence canonical/sitemap, `tests/verify.mjs` → 131 pages, 0 erreur, sweep de liens internes complet → 0 cassé.
- Rien supprimé, rien publié en Production. Nouveau ZIP livré à Loïs.

## 2026-12-13 (suite 2) — site : assistant FAQ local (sans IA) + effet 3D sur les cartes
- Demande de Loïs : réduire ce que les visiteurs doivent lire, et aller vers une sorte de « chatbot » plutôt que de les faire naviguer entre pages — en gardant la politique « 0 dépendance externe, 0 traceur » du site (pas d'appel à un service d'IA tiers).
- **Nouveau : assistant FAQ local** (`v2/assets/js/assistant.js` + `v2/assets/css/kalix-v2.css`). Bulle flottante présente sur les 187 pages (8 langues) : on tape une question, l'assistant cherche par mots-clés dans un index généré au build (`assets/faq-index.json`, 200 questions/réponses relues directement depuis les pages FAQ déjà traduites — rien d'inventé) et affiche la réponse directement dans la bulle, avec un lien vers la question complète. **Ce n'est pas une IA** : recherche locale par mots-clés, clairement indiqué dans l'interface (« pas d'IA, rien n'est envoyé »), pour ne jamais présenter une fonctionnalité comme autre chose que ce qu'elle est. Aucune requête réseau externe.
- Testé en direct dans le navigateur, en français et en anglais : correspondances exactes (« faut-il créer un compte » → bonne réponse + lien), repli correct quand aucune question ne correspond (renvoie vers la FAQ complète). Limite connue et assumée : certaines questions reformulées différemment peuvent matcher une question moins pertinente (recherche par mots-clés, pas de compréhension sémantique) — attendu et documenté, pas un bug.
- **Effet 3D léger au survol des cartes** (`kalix-v2.css`) : toutes les `.card`/`.rm-card` du site s'inclinent légèrement (perspective CSS) au survol, cohérent avec le reflet qui suit déjà la souris. Désactivé automatiquement sur tactile, au clavier, et si « Réduire les animations » est actif.
- Vérifié après ajout : `tests/verify.mjs` → 131 pages, 0 erreur ; sweep des liens internes du site final → 0 cassé.
- Sur « moins de pages » : plutôt que de supprimer des pages existantes (risqué juste après la mise en place du sitemap, et contraire à la règle du projet de ne rien supprimer sans archivage), l'assistant FAQ répond au même besoin en évitant la navigation entre pages pour les questions courantes.

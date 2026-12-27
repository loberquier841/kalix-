# Problèmes connus — vérifiés le 2026-12-06

Chaque entrée indique comment elle a été constatée. Priorité : P0 bloquant, P1 important, P2 dette.

## 2026-12-27 — Banque (ouvert)

- Corrigé dans le code : tous les comptes importés, déconnexion et suppression de compte effacées chez Bridge, message de la banque affiché, plus d'attente de 4 heures. Vérifié contre un Bridge simulé seulement.
- Deux opérations identiques (même jour, montant, libellé) sur un même compte n'en font qu'une.
- Un virement entre deux de tes comptes apparaît comme une dépense et un revenu.

## P0 — Ancien fichier de métadonnées encore téléchargeable sur GitHub (vérifié le 2026-12-26)
L'historique local et la branche `main` ne contiennent plus `cf.json`, mais GitHub sert toujours l'ancien commit à qui connaît son identifiant (métadonnées : ville, code postal, position, FAI). Aucune branche, aucune étiquette, aucun fork ne le référence. Options : (a) demander à GitHub Support la suppression des objets orphelins (rien de destructif côté dépôt, **recommandé**) ; (b) supprimer et recréer le dépôt ; (c) laisser. Aucune action lancée : décision de Loïs.

## P1 — Distribution (2026-12-27)
- Linux : paquets ARM64 seulement, rien pour les PC Intel ou AMD. Pas de version Windows. Pas d'iPhone hors compte Apple payant.
- APK signé avec la clé de test : une version signée autrement ne s'installera pas par-dessus.
- La page de téléchargement (`installer/download_page.sh`) n'est pas en ligne ; l'APK et le DMG dépassent la taille autorisée par fichier chez Cloudflare Workers.

## P1 — Automatisation (2026-12-27)
- `.github/workflows/publier.yml` n'est pas sur GitHub : il manque le droit `workflow` (`gh auth refresh -h github.com -s workflow`). Jamais exécuté.
- Secrets à poser une fois : `CLOUDFLARE_API_TOKEN`, `ANDROID_KEYSTORE_B64`, `ANDROID_KEY_PROPERTIES`.
- Banque automatique : seul le premier compte d'une banque est importé, et seulement pour le profil principal ; l'actualisation a lieu à l'ouverture de l'application, pas quand elle est fermée.

## P1 — Banque (2026-12-27)
- Le relais Bridge du serveur (`deploy/web-worker/src/bank.js`) n'a jamais parlé au vrai Bridge. « Déconnecter » n'efface pas l'accord côté Bridge, et supprimer son compte KALIX n'y efface pas l'utilisateur.
- Le parcours complet avec une vraie banque (Bridge, bac à sable) n'a jamais été fait : identifiants requis.
- La révocation de l'accord côté fournisseur n'est pas vérifiée en réel.
- Les lignes de la page « opérations bancaires » ne sont pas dans la sauvegarde (les opérations acceptées, elles, y sont).
- Pas de retour automatique vers l'application après l'accord (`kalix://bank-callback`), pas de rattachement de plusieurs comptes distants à une connexion, pas d'import PDF.

## Comptes, budgets (2026-12-27)
- L'historique des modifications n'est pas dans la sauvegarde.
- « Patrimoine » garde sa propre liste, séparée de « Comptes » : décision à prendre.

## Limites constatées (2026-12-27)
- Mac : un fichier ouvert avec KALIX alors que l'app est fermée (ou verrouillée) n'est pas repris après le lancement ; il faut le rouvrir.
- Mac : chaque reconstruction non signée fait redemander l'accès au trousseau.

## Limites constatées (2026-12-26)
- Les conversations IA n'ont pas de `userId` : elles sont communes à tous les profils et survivent à la suppression d'un profil.
- Les sauvegardes déjà faites d'un profil supprimé restent sur le disque.

## Corrigé (2026-12-16) — macOS : erreur -34018 du trousseau
Le trousseau « data protection » exige une signature avec équipe Apple ; l'app est signée ad hoc. Passage au trousseau de session. Limite : une app ad hoc change de signature à chaque build, macOS peut redemander l'accès au trousseau après une mise à jour.

## Corrigé (2026-12-16) — « Tout effacer » des notifications était sans effet
La page recalculait les alertes juste après l'effacement et les recréait. Les identifiants effacés sont désormais retenus (chiffrés).

## Corrigé (2026-12-16) — dates des relevés QIF inversées
Une date `05/12/2026` était importée au 12 mai. Les relevés QIF importés avant ce correctif peuvent contenir des opérations mal datées, à vérifier.

## Synchronisation automatique : limites (2026-12-16)

- Non synchronisés : règles de catégorisation, documents, réglages.
- Les catégories sont rapprochées par nom : en renommer une peut la faire apparaître en double sur l'autre appareil.
- Restaurer une sauvegarde redate les transactions restaurées : elles peuvent alors l'emporter sur des versions plus récentes de l'autre appareil.
- Une transaction purgée définitivement sur un appareil peut revenir depuis l'autre.
- En cas de modification des deux côtés, la plus récente gagne : dépend des horloges des appareils.
- L'adresse du principal est saisie une fois ; si la box lui donne une autre IP, il faut relier à nouveau (pas de découverte réseau).
- L'échange envoie toutes les transactions à chaque passage (limite de 50 Mo), pas seulement les nouveautés.

## Corrigé (2026-12-16) — étiquettes à l'import CSV
L'import relit la colonne `tags` / `étiquettes` de l'export. Une mise à jour par ID avec une colonne vide ou absente conserve les étiquettes en base.

## Atténué (2026-12-16) — lenteur sur une grosse base
`getTransactions` prenait 2,5 à 4 s pour 10 000 lignes ; le déchiffrement est désormais parallèle au-delà de 2 000 lignes (0,43 s mesuré sur Mac, debug). Reste à mesurer sur Android ; la liste n'est toujours pas paginée, et le web reste séquentiel.

## Corrigé (2026-12-16) — tests d'interface intermittents
`transactions_page_category_validation_test.dart` et `transactions_page_refund_test.dart` échouaient de temps en temps (`Bad state: No element`). Cause : le menu déroulant ne construit pas les catégories situées hors de l'écran de test (800×600), et les tests attendaient un délai fixe. Corrigé par un écran de test plus haut et une attente sur le chargement. Vérifié : 3 passages complets de `flutter test` de suite, tout vert. `accounts_page_initial_balance_test.dart` a échoué une fois sous charge et n'a pas été modifié : à surveiller.

## Corrigé — App : les remboursements étaient invisibles dans presque tous les totaux financiers (tableau de bord, prévisions, rapports, IA) (constaté et corrigé le 2026-12-16)
Après avoir trouvé et corrigé le même oubli dans `getAccountBalanceHistory` (entrée ci-dessous, code non utilisé), j'ai cherché partout ailleurs où `TransactionType.income`/`expense` sont comptés sans `refund` : le même oubli existait dans **quatre services réellement utilisés** par l'application : `finance_service.dart` (`getSummary`, `getSummaryForMonth`, `getSummaryForRange` — moteur du tableau de bord via `main.dart`, de l'assistant IA via `ai_tools.dart`, et de `finance360_service.dart`), `forecast_service.dart` (page Prévisions), `report_service.dart` (page Rapports, deux méthodes) et `ai_analysis_service.dart` (comparaison au mois précédent, utilisée par l'analyse IA/santé financière). Dans tous ces cas, un remboursement n'était ni compté en revenu ni en dépense : il disparaissait purement et simplement des revenus, du solde affiché, des prévisions et des rapports, alors que le solde réel du compte (`getAccountBalances`, correctement) l'inclut bien comme un revenu. Un utilisateur se faisant rembourser (assurance, retour produit...) aurait vu un solde de tableau de bord inférieur à son solde de compte réel, sans explication. Corrigé en traitant `refund` comme `income` partout où c'était manquant. Testé (4 nouveaux tests directs : `test/services/finance_service_test.dart`, `forecast_service_test.dart`, `ai_analysis_service_test.dart`, `analysis_services_test.dart`).

## Corrigé — App : `getAccountBalanceHistory` ignorait les remboursements, contrairement au solde courant (constaté et corrigé le 2026-12-16)
`DatabaseService.getAccountBalanceHistory` (exposé par `AccountService.history`, utilisé pour reconstruire le solde mois par mois d'un compte) ne traitait que `income`, `expense` et `transfer` ; `TransactionType.refund` — un type réellement sélectionnable dans le dialogue de transaction (`transactions_page.dart`) — n'était comptabilisé dans aucun des deux calculs. `getAccountBalances` (le solde courant affiché) compte bien un remboursement comme un revenu : un compte avec au moins un remboursement aurait donc affiché un solde courant différent de celui vers lequel converge son propre historique, un peu comme le double calcul déjà relevé sur le site (simulateur retraite). Trouvé en auditant systématiquement chaque méthode de calcul de solde. **Aucun écran n'appelle encore `AccountService.history` aujourd'hui** (confirmé par recherche dans `lib/`) : le bug n'a donc affecté personne, mais aurait été immédiatement visible au premier écran qui l'utiliserait (ex. un graphique d'évolution de solde). Corrigé en traitant `refund` comme `income` dans les deux boucles de la méthode. Testé (`test/services/database_service_test.dart`, groupe « getAccountBalanceHistory », 2 nouveaux tests : solde courant vs. historique, remboursement avant et dans la période affichée).

## Corrigé — App : les règles de validation d'une catégorie (montant max, note obligatoire) n'étaient appliquées que dans la saisie rapide (constaté et corrigé le 2026-12-15)
`Category.validationRules.validateTransaction` (montant min/max, note obligatoire, types autorisés) n'était appelé que depuis `transaction_quick_sheet.dart`. Le dialogue complet `_TransactionDialog` (`lib/pages/transactions_page.dart`), qui est le **seul** moyen de modifier une transaction existante (la saisie rapide ne sert qu'à l'ajout), appelait uniquement `_formKey.currentState!.validate()` (validateurs de champ génériques) puis enregistrait directement sans jamais consulter les règles de la catégorie. Un plafond de dépense par catégorie réglé par l'utilisateur pouvait donc être silencieusement contourné en modifiant une transaction plutôt qu'en la créant via la saisie rapide. Trouvé en évaluant le lot « Plafonds de dépenses » du cahier des charges (KALIX-F07801–07850). Corrigé en appelant la même validation dans `_save()` du dialogue complet, avec le même message d'erreur affiché en `SnackBar`. Testé (`test/pages/transactions_page_category_validation_test.dart`) : une transaction dépassant le plafond est refusée, le dialogue reste ouvert, rien n'est inséré en base.

## Corrigé (mitigation) — Site : l'assistant IA (moteur principal, WebGPU) répondait parfois en anglais sur une page non anglaise (constaté le 2026-12-16)
Capture envoyée par Loïs : sur la page française, question « tu peut me dire tous sur kalix en pro[fondeur] », l'IA a répondu entièrement en anglais malgré la consigne de langue dans le prompt. Reproduit en partie en testant en direct sur le site réel. Cause : le petit modèle (SmolLM2-360M) n'est pas fiable à 100 % pour suivre une consigne de langue, surtout sur une question large sans correspondance précise dans le contexte fourni — limite déjà documentée pour le modèle CPU de secours (voir ci-dessous), qui touche en fait aussi le moteur principal, dans une moindre mesure. **Pas une correction du modèle lui-même** (impossible, modèle trop petit) mais une protection ajoutée : la réponse de l'IA est maintenant vérifiée avant affichage (présence d'accents/caractères propres à la langue de la page) ; si elle ressemble à la mauvaise langue, elle est écartée et remplacée par la recherche classique, fiable, plutôt que montrée telle quelle. Testé en direct en console avec la vraie réponse anglaise reçue : correctement détectée et écartée ; une vraie réponse française correcte n'est pas affectée.

## P2 — Site : l'assistant IA en mode lent (sans WebGPU, ex. Firefox) ne fonctionne qu'en anglais (constaté le 2026-12-15, limitation volontaire)
À la demande de Loïs, un second moteur IA a été ajouté pour les navigateurs sans WebGPU (`Xenova/LaMini-Flan-T5-77M` via `@huggingface/transformers`, voir DEC-038). Testé en direct dans la console avant de livrer : sur une question en français avec contexte français, le modèle répond en anglais et ignore la consigne de langue (« The question is not clear from the context provided... »). Décision (documentée dans DEC-038) : ce mode n'est donc proposé que sur la page anglaise ; les 8 autres langues gardent la recherche par mots-clés sans IA en l'absence de WebGPU, plutôt que d'offrir une IA qui répond dans la mauvaise langue. **Pas un bug à corriger** mais une limite du petit modèle choisi, assumée et documentée ; à revoir seulement si un modèle aussi petit mais réellement multilingue devient disponible.

## Corrigé — Site : le titre de la page Assistant restait en français sur les 7 autres langues (constaté et corrigé le 2026-12-15)
Signalé indirectement par Loïs (« l'assistant doit être en français » — en fait l'inverse du problème : sur les pages non françaises, c'est le français qui restait affiché). Confirmé en testant `en/faq.html` : le widget de l'assistant lui-même (textes, placeholder) était bien en anglais, mais le titre « Posez votre question » et le texte d'intro juste au-dessus restaient en français, car les clés `"Posez votre question"` et `"L'assistant cherche directement dans tout le site et vous répond."` n'avaient tout simplement aucune entrée dans les dictionnaires de traduction de en/de/nl/es/pt/it/pl (seul le russe les avait). Confirmé que l'IA elle-même répond déjà correctement dans la langue de la page (testé en anglais : réponse en anglais) — ce n'était donc pas un bug de l'IA, juste ce titre statique. Corrigé en ajoutant la traduction dans les 7 langues manquantes (nombre de segments non traduits : passé de 11 à 9 par langue). Revérifié en direct : le titre s'affiche maintenant en anglais sur `en/faq.html`.

## Corrigé — Site : le bouton Fermer de l'assistant ne fermait jamais le panneau (constaté et corrigé le 2026-12-15)
Signalé par Loïs (« trop de truc qui bug »), trouvé en auditant systématiquement le site déployé. Dans `v2/assets/css/kalix-v2.css`, `.kx-ask-panel { display:flex; ... }` écrasait l'attribut `hidden` que le bouton Fermer pose (`panel.hidden = true` dans `assistant.js`) : la régle CSS explicite l'emportait sur la règle UA par défaut `[hidden]{display:none}`, donc le panneau restait visible quoi qu'il arrive — vérifié en déclenchant le clic directement en JavaScript (`btn.click()`), sans effet. Corrigé en ajoutant `.kx-ask-panel[hidden] { display:none; }`, à l'identique du correctif déjà en place pour la recherche du site (`.gs-overlay[hidden]`). Revérifié en direct : le bouton ferme bien le panneau.

## Corrigé — Site : la recherche du site ne trouvait aucun simulateur par son nom (constaté et corrigé le 2026-12-15)
Trouvé en auditant systématiquement le site : chercher « retraite » renvoyait « Aucun résultat » alors qu'un simulateur « Retraite : capital nécessaire » existe bien (laboratoire.html). Cause : l'index de recherche (`assets/search-index.json`, généré par `v2/build-v2.mjs`) n'indexe que le `<title>`, la description et les `<h2>`/`<h3>` statiques de chaque page HTML — les 80 simulateurs sont une liste de données JS (`src/assets/js/sim/cat-*.js`) générée au moment où le visiteur ouvre `laboratoire.html`, donc invisible à la génération de l'index. Confirmé que les mots génériques de catégorie (« crédit », « épargne », « budget ») trouvaient des résultats par accident (mentionnés dans le texte des pages statiques), mais pas les noms précis de simulateurs (« retraite », « immobilier »…). Corrigé en extrayant les 80 noms de simulateurs depuis les fichiers `cat-*.js` et en les ajoutant aux mots-clés de l'entrée `simulateur.html` en français uniquement (les simulateurs eux-mêmes ne sont pas traduits). Revérifié en direct : « retraite » retrouve maintenant le simulateur.

## P2 — Site : un simulateur peut afficher deux montants « manque » légèrement différents (constaté le 2026-12-15)
Repéré en testant en direct le simulateur « Retraite : capital nécessaire » (`laboratoire.html#/retraite-capital`) avec âge actuel = 45 : la phrase d'analyse en haut annonce « (manque 181 340 €) » tandis que la carte détaillée juste en dessous affiche « MANQUE : 181 327,89 € » — un écart de 12 € entre les deux, trop grand pour être un simple arrondi d'affichage. Dans `src/assets/js/sim/cat-pro.js`, la phrase et la carte semblent calculer l'écart par deux chemins différents plutôt que de partager une seule valeur. **Pas corrigé** : je n'ai audité en profondeur qu'un seul des 80 simulateurs ; avant de corriger, il faudrait vérifier si ce calcul en double existe ailleurs, pour corriger une fois pour toutes plutôt que simulateur par simulateur.

## Corrigé — App : `SecurePairingService` (appairage d'appareils Wi-Fi local) était cassé dès le premier appel (constaté et corrigé le 2026-12-15)
Fonctionnalité jamais appelée nulle part (`lib/`, `test/`), donc jamais remarquée, mais pas seulement incomplète — réellement cassée : (1) `static final instance = SecurePairingService.instance` se référence lui-même, débordement de pile à la première lecture ; (2) le code d'appairage était la chaîne littérale `"100000 + 435201"` (concaténation au lieu d'une addition), pas un nombre ; (3) ce code était stocké dans un magasin (`kalix_pairing_code_$userId`) que `CryptoPairingService.registerPeer` ne consulte jamais (lui lit `LocalSyncService`, magasin `kalix_pairing_codes_$userId`) — la vérification aurait donc toujours échoué même sans les bugs 1 et 2 ; (4) `completePairing` enregistrait systématiquement une clé publique Ed25519 vide, que `registerPeer` rejette (32 octets attendus) ; (5) `completePairing` ne transmettait l'utilisateur à aucun des deux appels, utilisant toujours `AppScope.activeUserId` même si le code avait été généré pour un autre utilisateur. Trouvé en évaluant la piste d'une synchronisation Wi-Fi locale (sans serveur) demandée par Loïs. Corrigé : code d'appairage et sa vérification délégués entièrement à `LocalSyncService` (un seul magasin), `completePairing` exige désormais la vraie clé publique distante et un `userId` explicite. Testé de bout en bout avec une vraie paire de clés Ed25519 (`test/connect/secure_pairing_service_test.dart`). Reste à faire avant toute synchronisation réelle : écran d'appairage (QR code), découverte réseau, transport des données, résolution de conflits — rien de tout cela n'existe encore.

## Corrigé — App : le code de secours n'avait aucune limite de tentatives, contrairement au PIN (constaté et corrigé le 2026-12-15)
Dans `lib/pages/lock_screen.dart`, `_unlockWithBackupCode()` appelait `verifyBackupCode` sans jamais consulter ni alimenter le compteur d'échecs/la temporisation ajoutés pour le PIN (KALIX-F00401–00450) : un attaquant avec accès physique à l'appareil pouvait essayer le code de secours indéfiniment, sans délai, en contournant totalement la protection anti-force-brute du PIN. Trouvé en revérifiant le catalogue fonctionnel (KALIX-F00901–00950, déjà noté « sans limitation de tentatives »). Corrigé en faisant partager au code de secours le même compteur et la même temporisation persistée que le PIN (`SecurityService.recordFailedPinAttempt`/`resetFailedPinAttempts`) : un échec sur l'un verrouille aussi l'autre. Testé (`test/security_flow_test.dart`) : 4 codes faux successifs, puis un 5e qui déclenche la temporisation et ferme le dialogue ; vérifié que le bon PIN ne contourne pas ce verrouillage partagé.

## Corrigé — Site : l'assistant IA (bêta) ne pouvait pas du tout se télécharger une fois déployé, CSP trop stricte (constaté et corrigé le 2026-12-15)
Signalé par Loïs après déploiement réel (« ça marche pas, impossible de télécharger »). La CSP ajoutée pour WebLLM (`src/cloudflare/_headers`) autorisait `esm.run`, `cdn.jsdelivr.net` et les domaines Hugging Face, mais pas `raw.githubusercontent.com` : confirmé en reproduisant sur le site déployé (`kalix-site-presentation.pages.dev`) et en lisant la console — violation CSP exacte sur `connect-src` au moment de charger le fichier WASM du moteur (`.../mlc-ai/binary-mlc-llm-libs/.../*.wasm`, hébergé sur GitHub, pas sur Hugging Face). Corrigé en ajoutant `https://raw.githubusercontent.com` et `https://*.githubusercontent.com` à `connect-src`, et `'wasm-unsafe-eval'` à `script-src` par précaution (compilation WebAssembly sous CSP stricte). **Revérifié sur le site réellement déployé après redéploiement par Loïs** : téléchargement du modèle à 100 % et réponse IA correcte, ancrée et sourcée sur une vraie question. Un piège rencontré en revérifiant : le service worker (`pwa.js`) avait mis en cache l'ancienne CSP, donnant l'impression que le correctif ne marchait toujours pas — un rechargement complet (vidage du cache/service worker) a confirmé que le serveur servait bien la bonne CSP.

## Corrigé — Site : l'assistant IA (bêta) pouvait rester bloqué indéfiniment sur une question hors contexte (constaté et corrigé le 2026-12-15)
Dans `website-src/v2/assets/js/assistant.js`, `aiAnswer()` n'avait aucun délai limite sur l'appel au modèle local (`aiEngine.chat.completions.create`) : si la génération ne se terminait jamais (ou prenait très longtemps), l'indicateur de saisie restait affiché sans fin, sans aucun recours pour le visiteur. Constaté en testant en direct : une question volontairement hors sujet (« Quel temps fait-il à Paris ? ») est restée bloquée plus de 40 secondes sans réponse ni erreur visible. Corrigé en ajoutant un délai limite de 20 s qui bascule automatiquement sur la recherche classique par mots-clés si le modèle ne répond pas à temps. Revérifié en direct après correctif : la même question bascule proprement sur l'honnête « aucune réponse trouvée » à l'expiration du délai.

## P2 — Site : l'assistant IA (bêta) peut être lent (10–20 s) et parfois grammaticalement maladroit (constaté le 2026-12-15)
Le modèle utilisé (`SmolLM2-360M-Instruct`, choisi pour sa petite taille de téléchargement) est volontairement minimal. Constaté en testant en direct : une réponse sur la confidentialité des données bancaires était correcte sur le fond (bien ancrée dans le contenu réel du site) mais contenait une phrase grammaticalement incohérente en fin de réponse ; une question sans contexte pertinent a mis plus de 10 s à produire une réponse. Pas un bug à proprement parler — limite assumée et documentée dans DEC-038, communiquée au visiteur par le badge « IA (bêta) — vérifiez les informations importantes » plutôt que cachée. Pas corrigé : améliorer la qualité nécessiterait soit un modèle plus gros (téléchargement plus lourd, contredit la demande explicite de ne pas ralentir le site), soit un prompt système affiné — à réévaluer si les retours d'usage réel le justifient.

## Corrigé — App : icône Android coupée par le masque de certains launchers, dont HyperOS/MIUI (constaté et corrigé le 2026-12-15)
`android/app/src/main/res/` ne contenait aucune icône adaptative (`mipmap-anydpi-v26/` absent) : seule l'image plate `ic_launcher.png`, dessinée pour remplir tout le cadre carré sans marge. Depuis Android 8, le launcher applique son propre masque (cercle, « squircle », larme…) à cette image ; sans zone de sécurité (33 % de marge recommandée), les pointes de l'hexagone du logo étaient rognées — visible notamment sur HyperOS/MIUI (Redmi Note 14 5G, cible de validation prioritaire d'après `CLAUDE.md`). Signalé par Loïs (« l'icône est moche »). Corrigé en ajoutant une vraie icône adaptative : fond uni séparé du premier plan (le même hexagone que `website/favicon.svg`, recentré avec 33 % de marge), générée pour les 5 densités. Vérifié par simulation du masque circulaire le plus sévère (aucune coupure) et par un build APK réel.

## Corrigé — App : faille de sécurité, la temporisation du PIN se réinitialisait en redémarrant l'app (constaté et corrigé le 2026-12-14)
Dans `lib/pages/lock_screen.dart`, le compteur d'échecs du PIN (`_failedAttempts`) et l'échéance de temporisation (`_lockoutUntil`) n'étaient que des champs d'état du widget, jamais persistés. Conséquence concrète : après 5 tentatives de PIN erronées (temporisation de 5 s, puis 15 s, puis 60 s), il suffisait de fermer puis rouvrir l'application pour que le compteur reparte de zéro — rendant la temporisation inefficace contre une attaque par force brute avec accès physique à l'appareil. Trouvé en lisant le code de l'écran de verrouillage. Corrigé en déplaçant le compteur et l'échéance dans `SecurityService` (`getFailedPinAttempts`, `recordFailedPinAttempt`, `resetFailedPinAttempts`), persistés dans le même trousseau sécurisé que le PIN. Testé avec un scénario qui recrée l'écran (simulant un redémarrage) et vérifie que la temporisation reste active (`test/security_flow_test.dart`).

## Corrigé — App : un import CSV vers un second compte réassignait silencieusement tout au compte « default » (constaté et corrigé le 2026-12-14)
Dans `lib/pages/import_csv_page.dart`, `_executeImport()` reconstruit chaque `PreparedTransaction` pour y appliquer la catégorisation automatique (`TransactionRuleService`), mais recréait l'objet sans copier `accountId`, `transferAccountId` ni `isReconciled` — ces champs retombaient donc à leurs valeurs par défaut (`'default'`, `null`, `false`). Conséquence concrète : importer un relevé CSV avec une colonne « account » pointant vers un vrai second compte (ex. un Livret A) créait quand même toutes les transactions sur le compte principal, sans aucun message d'erreur. Trouvé en lisant le code autour d'un autre correctif bancaire, confirmé par un test qui échoue sans le correctif et passe avec (`test/pages/import_csv_account_test.dart`). Corrigé en copiant les trois champs depuis la ligne préparée d'origine.

## P2 — Site : l'assistant local peut classer une réponse hors sujet au-dessus de la bonne (constaté le 2026-12-15)
Dans `website-src/v2/assets/js/assistant.js`, la pondération par mot (`weights()`, inspirée d'IDF) et la racinisation approximative (`stem()`) peuvent faire gagner à une réponse plus longue mais hors sujet un score supérieur à la réponse réellement pertinente. Constaté en testant en direct : la question « Est-ce que mes données bancaires sont sécurisées ? » fait remonter en premier un article du tutoriel « Construire un premier budget » (qui contient incidemment le mot « bancaires »), alors que la bonne réponse (« Vos données sont les vôtres », sur la confidentialité) n'apparaît qu'en seconde position (« Autre possibilité »). Pas corrigé : nécessiterait de revoir la formule de score (poids relatif longueur de réponse / correspondance dans la question vs la réponse), hors du périmètre de la session en cours (effets visuels).

## Corrigé — Site : mots vides manquants pour 7 langues sur 9 dans l'assistant local (constaté et corrigé le 2026-12-14)
Le correctif ci-dessous (même fichier) n'avait ajouté la table `STOP` qu'en français et anglais ; pour de/nl/es/pt/it/pl/ru, `STOP[lang] || STOP.fr` retombait sur la liste française, donc le même bug (réponse confiante mais fausse sur une phrase polie ou grammaticale) restait présent dans 7 langues sur 9. Trouvé en relisant le code après une demande d'amélioration générale du site. Corrigé en ajoutant une liste de mots vides par langue. Testé en direct en polonais (politesse → honnête « aucune réponse trouvée » ; vraie question → bonne réponse).

## Corrigé — Site : l'assistant local répondait faux avec confiance sur de vraies questions (constaté et corrigé le 2026-12-14)
Dans `website-src/v2/assets/js/assistant.js`, deux catégories de mots sans contenu réel (politesse : « merci », « beaucoup », « bonjour »… ; mots grammaticaux français : « est », « que », « mes », « sont », « part »…) étaient traitées comme des mots de recherche normaux. Conséquence constatée en testant des phrases réelles : « merci beaucoup » faisait matcher la section statistiques du tableau de bord (à cause du mot « beaucoup », présent dans sa réponse), sans aucun avertissement d'incertitude ; « est-ce que mes données bancaires sont envoyées quelque part ? » renvoyait la même section statistiques (score 25,7) au lieu de la bonne réponse « Où vont les données ? » (score 12,9) — les mots grammaticaux de la question avaient plus de poids que les vrais mots-clés. Un visiteur posant une vraie question sur ses données pouvait recevoir une réponse hors sujet, présentée comme fiable. Corrigé en retirant ces mots avant la recherche (nouvelle liste `STOP`, français et anglais).

## Corrigé — Site : blocs figés en position « pas apparue » sur tablette/mobile, toutes pages (constaté et corrigé le 2026-12-14)
Dans `website-src/v2/assets/css/kalix-v2.css`, la règle `@media (max-width:820px){ .kx-rise.kx-d1,.kx-rise.kx-d2 {...} }` avait exactement la même spécificité CSS que la règle marquant un élément comme « apparu » après son animation de défilement (`.kx-rise.kx-in`), et venait après elle dans le fichier : elle l'emportait donc toujours sur écran ≤ 820 px, même une fois l'animation censée terminée. Conséquence concrète constatée : sur `de/fonctionnalites.html` en largeur tablette (768 px), le titre « Die fünf Status » restait bloqué décalé et réduit, chevauchant le badge de statut qui suit — illisible. Le même mécanisme touche environ deux blocs sur trois (titres, cartes, FAQ…) sur toutes les pages du site, dans les 9 langues, à ces largeurs. Trouvé en auditant visuellement une page à largeur tablette dans le navigateur. Corrigé en limitant la règle aux éléments pas encore apparus (`:not(.kx-in)`).

## Corrigé — Site : l'assistant local ne répondait jamais en russe ni en polonais (constaté et corrigé le 2026-12-13)
Dans `website-src/v2/assets/js/assistant.js`, la question tapée par le visiteur était découpée en mots avec une regex n'acceptant que les lettres latines (`a-z` + quelques accents français/allemands). En russe (alphabet cyrillique) et en polonais (lettres `ł ń ś ć ż ź ą ę`), aucun mot exploitable n'était produit : l'assistant répondait systématiquement « aucune réponse trouvée », sans erreur visible, quelle que soit la question — un visiteur russophone ou polonophone ne pouvait obtenir aucune réponse de l'assistant depuis sa création. Trouvé en testant une vraie question en russe dans le navigateur lors de l'ajout de cette langue. Corrigé en remplaçant la regex par une classe Unicode générique (`\p{L}\p{N}`, toute lettre/chiffre de n'importe quelle langue). Les libellés propres de l'assistant (bulle, placeholder) manquaient aussi pour le polonais, qui retombait silencieusement sur le français : ajoutés en même temps que ceux du russe.

## Corrigé — Carte « Prévisions de fin de mois » jamais câblée (constaté le 2026-12-13, corrigé le 2026-12-15)
`OnboardingPage` propose la carte `forecast` (« Prévisions de fin de mois ») au questionnaire de démarrage, et l'enregistre dans `UserProfile.dashboard.visibleCards`. Depuis le 2026-12-13, `DashboardPage` (`lib/main.dart`) appliquait bien ce choix pour `spending`, `alerts`, `goals` et `recent-transactions` — mais aucune section du tableau de bord ne correspondait à `forecast` : la réponse était enregistrée sans aucun effet, quel que soit le choix de l'utilisateur. Corrigé (KALIX-F07651–07700) en ajoutant une vraie section « Prévisions de fin de mois » au tableau de bord, réutilisant le même moteur que la page Statistiques (`StatisticsService.projectMonth` : extrapolation sur la moyenne journalière du mois sélectionné, aucune projection inventée pour un mois non commencé). Testé (`test/dashboard_personalization_test.dart`) : la carte apparaît quand `forecast` est choisi, disparaît sinon.

## Méthode de test — un appel async hors `runAsync()` bloque le test sans erreur claire (constaté le 2026-12-13)
Deux tests écrits ce jour-là (`bank_transactions_review_page_test.dart`, `transactions_page_duplicate_test.dart`) sont restés bloqués plusieurs minutes, sans aucun message d'erreur avant l'expiration du délai : la cause était un appel direct à `DatabaseService`/`AccountService` (vrai I/O asynchrone) placé **après** les interactions `tester.tap()`/`tester.pump()` mais **hors** d'un bloc `tester.runAsync()`. Ce risque était déjà documenté pour l'affichage initial d'une page ; il s'applique identiquement à toute vérification faite après une interaction. Règle à appliquer systématiquement : tout appel réel à la base de données ou à un service, où qu'il se trouve dans un test de widget, doit être enveloppé dans `tester.runAsync()`.

## P0 — Données personnelles commitées dans l'historique Git public (constaté le 2026-12-12, revue `/security-review`)

**Revérifié le 2026-12-27** : aucun fichier sensible (cf.json, .env, clés, bases) dans les références locales, aucun motif de clé dans leur historique. Reste l'ancien commit servi par GitHub. Demande prête à envoyer par Loïs (support.github.com, sujet « Remove cached sensitive data ») :

> Repository loberquier841/kalix-: the file deploy/web-worker/.wrangler/cache/cf.json in commit 52b039c contained personal metadata. It has been removed from all branches. Please purge the orphaned commit and cached views.

`deploy/web-worker/.wrangler/cache/cf.json` (cache local de `wrangler`, commit `52b039c`) contient des métadonnées réelles d'une requête Cloudflare : ville, code postal, latitude/longitude, FAI (Orange S.A.), aléa TLS et une empreinte JA3/JA4. Le dépôt `github.com/loberquier841/kalix-` est **public** : ce fichier y est lisible par tout le monde.

Fait le 2026-12-12 : `.wrangler/` ajouté à `.gitignore` (évite toute nouvelle fuite). **Pas fait, en attente d'autorisation de Loïs** : le fichier est encore présent dans l'historique du dépôt public ; il faut soit (a) `git rm --cached` + commit (le retire du futur mais reste lisible dans les anciens commits), soit (b) une réécriture d'historique (`git filter-repo`) puis `push --force` pour l'effacer réellement — opération destructive sur un dépôt déjà poussé, qui ne doit être lancée qu'avec l'accord explicite de Loïs pour cette opération précise (règle CLAUDE.md).

## ✅ RÉSOLU le 2026-12-06 (non commité) — compilation rétablie
`flutter analyze` : 0 erreur, 0 avertissement (59 remarques « info ») ; `flutter test` : 391 réussis, 0 échec.
Corrections : import `flutter/services.dart` dans `main.dart` ; `models/account.dart` et `services/account_service.dart` restaurés depuis `b8f688c` (la nouvelle version ouvrait une seconde base `kalix.db` non chiffrée et sans isolation `userId`, et dépendait d'`equatable` absent) ; accolade en trop dans `bank_provider_page.dart` ; constructeurs Powens/Enable Banking ; `UserPreferences` non-const ; imports de `secure_pairing_service.dart` et doublon `PeerInfo` ; validation de la clé publique Ed25519 dans `CryptoPairingService.registerPeer` (une clé malformée était acceptée) ; le registre bancaire refuse Powens/Enable Banking (`UnsupportedError`) faute d'intégration réelle.
Fichiers sortis de `lib/` (conservés) : `_archives/2026-12-06_avant_correction_compilation/` (copie intégrale avant modification + `retires_de_lib/`).

## P1 — APK release signé avec la clé de débogage
`app/android/app/build.gradle*` : `signingConfig = signingConfigs.getByName("debug")` et `applicationId = "fr.tena.tena_budget"`. L'APK convient aux essais sur le Redmi, pas à une publication (clé de release hors Git à créer, DEC-025 pour l'identifiant).

## RÉSOLU (2026-12-06) — Les builds natifs échouaient à cause de `flutter_llama` 1.2.1
- Résolution : `flutter_llama` retiré (DEC-024). `flutter build apk --release` → `app-release.apk` 64,9 Mo ; `flutter build macos --release` → `KALIX.app` 58,1 Mo. Builds réussis, application non encore lancée ni testée manuellement.
- `flutter build macos --debug` : échec de `pod install`, le plugin télécharge des binaires llama.cpp depuis gitlab.com → **HTTP 404**.
- `flutter build apk --debug` : échec de l'édition de liens de `libggml-vulkan.so` (symboles `*_len` indéfinis, NDK 28).
- `flutter_llama` n'est utilisé que par `test/services/ai/local_ai_real_inference_test.dart` (aucun code de `lib/`).
- (Historique) Décision proposée : retirer temporairement `flutter_llama` (l'IA reste en mode outils déterministes) et réévaluer le runtime (version corrigée, `llama_cpp_dart`, ou autre) lors de la phase IA.
- `permission_handler` 10.x (embedding v1, inutilisé) a été retiré du pubspec : il bloquait aussi le build Android.

### Constats faits pendant la correction
- `AppScope.activeUserId` est une constante `'primary'` : la branche `_initialUserId == null` de `main()` n'est jamais prise (code mort, sans effet de sécurité car le repli en clair reste désactivé).
- `bank_provider_page.dart` affichait pour GoCardless « Déjà testé et opérationnel avec GoCardless sandbox » : affirmation non vérifiée. **Corrigé le 2026-12-13** : le texte dit maintenant l'état réel (code testé en bac à sable simulé, jamais essayé avec un vrai compte).
- `PowensBankProvider` / `EnableBankingProvider` ne contenaient aucune logique propre au fournisseur (façades du protocole GoCardless). **Powens a maintenant un connecteur réel** (DEC-035, `connector/bin/server_powens.dart`) ; `EnableBankingProvider` reste une façade non instanciée.
- `lib/connect/` n'est importé par aucun écran.

## (historique) P0 — La compilation était cassée au commit `8b39e8d` (HEAD)
Constat : `flutter analyze` dans `kalix/` → 335 problèmes dont **265 erreurs** ; `flutter test` → 193 réussis, 29 échecs (27 fichiers de test qui ne compilent pas).
Le commit précédent `b8f688c` (extrait par `git archive` dans un dossier temporaire) : **0 erreur dans `lib/`**, 322 tests réussis, 7 échecs tous liés à l'extraction partielle (fichiers hors `kalix/` absents). Le commit intitulé « Fix compilation » (147 fichiers, +15 835 lignes) a introduit la régression.

Causes racines identifiées :
| Fichier | Erreurs | Cause |
|---|---|---|
| `lib/main.dart` | 90 | `import 'package:flutter/services.dart'` supprimé (LogicalKeyboardKey, MethodChannel, HapticFeedback) |
| `lib/pages/accounts_page.dart`, `banking_page.dart`, `transactions_page.dart`, `services/database_service.dart` | 93 | Modèles `Account`, `AccountBalance`, `AccountType` et `AccountService` réécrits avec une API incompatible (`getAccounts`, `getBalances`, `create`, `update`, `transactionsFor`, `AccountException`, `balance.account` disparus) |
| `lib/pages/bank_provider_page.dart` | 18 | Classe `State` tronquée (code incomplet, `build` manquant) |
| `lib/services/banking/powens_bank_provider.dart`, `enable_banking_bank_provider.dart`, `bank_provider_registry.dart` | 8 | Directive `import` après déclarations, paramètre `baseUrl` dupliqué, `Client` non importé |
| `lib/connect/discovery/mdns_service.dart` | 13 | Paquet inexistant `mdecrypt`, imports erronés, `Color` sans import Flutter |
| `lib/connect/pairing/secure_pairing_service.dart` | 15 | Imports au format invalide `package:kalix.services.x.dart` |
| `lib/services/configuration_service.dart`, `models/user_preferences.dart` | 3 | Valeurs `const` invalides (`DateTime` dans un constructeur const) |
| Tests (`account_*`, `banking_page_test`, `v13_*`) | 25 | Suivent la nouvelle API Account incomplète |

Corrigé le 2026-12-06 (voir section RÉSOLU ci-dessus).

## Contourné — Le modèle IA de 491 Mo est suivi par l'ancien dépôt Git
Dans `KALIX/` (remote `tena-budget`), le fichier GGUF est dans le commit `8b39e8d`, ce qui empêche de pousser cet historique sur GitHub. Le dépôt `kalix-` est donc créé neuf, sans ce fichier (DEC-023, `.gitignore`).

## P1 — Systèmes de configuration et de modules non branchés
`UserPreferences`, `ConfigurationService`, `QuestionnaireState`, `KalixModule`, `EventBus`, `ModuleRegistry` existent mais **ne sont importés nulle part** hors de leurs propres fichiers (un seul test : `module_registry_test.dart`). `ConfigurationProvider` n'existe pas.
- `ModuleRegistry._rollback()` n'est jamais appelé : la doc promet un retour arrière en cas d'échec qui n'existe pas.
- `EventBus.on()` crée un `StreamController` par abonnement sans jamais le retirer (fuite) ; pas de typage des événements.
- `ConfigurationService.updatePreferences()` appelle `savePreferences()` sans `await` (erreurs perdues).
- Le questionnaire réel est `pages/onboarding_page.dart`, indépendant de `QuestionnaireState`.

## P1 — Identité incomplète
- Android : `applicationId` et `namespace` = `fr.tena.tena_budget` (cible `fr.kalix.kalix`).
- Classes `TenaBudgetApp`, `TenaHome`, thème `tena_*`, clés `tena_pin`, marqueur de chiffrement `tena1:` : à conserver pour la compatibilité des données (renommage d'affichage uniquement).
- `release/` contient des builds nommés « TENA Budget », produits depuis `tena_app/`.
- Release Android signée avec la clé **debug** (`signingConfig = debug`).

## P1 — IA locale non opérationnelle
`LocalAiService.installModel()` simule une progression puis revient à `notInstalled` ; `flutter_llama` a été retiré (DEC-024) ; aucun runtime LLM n'est intégré. Les réponses viennent des outils déterministes (`ai_tools.dart`). Le comportement est honnête mais la barre de progression simulée peut induire en erreur.

## P1 — Banque
**Bridge** (DEC-037, fournisseur de référence depuis le 2026-12-14, remplace Powens DEC-035) a un connecteur réel (`connector/lib/bridge_client.dart`, `bin/server_bridge.dart`), construit à partir de la documentation officielle (docs.bridgeapi.io, lue le 2026-12-14) et **testé réellement** contre le sandbox Bridge de Loïs : 6 comptes et 182 transactions lus après connexion à Demo Bank. Reste non vérifié : le parcours complet app Flutter → connecteur local hébergé → Bridge, jamais lancé dans l'interface (seul le client Dart a été exercé directement). Powens garde son connecteur (testé uniquement en HTTP simulé, jamais avec un vrai compte — l'inscription développeur n'a jamais abouti) et reste disponible dans le code si besoin. Enable Banking : code incomplet (ne compile pas), aucun connecteur réel actif.

## Synchronisation — état au 2026-12-26
La synchro Wi-Fi (`linked_sync_service.dart`) a un transport chiffré, un journal, la détection de conflits, les suppressions définitives propagées, et retrouve le principal si son adresse change. Testée entre deux instances sur une même machine seulement : **jamais entre deux appareils réels**.
Limites : découverte par diffusion bloquée sur certains réseaux (et non testée sur iOS, qui exige une autorisation d'Apple pour la diffusion) ; restaurer une sauvegarde contenant une transaction purgée la fera supprimer à la synchro suivante ; les transactions référencent leur catégorie par nom ; aucune indépendance de plateforme à corriger trouvée dans le protocole (seule la garde « pas sur le web »).
`LocalSyncService` / `SecurePairingService` (codes à 6 chiffres, Ed25519) ne sont pas utilisés par cette synchro.

## P2 — Service dupliqué et mort : `RecurringTransactionService`
`lib/services/recurring_transaction_service.dart` (227 lignes) réimplémente une gestion complète des transactions récurrentes (CRUD, génération des échéances), mais n'est appelé nulle part — `recurring_page.dart` utilise exclusivement `RecurringRuleService`. Trouvé en cherchant les services sans aucun appelant (LOT « inventaire des services »). Pas de risque immédiat (code mort, jamais exécuté), mais source de confusion pour une future modification (lequel des deux corriger ?). Non supprimé ni déplacé sans decision explicite — à archiver ou supprimer si Loïs confirme qu'il n'y a pas d'usage prévu.

## P2 — Dette
- `main.dart` : 2 745 lignes (navigation + tableau de bord) ; `database_service.dart` : 2 776 lignes ; `import_service.dart` : 2 128 lignes.
- Navigation par titre de page (`if (page.title == 'Sauvegardes')`) : fragile.
- 14 fichiers `.backup*` dans `lib/` et `test/`.
- `pubspec.yaml` : `flutter_lints` placé sous `dependency_overrides` (donc lints non actifs), description « A new Flutter project. », `permission_handler` 10.x ancien.
- `apps/web` : `typescript.ignoreBuildErrors: true` et pages dashboard/transactions signalées corrompues.
- `PaywallPage` présent mais non utilisé.

## 2026-12-12 — Sécurité S1, S2, S5 corrigées dans le code (non commité)
Voir `SECURITY.md` et `CHANGELOG.md`. Reste à vérifier sur appareil réel : comportement quand le trousseau est réellement inaccessible (message « Réessayer »). S3 (SQLite non chiffrée), S4 (PIN : KDF), S6 (signature Android), S7, S8, S9 restent ouverts.
Web : l'application Flutter compile pour le web mais **ne démarre pas** (`dart:io`/`Platform`, SQLite FFI). Voir `docs/WEB_APP_STUDY.md` §10.

## État au 2026-12-12 (fin de session) — à reprendre plus tard
- **Erreur 404 à la création de compte** : cause probable = serveur sans API de comptes (ancien Worker `kalix-app.loberquier.workers.dev` ou Pages sans `_worker.js`/liaison D1). Correction faite : `/api/status` + bandeau d'aide dans l'écran « Compte KALIX » (indique l'étape manquante). **À vérifier chez Loïs** après redéploiement.
- Écran « Compte KALIX » : vu en navigateur (création de compte réussie contre serveur de test local) ; non vérifié sur Cloudflare réel (D1), ni sur vrai téléphone, ni Safari/Firefox.
- Vérification par e-mail (code) : **non faite** (besoin d'un service d'envoi de mails).
- Mode démo isolé : non fait (P0 du cahier des charges v2).
- Icônes natives (lanceur) : toujours l'ancien K doré ; le prisme n'est appliqué que dans l'app/web. À régénérer si souhaité.
- Hors-ligne/PWA de l'app (service worker Flutter) et import/sauvegarde sur web (`dart:io`) : non vérifiés.
- Visuel de l'app aligné sur le site : à faire écran par écran.

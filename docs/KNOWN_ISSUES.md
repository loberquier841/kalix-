# Problèmes connus — vérifiés le 2026-12-06

Chaque entrée indique comment elle a été constatée. Priorité : P0 bloquant, P1 important, P2 dette.

## Corrigé — App : les règles de validation d'une catégorie (montant max, note obligatoire) n'étaient appliquées que dans la saisie rapide (constaté et corrigé le 2026-12-15)
`Category.validationRules.validateTransaction` (montant min/max, note obligatoire, types autorisés) n'était appelé que depuis `transaction_quick_sheet.dart`. Le dialogue complet `_TransactionDialog` (`lib/pages/transactions_page.dart`), qui est le **seul** moyen de modifier une transaction existante (la saisie rapide ne sert qu'à l'ajout), appelait uniquement `_formKey.currentState!.validate()` (validateurs de champ génériques) puis enregistrait directement sans jamais consulter les règles de la catégorie. Un plafond de dépense par catégorie réglé par l'utilisateur pouvait donc être silencieusement contourné en modifiant une transaction plutôt qu'en la créant via la saisie rapide. Trouvé en évaluant le lot « Plafonds de dépenses » du cahier des charges (KALIX-F07801–07850). Corrigé en appelant la même validation dans `_save()` du dialogue complet, avec le même message d'erreur affiché en `SnackBar`. Testé (`test/pages/transactions_page_category_validation_test.dart`) : une transaction dépassant le plafond est refusée, le dialogue reste ouvert, rien n'est inséré en base.

## Corrigé — App : `SecurePairingService` (appairage d'appareils Wi-Fi local) était cassé dès le premier appel (constaté et corrigé le 2026-12-15)
Fonctionnalité jamais appelée nulle part (`lib/`, `test/`), donc jamais remarquée, mais pas seulement incomplète — réellement cassée : (1) `static final instance = SecurePairingService.instance` se référence lui-même, débordement de pile à la première lecture ; (2) le code d'appairage était la chaîne littérale `"100000 + 435201"` (concaténation au lieu d'une addition), pas un nombre ; (3) ce code était stocké dans un magasin (`kalix_pairing_code_$userId`) que `CryptoPairingService.registerPeer` ne consulte jamais (lui lit `LocalSyncService`, magasin `kalix_pairing_codes_$userId`) — la vérification aurait donc toujours échoué même sans les bugs 1 et 2 ; (4) `completePairing` enregistrait systématiquement une clé publique Ed25519 vide, que `registerPeer` rejette (32 octets attendus) ; (5) `completePairing` ne transmettait l'utilisateur à aucun des deux appels, utilisant toujours `AppScope.activeUserId` même si le code avait été généré pour un autre utilisateur. Trouvé en évaluant la piste d'une synchronisation Wi-Fi locale (sans serveur) demandée par Loïs. Corrigé : code d'appairage et sa vérification délégués entièrement à `LocalSyncService` (un seul magasin), `completePairing` exige désormais la vraie clé publique distante et un `userId` explicite. Testé de bout en bout avec une vraie paire de clés Ed25519 (`test/connect/secure_pairing_service_test.dart`). Reste à faire avant toute synchronisation réelle : écran d'appairage (QR code), découverte réseau, transport des données, résolution de conflits — rien de tout cela n'existe encore.

## Corrigé — App : le code de secours n'avait aucune limite de tentatives, contrairement au PIN (constaté et corrigé le 2026-12-15)
Dans `lib/pages/lock_screen.dart`, `_unlockWithBackupCode()` appelait `verifyBackupCode` sans jamais consulter ni alimenter le compteur d'échecs/la temporisation ajoutés pour le PIN (KALIX-F00401–00450) : un attaquant avec accès physique à l'appareil pouvait essayer le code de secours indéfiniment, sans délai, en contournant totalement la protection anti-force-brute du PIN. Trouvé en revérifiant le catalogue fonctionnel (KALIX-F00901–00950, déjà noté « sans limitation de tentatives »). Corrigé en faisant partager au code de secours le même compteur et la même temporisation persistée que le PIN (`SecurityService.recordFailedPinAttempt`/`resetFailedPinAttempts`) : un échec sur l'un verrouille aussi l'autre. Testé (`test/security_flow_test.dart`) : 4 codes faux successifs, puis un 5e qui déclenche la temporisation et ferme le dialogue ; vérifié que le bon PIN ne contourne pas ce verrouillage partagé.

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

## P1 — Synchronisation
`LocalSyncService` : code d'appairage à 6 chiffres, Ed25519 dans `CryptoPairingService`, mais **aucun transport réseau** ; appareils stockés dans SharedPreferences. Note corrigée le 2026-12-15 : les 5 tests de `crypto_pairing_service_audit_test` passent tous (vérifié en relançant le fichier seul) — la mention d'échec ici était obsolète. `SecurePairingService` (`lib/connect/pairing/`), la couche qui aurait dû assembler ces deux services pour un écran d'appairage, était en réalité cassée (5 bugs, voir plus haut) ; corrigée et testée le 2026-12-15, mais toujours sans écran ni transport réseau — la dette P1 ci-dessus reste entière.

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

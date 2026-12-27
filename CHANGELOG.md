# Changelog KALIX

Format : date — description. Les versions publiées seront ajoutées avec leur numéro.

## 2026-12-27 — banque : tous les comptes

- Tous les comptes d'une banque sont importés.
- Déconnecter une banque ou supprimer son compte KALIX efface aussi les données chez Bridge.
- Quand la banque demande une action, son message s'affiche.

## 2026-12-27 — Bridge seul

- La connexion bancaire ne passe plus que par Bridge ; le réglage d'un autre service et le choix du pays disparaissent.

## 2026-12-27 — en ligne et spécification

- Application web et comptes mis en ligne sur Cloudflare (sans banque ni e-mails).
- Corrigé : les fichiers étaient servis sans les entêtes de sécurité.
- Mot de passe de compte : majuscule, minuscule et chiffre exigés.
- Seconde couleur, camembert ou barres, choix de l'usage au questionnaire.
- Statistiques d'usage anonymes, coupées par défaut.

## 2026-12-27 — « rien à faire »

- Catégories rangées par défaut ; budgets créés après deux mois d'historique ; résumé automatique du mois écoulé.
- Questionnaire : écran récapitulatif des réponses et de ce qui sera fait seul.

## 2026-12-27 — famille, banque automatique, crypto

- Partage famille chiffré (rôles, plafond enfant, retrait avec changement de clé) ; l'application de l'administrateur accepte seule les invités.
- Banque : opérations importées, rapprochées et ajoutées toutes seules ; « linked » reconnu comme connecté (la connexion restait « en attente »).
- On reste connecté d'un lancement à l'autre (session chiffrée sur l'appareil).
- Cryptomonnaies : suivi avec cours en euros automatiques, comptés dans le patrimoine.
- Photo de facture lue sur iPhone et Mac ; envoi automatique des rapports d’erreurs, à activer.
- Corrigé : une dépense importée de la banque était enregistrée en négatif et réduisait le total des dépenses.
- Magasins triés par distance, carte, proposition de comparer avant un achat.
- Automatique : entretien nocturne du serveur, annonce des nouvelles versions, construction et publication par GitHub (à activer).

## 2026-12-27 — banque via le serveur, comparateur, modes de budget

- Banque : le serveur KALIX relaie Bridge ; on choisit sa banque, sans adresse à régler. Inactif tant que le serveur et les identifiants Bridge ne sont pas en place ; jamais essayé avec le vrai Bridge.
- Comparateur de prix (Open Food Facts, Open Prices), filtrable par ville. Couverture partielle.
- Import d’une facture PDF (texte seulement) et widget Android du solde, désactivé par défaut.
- Trois modes de budget, voyages en devise étrangère, courbe de la note, cashback utilisé, rapport d'erreurs local.

## 2026-12-27 — modules au choix, banque, entre amis, pro

- Tous les modules (sauf accueil, opérations et réglages) se retirent du menu, des raccourcis et de la barre du bas, depuis le questionnaire ou Préférences.
- « Ma banque » : on cherche sa banque, sans fournisseur ni adresse technique. La connexion directe reste inactive tant qu’aucun service bancaire n’est en ligne.
- Module « Voyage », préréglage 50/30/20, cashback noté dans le portefeuille ; sauvegarde des listes entre amis et voyages.
- Nouveaux modules « Entre amis » (qui doit quoi, rappel) et « Pro » (dépenses professionnelles, TVA, export CSV).

## 2026-12-27 — âge minimum, jours 13 à 15
- KALIX est réservé aux 16 ans et plus (déclaration à l'ouverture et à la création du compte, refus par le serveur sinon).
- Alertes : frais bancaires, remboursement attendu, découvert prévu, abonnement probablement oublié ; somme dépensable sans risque ; note de santé détaillée.
- Assistant local : réponses exactes par catégorie, période et justificatifs.
- Aide, conditions, confidentialité, mentions ; alerte à 80 % du palier d'e-mails.
- Accessibilité : texte agrandi du système pris en compte, contrastes et libellés corrigés.
- IA : seul le dernier échange reste affiché, l'historique s'ouvre à la demande.

## 2026-12-26 — Comptes, identité et accès (plan « Jour 1 »)

- Justificatifs chiffrés au repos ; tickets scannés temporaires effacés après import.
- Questionnaire d'accueil complet : 5 étapes, réglages rapides, thème et couleur en direct, versionnage.
- Menus « Famille » et « Entreprise » retirés ; raccourci « Sauvegardes » corrigé (il ouvrait le compte).
- PIN haché avec Argon2id ; mot de passe long possible depuis Sécurité.
- Profils : suppression avec purge, icône, PIN propre à chaque profil.
- Masquage des montants par profil ; journal des déverrouillages et alerte.
- Verrouillage après inactivité ; code redemandé avant export et déconnexion bancaire ; presse-papiers vidé ; captures bloquées sur Android.
- Questionnaire : PIN et thème facultatifs, numéro de version enregistré.
- Aide « Attention aux arnaques » ; alerte pour un nouvel appareil du compte.
- Signature Android de publication prête ; modèle d'autorisations (pas encore utilisé).

## 2026-12-16 — Trousseau macOS réparé, questionnaire refait, revue des écrans

- Corrigé (macOS) : création de profil impossible (`-34018`). Utilisation du trousseau de session ; la clé historique des préférences est déplacée dans le trousseau après vérification (`legacy_key_migration.dart`).
- Questionnaire refait : prénom, solde de départ, salaire (récurrence), plafond mensuel (budget), priorités. Relançable depuis Paramètres.
- Corrigé : la page Préférences plantait à l'ouverture (valeur de format de date inconnue).
- Synchro Mac ↔ téléphone accessible depuis Paramètres ; autorisation réseau local déclarée sur macOS ; récurrences aussi générées au retour dans l'app.
- Modules non faits masqués du menu ; montants avec séparateur de milliers ; virgule dans Rapports ; courbes sans dépassement ; textes bancaires simplifiés.

## 2026-12-16 — Sauvegarde automatique, annuler une suppression, synchro des catégories et abonnements

- Sauvegarde automatique chiffrée (clé de l'appareil) : une par jour à l'ouverture, 7 conservées, réglable dans Paramètres (`auto_backup_service.dart`).
- Supprimer une transaction affiche un bouton « Annuler ».
- Corrigé : « Tout effacer » dans les notifications recréait aussitôt les mêmes alertes.
- La synchronisation inclut les catégories (rapprochées par nom) et les récurrences.

## 2026-12-16 — Relevés QIF français, abonnements en un clic, plafond bloquant

- Corrigé : les dates des relevés QIF étaient lues mois/jour (le 05/12 devenait le 12 mai). Jour/mois par défaut, mois/jour seulement si le fichier ne peut pas se lire autrement.
- Récurrences : « Repérer mes abonnements » propose les dépenses qui reviennent et les ajoute en un clic, première échéance dans le futur.
- Réglage « Bloquer au-delà d'un plafond » (coupé par défaut) : refuse une dépense saisie à la main qui dépasse un plafond semaine ou année.

## 2026-12-16 — Synchro complétée, alertes à l'ouverture, étiquettes à l'import

- Corrigé : la synchronisation écrasait le compte principal (nom, solde de départ) par celui, vide, d'un appareil fraîchement installé, et un appareil neuf ne recevait pas le compte réglé.
- La synchronisation inclut les budgets, les plafonds semaine/année et les objectifs, suppressions comprises. Schéma v24 (`period_budgets.is_deleted`, `updated_at`).
- Les alertes sont calculées à l'ouverture de KALIX et annoncées par un message avec bouton « Voir » (`alert_service.dart`).
- Import CSV : la colonne `tags` / `étiquettes` est reprise.

## 2026-12-16 — Synchro automatique, IA via Ollama, alertes de plafonds, accueil

- Synchronisation automatique des comptes et transactions entre deux appareils sur le même Wi-Fi, KALIX ouvert et déverrouillé des deux côtés (`linked_sync_service.dart`, réglage dans « Transfert Wi-Fi »). AES-256-GCM, code de liaison de 80 bits conservé dans le trousseau, anti-rejeu. Schéma v23 (`transactions.updated_at`), la version la plus récente gagne.
- IA KALIX (analyse locale) : sur macOS, choix possible d'un modèle déjà installé dans Ollama (`127.0.0.1` uniquement), qui reçoit les totaux du mois par catégorie.
- Alertes à 90 % et 100 % des plafonds hebdomadaires et annuels.
- Accueil : raccourcis (Opérations, Budget, Comptes, Objectifs), reste par jour jusqu'à la fin du mois, suppression des cartes Revenus/Dépenses en double.

## 2026-12-16 — App : plafonds à la semaine et à l'année
- **Ajouté** : section « Semaine et année » dans la page Budget. Plafond de dépenses par catégorie sur la semaine (lundi-dimanche) ou l'année civile en cours, indépendant du budget mensuel. Schéma v22, table `period_budgets` (catégorie et montant chiffrés), inclus dans les sauvegardes et le transfert Wi-Fi. Pas encore de notification de dépassement pour ces plafonds.
- Vérifié : `flutter analyze` 43 signalements sans erreur, `flutter test` 547 réussis, builds macOS et APK debug réussis. Aucun essai manuel.

## 2026-12-16 — App : cumul des remboursements, filtre par étiquette, écrans téléphone
- **Ajouté** : un remboursement créé depuis une dépense lui est lié (schéma v21, `transactions.refund_of`) ; le formulaire propose le reste à rembourser et le total ne peut pas dépasser la dépense. Les remboursements saisis à la main ou antérieurs ne sont pas liés.
- **Ajouté** : filtre par étiquette dans les filtres avancés, colonne `tags` dans l'export CSV (non relue à l'import).
- **Corrigé** : débordement de la page Statistiques sur 360 points de large. Le test de mise en page couvre maintenant 26 écrans et le formulaire de transaction.

## 2026-12-16 — App : relecture avant essais sur appareils
- **Corrigé** : réimporter un export CSV de KALIX (mise à jour par ID) effaçait les étiquettes des transactions.
- **Corrigé** : une mise à jour par ID ne passe plus par la catégorisation automatique (une catégorie « Autre » choisie aurait pu être remplacée).
- **Corrigé** : les règles de catégorisation apprises étaient absentes des sauvegardes, donc perdues à la restauration et au transfert Wi-Fi. Fausse alerte « clé inconnue » sur `financeEntries` supprimée.
- **Corrigé** : sur un écran de 360 points de large, la page Transactions et le formulaire de transaction débordaient.
- **Sécurité** : l'émetteur du transfert Wi-Fi refuse les requêtes venant d'une adresse hors réseau local.
- Vérifié : `flutter analyze` 43 signalements sans erreur, `flutter test` 522 réussis, builds macOS et APK debug réussis. Aucun essai sur appareil.

## 2026-12-16 — App : budgets automatiques, catégorisation des imports, liste plus rapide
- **Ajouté** : « Créer mes budgets automatiquement » (page Budget). Propose un plafond pour chaque catégorie sans budget d'après les trois derniers mois ; rien n'est écrit avant validation, les budgets existants ne sont pas touchés.
- **Corrigé** : les règles de catégorisation (système et apprises) ne s'appliquaient pas aux lignes importées sans catégorie, car l'import les marque « Autre » ou « Non classée » alors que seul « Autres » était considéré comme non classé.
- **Performance** : au-delà de 2 000 transactions, le déchiffrement est réparti sur 4 isolates (hors web). Mesuré sur 10 000 transactions (Mac, test en mode debug) : 2,5 à 4 s avant, 0,43 s après, sur un seul passage.
- Vérifié : `flutter analyze` 43 signalements sans erreur, `flutter test` 510 réussis, builds macOS et APK debug réussis. Aucun essai manuel.

## 2026-12-16 — App : remboursement d'une dépense, alertes dans les réglages, soldes plus rapides
- **Ajouté** : action « Rembourser » sur une dépense (préremplie, montant réductible pour un remboursement partiel, jamais supérieur à la dépense). Le cumul de plusieurs remboursements d'une même dépense n'est pas contrôlé.
- **Ajouté** : section « Alertes » dans les réglages (mêmes interrupteurs que la page Notifications). Deux textes des réglages corrigés : ils annonçaient une base entièrement chiffrée et aucune donnée envoyée à un serveur.
- **Corrigé** : en modifiant une transaction sans re-sélectionner sa catégorie, les règles de la catégorie (plafond, note obligatoire) n'étaient pas appliquées.
- **Corrigé** : la liste des comptes du formulaire ne contenait pas le compte archivé d'une transaction existante.
- **Performance** : le calcul des soldes ne déchiffre plus que les champs utiles. Mesuré sur 10 000 transactions (Mac, test en mode debug) : environ 2,5 s avant, 1,0 s après.
- Vérifié : `flutter analyze` 43 signalements sans erreur, `flutter test` 502 réussis. Aucun essai manuel.

## 2026-12-16 — App : compte à terme, conversations IA chiffrées, test sur un an de données
- **Ajouté** : échéance et taux annuel sur un compte à terme (schéma v20, colonne chiffrée `accounts.term_details`). Informatif : aucun intérêt n'est calculé ni ajouté au solde.
- **Sécurité** : titres et messages des conversations IA étaient en clair dans la base ; ils sont chiffrés, les lignes existantes le sont à la première lecture.
- **Tests** : scénario d'un an (2 comptes, revenus, dépenses, remboursements, virements), soldes vérifiés au centime avant et après sauvegarde, perte de la base et restauration.
- **Étude** : `docs/SQLCIPHER_STUDY.md`, rien d'implémenté.
- Vérifié : `flutter analyze` 43, `flutter test` 498 réussis. Aucun essai manuel.

## 2026-12-16 — App : premier transfert Wi-Fi entre deux appareils, notifications chiffrées
- **Ajouté** : écran « Transfert Wi-Fi » (Sauvegardes → icône Wi-Fi). Copie ponctuelle, dans un sens, d'une sauvegarde chiffrée avec un code aléatoire de 80 bits ; un seul téléchargement, 5 minutes, arrêt après 5 requêtes refusées, adresses de réseau local uniquement. Ce n'est pas une synchronisation continue : modifications et suppressions ultérieures ne se propagent pas, et les éléments déjà présents ne sont pas écrasés. Ajout de l'autorisation macOS `com.apple.security.network.server`.
- **Sécurité** : les notifications sont chiffrées au repos ; celles déjà enregistrées en clair sont chiffrées à la première lecture.
- Vérifié : `flutter analyze` 43, `flutter test` 495 réussis (dont 6 sur le transfert, en boucle locale), `flutter build macos --debug` et `flutter build apk --debug` réussis. **Pas encore essayé entre un vrai Mac et un vrai Android.**

## 2026-12-16 — App : sous-catégories, budget proposé, questionnaire branché, et corrections
- **Bug corrigé, visible** : la page Comptes affichait les soldes 100 fois trop grands et sans le signe moins.
- **Ajouté** : réglage des alertes à recevoir (budgets, solde négatif, objectifs) depuis la page Notifications.
- **Ajouté** : sous-catégories sur un niveau (KALIX-F07751–07800), migration de schéma v19, conservées dans les sauvegardes. Migrations v18 et v19 testées sur une base v17 contenant des données.
- **Ajouté** : dans le dialogue de budget, montant proposé d'après la moyenne des dépenses des 3 derniers mois.
- **Ajouté** : les objectifs choisis au questionnaire de départ déterminent les cartes affichées sur le tableau de bord (auparavant toujours les mêmes).
- **Bug corrigé** : une alerte de budget ou de solde négatif encore stockée empêchait la même alerte les mois suivants.
- **Bug corrigé** : les alertes de dépassement ignoraient le report de budget.
- **Bug corrigé** : l'import CSV ignorait les lignes `refund` (import de la base) ou les refusait (import avec mapping). Test automatisé sur l'aller-retour export/import de la base.
- **Bug corrigé** : impossible d'enregistrer un remboursement dans une catégorie ayant une règle de validation.
- **Sécurité** : un code d'appairage est détruit après 5 essais faux (auparavant essais illimités pendant 5 minutes).
- Vérifié : `flutter analyze` 43, `flutter test` 487 réussis (trois passages consécutifs, après correction de deux tests d'interface intermittents). Aucun essai manuel dans l'application.

## 2026-12-16 — App : étiquettes de transaction (KALIX-F06401–06450) et deux corrections de sauvegarde
- **Ajouté** : champ « Étiquettes » (séparées par des virgules) dans le dialogue de transaction, conservé à la duplication, pris en compte par la recherche. Migration de schéma v18 (colonne `tags`, chiffrée au repos).
- **Bug corrigé** : restaurer une sauvegarde transformait chaque remboursement en dépense.
- **Bug corrigé** : une sauvegarde ne contenait pas le réglage « reporter le solde non dépensé » des budgets.
- Vérifié : `flutter analyze` 44 (identique) ; 2 nouveaux tests réussis.

## 2026-12-16 — Sécurité : revue S1/S2/S5 et test de restauration après sinistre complet
- Revérifié S1 (échec fermé du verrouillage), S2 (clé éphémère interdite) et S5 (code de secours en condensat) : toujours corrigés et vérifiés (`flutter test test/services/security_fail_closed_test.dart` : 9 réussis).
- **Ajouté** un test bout-en-bout de restauration après sinistre complet (`test/services/backup_service_test.dart`) : jusqu'ici, les tests de restauration ne modifiaient qu'une ligne puis restauraient ; celui-ci supprime **tout le fichier de base de données** (simulation réaliste d'une perte/corruption), puis vérifie que la sauvegarde restitue intégralement transactions, budget de catégorie et objectif.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 461 réussis.
- Étude SQLCipher : reportée telle quelle (lot à part, aucune migration de données sans accord explicite de Loïs — voir `docs/ROADMAP.md`).

## 2026-12-16 — App : report du solde non dépensé d'un budget de catégorie (KALIX-F07551–07600)
- **Fonctionnalité ajoutée** (absente jusqu'ici) : chaque budget de catégorie peut désormais activer un report — le solde non dépensé du mois précédent s'ajoute au budget du mois suivant (icône ↻ sur la carte, réglage dans le dialogue d'édition du budget).
- Migration de schéma v17 : colonne `carry_over` sur `budgets`, désactivée par défaut (un budget déjà réglé garde son comportement d'origine).
- **Limite assumée et documentée** : le report ne regarde que le mois immédiatement précédent, pas un historique complet — pas de chaînage sur plusieurs mois consécutifs sans dépense. Un dépassement du mois précédent n'est jamais répercuté (le report ne descend jamais sous le montant réglé).
- Testé (`test/services/database_service_test.dart`, 5 nouveaux tests : sans report, avec report, dépassement non répercuté, limite au seul mois précédent, le report survit à un changement de montant). Un test existant (`test/v13_categories_recurring_test.dart`) mettait en dur l'ancien numéro de version de schéma (16) : corrigé en 17.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 460 réussis (5 nouveaux tests).

## 2026-12-16 — App : les remboursements étaient invisibles dans le tableau de bord, les prévisions, les rapports et l'IA
- **Bug corrigé, impact réel** : en cherchant partout où les revenus/dépenses sont totalisés (suite à la découverte de `getAccountBalanceHistory` ci-dessous), le même oubli de `TransactionType.refund` existait dans **4 services réellement utilisés** : `finance_service.dart` (tableau de bord `main.dart`, assistant IA, `finance360_service.dart`), `forecast_service.dart` (page Prévisions), `report_service.dart` (page Rapports) et `ai_analysis_service.dart` (analyse IA/santé financière).
- Un remboursement n'était compté ni en revenu ni en dépense dans aucun de ces écrans, alors que le solde réel du compte (`getAccountBalances`) l'inclut correctement comme un revenu : un utilisateur remboursé aurait vu un solde de tableau de bord inférieur à son solde de compte réel, sans explication.
- Corrigé en traitant les remboursements comme des revenus partout où c'était manquant.
- Testé (4 nouveaux tests directs, un par service touché). Documenté dans `docs/KNOWN_ISSUES.md`.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 455 réussis (4 nouveaux tests).

## 2026-12-16 — App : `getAccountBalanceHistory` ignorait les remboursements (bug dans du code non encore utilisé par aucun écran)
- **Bug corrigé** : l'historique de solde mensuel d'un compte (`DatabaseService.getAccountBalanceHistory`, via `AccountService.history`) ne comptait pas les transactions de type « Remboursement », alors que le solde courant (`getAccountBalances`) les compte comme un revenu. Un compte avec un remboursement aurait donc affiché deux soldes différents selon l'écran.
- Trouvé en auditant systématiquement chaque méthode de calcul de solde. **Aucun écran n'appelle encore cette méthode** (vérifié par recherche dans `lib/`) : zéro impact utilisateur aujourd'hui, mais le bug aurait été immédiatement visible au premier écran qui l'utiliserait.
- Corrigé en traitant les remboursements comme des revenus dans les deux boucles de la méthode.
- Testé (`test/services/database_service_test.dart`, 2 nouveaux tests, dont une comparaison directe solde courant / historique). Documenté dans `docs/KNOWN_ISSUES.md`.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 451 réussis (2 nouveaux tests).

## 2026-12-15 — App : les plafonds de dépenses par catégorie étaient contournables en modifiant une transaction
- **Bug corrigé** (KALIX-F07801–07850) : le dialogue complet « Nouvelle transaction / Modifier la transaction » (`_TransactionDialog`, seul moyen de modifier une transaction existante) n'appliquait jamais les règles de validation d'une catégorie (montant max, note obligatoire, types autorisés) — seule la feuille de saisie rapide les appliquait. Un plafond réglé par l'utilisateur pouvait donc être contourné en modifiant une transaction plutôt qu'en la créant.
- Corrigé en appelant la même validation (`CategoryValidationRules.validateTransaction`) dans `_save()` du dialogue complet, avec le même message d'erreur.
- En passant, corrigé 5 identifiants de catalogue invalides laissés dans des commentaires de code (`KALIX-F13501–13550`, inventé par erreur le 2026-12-14) : remplacés par le vrai identifiant `KALIX-F06801–06850`.
- Testé (`test/pages/transactions_page_category_validation_test.dart`) : un montant dépassant le plafond de la catégorie est refusé, rien n'est inséré en base. Documenté dans `docs/KNOWN_ISSUES.md`.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 449 réussis (1 nouveau test).

## 2026-12-15 — App : `StatisticsService` (moteur des prévisions) testé directement — aucun bug trouvé
- Le cahier des charges transmis par Loïs demande explicitement de tester les cas limites de dates (années bissextiles, changement d'année, fuseaux). `StatisticsService` n'avait jusqu'ici aucun test direct (signalé dans `docs/FUNCTIONAL_CATALOGUE.md`), alors qu'il sert à la fois la page Statistiques et, depuis aujourd'hui, la carte « Prévisions » du tableau de bord.
- 15 nouveaux tests (`test/services/statistics_service_test.dart`) : `daysInMonth` sur années bissextiles (2024, 2028) et non bissextiles (2025, 2100), `monthKey`/`monthFromKey` autour du changement d'année (décembre → janvier, le cas qui aurait pu déborder), `elapsedDays` et `projectMonth` sur mois passé/en cours/futur, y compris une projection sur février bissextile.
- **Résultat : aucun bug trouvé.** Le code gère déjà correctement ces cas (`DateTime(year, month+1, 0).day` calcule nativement les bons jours de mois). Ce lot est donc de la vérification, pas une correction.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 448 réussis (15 nouveaux tests).

## 2026-12-15 — App : la carte « Prévisions de fin de mois » du tableau de bord fonctionne enfin
- **Bug corrigé** (KALIX-F07651–07700) : le questionnaire de démarrage proposait de garder la carte `forecast`, et l'enregistrait, mais `DashboardPage` n'avait aucune section correspondante — le choix de l'utilisateur n'avait jamais d'effet (constaté le 2026-12-13, en auditant toutes les cartes du questionnaire). Corrigé en ajoutant une vraie section au tableau de bord, qui réutilise `StatisticsService.projectMonth` (même moteur que la page Statistiques) : extrapolation sur la moyenne journalière déjà écoulée, rien n'est inventé pour un mois à venir.
- Testé (`test/dashboard_personalization_test.dart`, 2 nouveaux tests) : la carte apparaît avec `forecast` choisi, disparaît sans. Documenté dans `docs/KNOWN_ISSUES.md`.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 433 réussis (2 nouveaux tests).

## 2026-12-15 — App : `SecurePairingService` (appairage Wi-Fi local, sans serveur) corrigé — 4 bugs qui le rendaient inutilisable
- **Bugs corrigés** (KALIX-F00701–00750) : en évaluant une piste de synchronisation locale sans serveur (Loïs n'a pas de budget pour héberger quoi que ce soit), trouvé que `SecurePairingService` — jamais appelé nulle part — plantait en réalité au premier appel : singleton qui se référence lui-même (débordement de pile), code d'appairage généré comme du texte concaténé au lieu d'un nombre, stocké dans un magasin que `CryptoPairingService` ne lit jamais, clé publique Ed25519 toujours vide (rejetée), utilisateur jamais transmis. Corrigé en unifiant le magasin du code d'appairage (délégué à `LocalSyncService`) et en exigeant la vraie clé publique distante.
- Testé de bout en bout (`test/connect/secure_pairing_service_test.dart`) avec une vraie paire de clés Ed25519 : génération du code, appairage complet, appareil retrouvé dans la liste, révocation. Documenté dans `docs/KNOWN_ISSUES.md`.
- **Important** : ce correctif rend le service *utilisable*, il ne crée pas de fonctionnalité de synchronisation. Il manque encore un écran d'appairage (QR code), la découverte des appareils sur le réseau, le transport des données et la résolution de conflits.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 431 réussis (4 nouveaux tests).

## 2026-12-15 — App : le code de secours partage désormais la temporisation anti-force-brute du PIN
- **Faille corrigée** (KALIX-F00901–00950) : le code de secours (`lock_screen.dart`) n'avait aucune limite de tentatives — contrairement au PIN, corrigé le 2026-12-14 (KALIX-F00401–00450) — ce qui permettait de le tester indéfiniment pour contourner la protection anti-force-brute. Corrigé en lui faisant partager le même compteur d'échecs et la même temporisation persistée que le PIN.
- Testé (`test/security_flow_test.dart`) : 4 codes faux puis blocage au 5e, et vérification que le bon PIN ne contourne pas ce verrouillage partagé. Documenté dans `docs/KNOWN_ISSUES.md`.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 427 réussis (1 nouveau test).

## 2026-12-16 — Site : remplacement du modèle d'IA par un plus performant (choisi par téléphone avec Loïs)
Après avoir vu l'IA répondre en anglais, Loïs a choisi — entre modèle local plus gros et IA externe par API — un modèle local plus gros, pour rester 100 % privé. Remplacé `SmolLM2-360M-Instruct` par `Llama-3.2-3B-Instruct-q4f16_1-MLC` (≈ 1,9 Go, toujours téléchargé dans le navigateur, rien envoyé à un serveur). Testé en direct sur le site réel avant de documenter : chargement réussi (36 s), réponse en français correcte et honnête à la même question qui avait échoué avec l'ancien modèle. Textes des 9 langues mis à jour (taille annoncée, formulation). Voir DEC-038 (addendum). Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-16 — Site : protection contre les réponses IA dans la mauvaise langue
Capture envoyée par Loïs : sur la page française, l'assistant IA (moteur principal, SmolLM2-360M) a répondu entièrement en anglais. Reproduit en partie sur le site réel. Le petit modèle n'est pas fiable à 100 % pour suivre la consigne de langue (limite déjà connue du modèle CPU de secours, voir DEC-038, qui touche aussi un peu le moteur principal). Ajouté : la réponse est vérifiée avant affichage (présence d'accents propres à la langue de la page) ; en cas de doute, bascule automatique sur la recherche classique au lieu d'afficher une réponse dans la mauvaise langue. Testé en console avec la vraie réponse anglaise reçue : bien détectée et écartée. Voir `docs/KNOWN_ISSUES.md`. Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-16 — Site : fond animé en continu (aurore), visible sans interaction
À la demande de Loïs de plus d'animation : le site avait déjà beaucoup d'effets (particules dorées, lueur au curseur, inclinaison 3D au survol, apparitions au défilement, logo flottant) mais tous nécessitent une interaction — invisibles sur une capture d'écran figée, ce qui explique le malentendu. Ajout d'un mouvement continu, visible dès l'arrivée sur la page, sans rien toucher : les deux halos de fond (`.ambient`) dérivent lentement (24 s et 28 s, discret). Respecte le réglage « Réduire les animations » déjà présent sur le site (`prefers-reduced-motion`, `body.motion-off`). Vérifié en direct (`getComputedStyle` confirme l'animation active). Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-16 — Site : direction « Option B » (sombre et or, premium) appliquée à tout le site
Loïs a choisi l'« Option B » parmi deux maquettes d'accueil proposées (noir/blanc minimal vs sombre et or premium). Appliqué dans le système de design partagé (`src/assets/css/kalix.css`), donc sur les 138 pages, pas seulement l'accueil : **barres de progression** (budgets, simulateurs) — corrigées d'un bleu resté codé en dur vers le dégradé or de la marque, qui détonnait sur le thème sombre ; **chiffres financiers (KPI)** — passés en police à chasse fixe (monospace), plus grands sur la carte principale, pour un rendu plus « précis/premium » cohérent avec la maquette choisie. Vérifié visuellement en local avant livraison.

## 2026-12-16 — Site : retouche visuelle de l'accueil (héros, logo flottant, bouton), inspirée des grands sites
À la demande de Loïs (« inspire-toi des plus grands sites »). Le thème sombre/or existait déjà et était déjà soigné (halos, grain, cartes flottantes, reveal au scroll) ; retouches concrètes apportées plutôt qu'une refonte à l'aveugle : titre du héros plus grand et plus respiré, logo « gem » flottant rapproché de la carte d'aperçu avec une lueur dorée pour l'ancrer visuellement au lieu de flotter seul, liseré lumineux en haut de la carte console, boutons du héros agrandis. Corrigé au passage : le texte « sans IA et sans rien envoyer » au bas de l'accueil, devenu faux depuis l'ajout de l'assistant IA (DEC-038) — remplacé et traduit dans les 8 langues. Vérifié visuellement en local avant livraison. Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur, 0 avertissement de traduction.

## 2026-12-15 — Site : mode IA lent ajouté pour les navigateurs sans WebGPU (Firefox), limité à l'anglais
Sur demande de Loïs (« aussi pour Firefox »), ajout d'un second moteur IA en secours (`Xenova/LaMini-Flan-T5-77M` via `@huggingface/transformers`) pour les navigateurs sans WebGPU — réponse plus lente (jusqu'à une minute) et sollicitant davantage l'appareil, accepté en connaissance de cause. **Testé en console avant de livrer** : ce petit modèle ne respecte pas la consigne de langue et répond en anglais même sur une question en français. Décision : mode lent proposé uniquement sur la page anglaise ; les 8 autres langues gardent la recherche classique sans IA en l'absence de WebGPU. Voir DEC-038 (addendum) et `docs/KNOWN_ISSUES.md`. Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-15 — Site : titre de la page Assistant traduit dans les 7 langues où il manquait
« Posez votre question » et son texte d'intro restaient en français sur en/de/nl/es/pt/it/pl, faute d'entrée dans les dictionnaires de traduction (seul le russe l'avait). Le widget de l'assistant lui-même était déjà bien traduit, et l'IA répond déjà dans la bonne langue — seul ce titre statique manquait. Corrigé (9 segments non traduits au lieu de 11 par langue). Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-15 — Site : audit complet après signalement de Loïs (« trop de problèmes »), 2 bugs réels trouvés et corrigés
Audit systématique du site réellement déployé (pas seulement en local) : thème, langue, recherche, menu mobile, assistant (mots-clés et IA), simulateurs, curseur, transitions. Deux bugs réels trouvés et corrigés, un déjà connu reconfirmé (non nouveau), un nouveau noté mais pas corrigé :
- **Corrigé** : le bouton Fermer de l'assistant ne fermait jamais le panneau (CSS `display:flex` écrasait l'attribut `hidden`).
- **Corrigé** : la recherche du site ne trouvait aucun simulateur par son nom (« retraite », « immobilier »…) — l'index de recherche n'indexait que les pages statiques, pas les 80 simulateurs (données JS). Leurs noms sont désormais ajoutés à l'index (français uniquement, simulateurs non traduits).
- Reconfirmé (déjà documenté, pas nouveau) : l'assistant par mots-clés peut classer une réponse hors sujet au-dessus de la bonne.
- **Noté, pas corrigé** : un simulateur (retraite-capital) affiche deux montants « manque » légèrement différents (texte vs carte détaillée) — calcul en double à vérifier avant de corriger partout.
- Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-15 — Site : correctif CSP, l'assistant IA (bêta) ne pouvait pas se télécharger sur le site déployé
- **Bug signalé par Loïs après déploiement réel** et corrigé : la CSP (`src/cloudflare/_headers`) manquait `raw.githubusercontent.com` (hébergement du fichier WASM du moteur WebLLM), bloquant tout le téléchargement. Ajouté `https://raw.githubusercontent.com` + `https://*.githubusercontent.com` à `connect-src`, et `'wasm-unsafe-eval'` à `script-src`. Rebuild + `tests/verify.mjs` : 138 pages, 0 erreur. **À confirmer par Loïs sur le site réellement redéployé** — non revérifiable en local, qui n'applique aucune CSP.

## 2026-12-15 — Site : assistant IA embarqué optionnel (DEC-038), et correctif de robustesse
- **Fonctionnalité ajoutée, décidée par Loïs (DEC-038)** : l'assistant (`v2/assets/js/assistant.js`) peut désormais, sur activation explicite du visiteur (« Essayer la recherche intelligente (bêta) », navigateurs compatibles WebGPU seulement), télécharger un petit modèle d'IA (`SmolLM2-360M-Instruct`, ~230 Mo) qui tourne entièrement dans le navigateur via WebLLM — jamais chargé automatiquement, jamais si le visiteur ne clique pas. Les réponses restent ancrées dans le contenu réel du site (les meilleurs résultats de la recherche par mots-clés existante servent de contexte), avec consigne explicite de ne jamais inventer une fonctionnalité KALIX absente du contexte ; chaque réponse IA est étiquetée « IA (bêta) — vérifiez les informations importantes ». CSP (`src/cloudflare/_headers`) mise à jour pour autoriser le CDN du modèle (bibliothèque + poids), seule exception au principe « 0 dépendance externe » et seulement pour cette fonctionnalité optionnelle.
- **Bug trouvé et corrigé en testant en direct** : sans délai limite, une question hors contexte pouvait laisser l'indicateur de saisie bloqué indéfiniment (testé : plus de 40 s sans réponse). Ajout d'un délai de 20 s qui bascule proprement sur la recherche classique.
- Testé en direct dans le navigateur : téléchargement et mise en cache du modèle réussis, réponse grounded correcte sur une vraie question (confidentialité des données bancaires, avec lien source), réponse honnête « je ne sais pas » sur une question hors sujet, bascule automatique vérifiée après le correctif de délai. Limite constatée et documentée (`docs/KNOWN_ISSUES.md`) : un modèle aussi petit peut être lent (10–20 s) et parfois grammaticalement imparfait.
- Rebuild complet (`build-all.mjs`) + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-15 — App : icône Android corrigée (coupée par le masque du launcher), type de compte « à terme » ajouté
- **Bug corrigé** : l'icône Android (`ic_launcher.png`) était une image plate sans icône adaptative (`mipmap-anydpi-v26/` absent) — sur un launcher qui applique un masque (cercle, « squircle »…, dont HyperOS/MIUI sur Redmi), les pointes de l'hexagone du logo étaient coupées car l'image remplissait tout le cadre sans zone de sécurité. Corrigé en ajoutant une vraie icône adaptative : fond uni + premier plan (le même hexagone que le site, `website/favicon.svg`) recentré avec une marge de sécurité de 66 %, généré pour les 5 densités (`mdpi` à `xxxhdpi`). Vérifié : `flutter build apk --debug` réussi, rendu simulé sous masque circulaire le plus sévère sans coupure.
- **Fonctionnalité ajoutée** (KALIX-F04101–04150) : type de compte « Compte à terme » ajouté (`AccountType.termDeposit`), sélectionnable à la création d'un compte, avec sa propre icône. Reste à faire : date d'échéance, taux, blocage des retraits.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 426 réussis (aucun nouveau test nécessaire : changement de ressources et d'énumération additive sans logique propre à tester au-delà de la compilation).

## 2026-12-15 — Site : transitions, curseur et assistant plus intelligent ; aperçu d'accueil simplifié
- **Effets d'animation renforcés** : la page qui se ferme (`v2/assets/js/transitions.js`, `v2/assets/css/kalix-v2.css`) s'estompe désormais en douceur pendant que le rideau se ferme (`body.page-out`), au lieu de disparaître brutalement sous le rideau. Curseur personnalisé (`v2/assets/js/cursor.js`) : l'anneau s'étire légèrement dans le sens du mouvement selon la vitesse de la souris, et un pulse doré apparaît au clic. Les bulles du chat de l'assistant (`kalix-v2.css`) ont maintenant une animation d'apparition, et un indicateur de saisie (3 points animés) s'affiche pendant la recherche de réponse avant qu'elle n'apparaisse.
- **Assistant local plus utile** : quand la meilleure réponse est fiable mais qu'une seconde réponse est presque aussi pertinente, elle est désormais proposée en plus (« Autre possibilité »), au lieu de ne montrer qu'un seul résultat.
- **Aperçu du tableau de bord (page d'accueil) simplifié et réduit** (`src/pages/index.html`, `kalix-v2.css`) : les deux cartes flottantes (« Vacances d'été », « Données locales ») et le second budget avec son paragraphe explicatif ont été retirés ; le widget est plus compact (largeur plafonnée, textes et espacements réduits) et les montants ont été arrondis pour tenir sur une ligne sans déborder.
- Rebuild complet (`build-all.mjs`) + `tests/verify.mjs` : 138 pages, 0 erreur. Vérifié en direct dans le navigateur (curseur, rideau de transition, indicateur de saisie, réponse alternative, aperçu d'accueil).

## 2026-12-14 — Site : mots vides manquants pour 7 langues sur 9 dans l'assistant local
- **Bug réel trouvé et corrigé** (`v2/assets/js/assistant.js`) : le correctif du 2026-12-14 ci-dessous n'avait ajouté la liste des mots vides (politesse + mots grammaticaux à retirer avant la recherche) qu'en français et anglais. Pour les 7 autres langues (allemand, néerlandais, espagnol, portugais, italien, polonais, russe), le code retombait sur la liste française (`STOP[lang] || STOP.fr`) : une question polie ou purement grammaticale dans ces langues pouvait donc encore déclencher une fausse réponse confiante — exactement le même bug, non corrigé dans 7 langues sur 9. Ajout d'une liste de mots vides propre à chacune. Testé en direct en polonais : « Dziękuję bardzo, dzień dobry » (pure politesse) donne maintenant l'honnête « aucune réponse trouvée », et une vraie question (« Czy KALIX jest bezpieczny? ») renvoie toujours la bonne réponse.
- **Bug réel trouvé et corrigé** (`v2/assets/js/effects.js`) : l'animation d'intro de la page d'accueil (`isHome`) ne se déclenchait jamais en polonais ni en russe — la regex ne listait que 6 langues sur 9. Généralisée à tout code de langue à deux lettres.
- Rebuild complet + `tests/verify.mjs` : 138 pages, 0 erreur.

## 2026-12-14 — App : apprentissage réel des règles de catégorisation
- **Fonctionnalité activée** (KALIX-F06801–06850, KALIX-F07851–07900) : `TransactionRuleService.learnFromCorrection` existait déjà mais n'était appelé nulle part — corriger manuellement la catégorie d'une transaction ne créait jamais de règle, et les 5 règles système codées en dur ne pouvaient donc jamais être complétées ni consultées. Désormais : corriger la catégorie d'une transaction (`transactions_page.dart`) crée une règle persistée en base (nouvelle table `category_rules`, migration v16) ; l'import CSV/OFX/QIF/CAMT (`import_csv_page.dart`) et la catégorisation manuelle utilisent maintenant les règles apprises en plus des règles système ; un nouvel écran « Règles d'automatisation » (`category_rules_page.dart`, accessible depuis Paramètres) liste et permet de supprimer les règles apprises.
- Testé (`test/services/category_rules_persistence_test.dart`) : une règle apprise recatégorise bien une transaction similaire, et la supprimer arrête la recatégorisation.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 426 réussis (3 nouveaux tests), migration v15→v16 vérifiée sans perte de données.

## 2026-12-14 — App : libellé des opérations bancaires importées enfin renommable
- **Fonctionnalité ajoutée** (KALIX-F03801–03850) : `originalLabel` existait en base depuis l'import GoCardless mais n'était ni affiché ni modifiable. Dans `bank_transactions_review_page.dart`, une opération « à valider » peut maintenant être renommée (icône crayon) ; le libellé d'origine de la banque est conservé et affiché en italique sous le nouveau libellé quand il diffère. Testé (`test/pages/bank_transactions_review_page_test.dart`).
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 419 réussis (1 nouveau test).

## 2026-12-14 — App : faille de sécurité corrigée, la temporisation du PIN survit désormais à un redémarrage
- **Faille corrigée** (KALIX-F00401–00450) : le compteur d'échecs de PIN et la temporisation (5 s/15 s/60 s après 5/6/8 échecs) n'étaient gardés qu'en mémoire du widget `LockScreen` — redémarrer l'app remettait tout à zéro, rendant la protection anti-force-brute inefficace en cas d'accès physique à l'appareil. Déplacé dans `SecurityService`, persisté dans le trousseau sécurisé. Testé avec un scénario qui recrée l'écran pour simuler un redémarrage (`test/security_flow_test.dart`). Documenté dans `docs/KNOWN_ISSUES.md`.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 423 réussis (1 nouveau test).

## 2026-12-14 — App : choix du compte pour les transactions récurrentes
- **Bug corrigé** (KALIX-F05551–05600) : l'éditeur de récurrence (`recurring_page.dart`) n'avait aucun champ pour choisir le compte, alors que le moteur de génération (`generateDueRecurringTransactions`) savait déjà affecter correctement `accountId` — toute récurrence créée pour un compte secondaire (ex. Livret A) était donc en réalité générée sur le compte « default ». Menu déroulant « Compte » ajouté, présélectionné sur le compte existant de la règle. Testé (`test/pages/recurring_page_account_test.dart`).
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 423 réussis (1 nouveau test).

## 2026-12-14 — App : bug critique d'import corrigé, historique des imports, correctifs connexes
- **Bug corrigé, impact important** (trouvé en passant, non catalogué séparément) : un import CSV ciblant explicitement un second compte (colonne « account ») réassignait silencieusement toutes les transactions créées au compte « default » — `ImportCsvPage._executeImport()` reconstruisait chaque ligne pour la catégorisation automatique sans copier `accountId`/`transferAccountId`/`isReconciled`. Corrigé. Testé avec un test qui échoue sans le correctif et passe avec (`test/pages/import_csv_account_test.dart`). Documenté dans `docs/KNOWN_ISSUES.md`.
- **Fonctionnalité ajoutée** (KALIX-F04401–04450) : la table `bank_imports` existait depuis longtemps mais rien n'écrivait jamais dedans. Chaque import (CSV, OFX, QIF, CAMT, Excel) crée désormais un enregistrement d'historique. Nouvel écran `import_history_page.dart` (accessible depuis l'icône horloge de l'import) listant chaque import avec son statut et permettant de l'**annuler** (supprime, en suppression douce récupérable, les seules transactions que cet import a créées — jamais une donnée saisie à la main ni une mise à jour). Testé (`test/pages/import_history_page_test.dart`).
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 422 réussis (3 nouveaux tests).

## 2026-12-14 — App : statut des opérations bancaires importées enfin à jour, catalogue nettoyé
- **Bug corrigé** (KALIX-F03551–03600) : une opération importée « en attente » (non encore comptabilisée par la banque) restait bloquée dans cet état pour toujours, même après un nouvel import confirmant qu'elle était comptabilisée — la détection de doublon par empreinte ignorait purement et simplement la mise à jour. `RemoteBankService.importTransactions` met maintenant à jour le statut (`pending` → `cleared`) d'une opération déjà connue si le nouvel import confirme qu'elle n'est plus en attente. Le statut est aussi affiché pour la première fois dans `bank_transactions_review_page.dart` (en orange si « en attente »). Testé (`test/services/remote_bank_connector_test.dart`).
- **Doc corrigée** (KALIX-F03501–03550) : le catalogue indiquait encore « aucun écran ne lit les opérations importées », alors que c'était déjà corrigé le 2026-12-13 (`bank_transactions_review_page.dart`). Marqué FAIT.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 418 réussis (1 nouveau test).

## 2026-12-14 — App : alertes de solde négatif et d'objectifs atteints enfin déclenchées
- **Bug corrigé** (catalogue KALIX-F04251–04300) : `NotificationRules.checkNegativeBalance` et `checkGoals` existaient depuis toujours dans `notification_service.dart` mais n'étaient appelées nulle part — seul `checkBudgets` (dépassement de budget) était branché dans `NotificationsPage`. Résultat : aucune alerte de solde négatif ni d'objectif d'épargne atteint n'apparaissait jamais, quelle que soit la situation réelle. Corrigé en calculant revenus/dépenses du mois et en lisant les objectifs (`DatabaseService.getGoals`) à chaque rafraîchissement de l'écran Notifications. Testé (`test/pages/notifications_page_rules_test.dart`).
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 417 réussis (2 nouveaux tests).

## 2026-12-14 — Banque : Bridge remplace Powens (DEC-037), première connexion bancaire réelle réussie
- **Changement de fournisseur bancaire de référence : Bridge (bridgeapi.io) au lieu de Powens.** L'inscription développeur Powens n'a jamais abouti (erreur serveur répétée). Voir `docs/DECISIONS.md` DEC-037.
- Connecteur Bridge complet : `connector/lib/bridge_client.dart` (client API), `connector/lib/bridge_normalizer.dart`, `connector/bin/server_bridge.dart` (serveur local, même contrat HTTP que les autres connecteurs). Testé (mocks HTTP, `connector/test/bridge_*_test.dart`).
- **Testé réellement contre le sandbox Bridge de Loïs** (identifiants jamais écrits dans un fichier ni affichés en clair) : création d'utilisateur, obtention d'un jeton, session Bridge Connect, connexion à « Demo Bank » (banque de test), puis lecture de **6 comptes et 182 transactions** via l'API réelle. Première preuve de connexion bancaire réelle du projet, tous fournisseurs confondus.
- Côté app : `app/lib/services/banking/bridge_bank_provider.dart`, `bank_types.dart` et `bank_provider_registry.dart` mis à jour (`BankProviderId.bridge`). Testé (`test/services/banking/bank_provider_test.dart`).
- Reste à faire : le parcours complet app Flutter → connecteur local → Bridge n'a pas encore été lancé dans l'interface (seul le client Dart a été testé en réel, directement). Voir catalogue KALIX-F03101–03150.
- Vérifié : `flutter analyze` 44 (identique), `flutter test` 415 réussis (1 nouveau test) ; `dart analyze`/`dart test` du connecteur : 0 problème, 48 tests réussis.

## 2026-12-13 — App : opérations bancaires importées enfin visibles, personnalisation du tableau de bord, duplication de transaction
- **Opérations bancaires importées (GoCardless, Powens) visibles pour la première fois.** Jusqu'ici `RemoteBankService.importTransactions` écrivait dans `bank_transactions` mais aucun écran ne lisait cette table : un import « réussi » restait invisible. Nouvel écran `app/lib/pages/bank_transactions_review_page.dart`, accessible depuis Banque (icône « Opérations importées » sur chaque connexion liée) : liste les opérations importées, permet de les **accepter** (crée une vraie transaction TENΛ, la ligne de relevé est marquée « rapprochée » et liée via `linkedTransactionId`) ou de les **ignorer** (suppression logique). Testé (2 tests, `test/pages/bank_transactions_review_page_test.dart`).
- **Personnalisation du questionnaire de démarrage enfin appliquée.** `OnboardingPage` enregistre depuis toujours les cartes choisies (`dashboard.visibleCards`), mais `DashboardPage` ne les relisait jamais : le tableau de bord affichait toujours les mêmes cartes quelles que soient les réponses. `DashboardPage` lit maintenant le profil et masque la carte « Revenus et dépenses » (clé `spending`), les alertes (`alerts`), les objectifs (`goals`) et l'activité récente (`recent-transactions`) si elles n'ont pas été gardées. La clé `forecast` du questionnaire ne correspond encore à aucune carte réelle (signalé dans `docs/KNOWN_ISSUES.md`). Testé (`test/dashboard_personalization_test.dart`).
- **Duplication de transaction** (catalogue KALIX-F06251–06300, jusqu'ici ABSENT) : nouvelle action « Dupliquer » dans le menu de chaque transaction (`transactions_page.dart`), crée une copie indépendante datée du jour. Testé (`test/pages/transactions_page_duplicate_test.dart`).
- **Transactions remboursées** (catalogue KALIX-F05751–05800, jusqu'ici INCOMPLET) : le type `TransactionType.refund` existait dans le modèle mais l'éditeur ne proposait que Dépense/Revenu/Transfert, le rendant impossible à créer depuis l'interface. Ajouté comme 4ᵉ option « Remboursement » (éditeur et filtres), affiché comme un revenu (icône, couleur) ; les totaux par compte le traitaient déjà correctement. Testé (`test/pages/transactions_page_refund_test.dart`).
- **Tri des transactions** (catalogue KALIX-F06651–06700, jusqu'ici INCOMPLET) : la liste ne se triait que par date. Nouveau menu « Trier par » (date, montant, catégorie), combinable avec le sens déjà existant (plus récent/ancien d'abord, qui devient plus grand/petit d'abord pour un tri par montant). Testé (`test/pages/transactions_page_sort_test.dart`).
- **Bug corrigé — le type de compte choisi n'était jamais vraiment enregistré.** Dans `accounts_page.dart`, le sélecteur de type convertissait le libellé affiché (« Épargne ») via `AccountType.fromName`, qui n'accepte que le nom technique de l'enum (`savings`) : aucune correspondance n'était jamais trouvée, donc **chaque option retombait silencieusement sur `AccountType.checking`** — créer ou modifier un compte avec n'importe quel type autre que « Compte courant » l'enregistrait quand même comme « Compte courant », sans erreur visible. Trouvé en écrivant un test pour la correction suivante (la liste déroulante levait une assertion Flutter en mode debug ; en version publiée, le bug passait silencieusement). Corrigé en utilisant directement la valeur de l'enum. Testé (`test/pages/accounts_page_type_selector_test.dart`).
- **Solde initial modifiable** (catalogue KALIX-F05401–05450) : en réalité déjà corrigé avec l'ouverture de `AccountsPage` (2026-12-12) ; la documentation ne l'avait pas suivi. Testé (`test/pages/accounts_page_initial_balance_test.dart`).
- Vérifié : `flutter analyze` 44 (identique à la base, aucun nouveau), `flutter test` 414 réussis (9 nouveaux tests).
- Méthode de test découverte pendant ce lot : un appel async réel (DB, service) fait **après** les interactions `tester.tap`/`tester.pump`, mais **hors** de `tester.runAsync()`, bloque le test indéfiniment sans message d'erreur clair avant expiration du délai — toujours envelopper ces vérifications finales dans `tester.runAsync()`, pas seulement l'affichage initial.

## 2026-12-13 — Site : refonte « moins de pages, moins de texte », demandée par Loïs
- **4 pages « modules » doublons supprimées** (`budgets`, `comptes-transactions`, `epargne`, `statistiques`, en 7 langues = 28 fichiers) : leur contenu faisait entièrement doublon avec `fonctionnalites.html`. Redirections 301 ajoutées (`website-src/src/data/site.mjs`, `legacyRedirects`) vers `fonctionnalites.html`, y compris pour les variantes traduites (`/:lang/...`), pour qu'aucun lien externe déjà indexé ne tombe en erreur 404.
- **Page « documentation » supprimée** : c'était une simple table de liens vers les autres pages d'aide (plus deux lignes « non disponible »), sans contenu propre. Fusionnée dans `aide.html` (le centre d'aide garde ses 3 cartes : FAQ, Tutoriels, Formules). Redirection 301 ajoutée vers `aide.html`.
- **Banque KALIX et IA KALIX allégées** : pages réduites à l'essentiel (un seul encart de statut réel + la FAQ propre à chaque page) ; les tableaux de statut détaillés, le schéma « calcul vs IA » et le tableau de transparence répétitifs ont été retirés — ces deux pages restent cependant publiées (ce sont des statuts produit validés, pas du remplissage) et la démonstration interactive de la page IA KALIX est conservée. Les deux nouveaux paragraphes de synthèse ont été traduits (et pas seulement laissés en repli français) dans les 7 langues + polonais.
- **Menu principal réduit à l'essentiel** : Découvrir, Compatibilité, FAQ (+ l'accueil via le logo). Fonctionnalités, Confidentialité, Aide, Banque KALIX et IA KALIX restent toutes publiées et accessibles (pied de page, liens internes), mais ne sont plus dans la barre de navigation du haut.
- **Page d'accueil réduite** : 4 sections qui ré-expliquaient en détail des pages déjà dédiées (IA KALIX, Banque KALIX, Confidentialité, Compatibilité) ont été retirées de l'accueil, qui renvoie désormais vers ces pages via la grille « Fonctionnalités » plutôt que de dupliquer leur texte.
- **Page Découvrir réduite** : section « Plateformes » retirée (doublon exact de la page Compatibilité, accessible en un clic depuis le menu).
- Testé : `node build-all.mjs` (0 erreur), `node tests/verify.mjs` (0 erreur), sweep Python complet des liens/ancres sur `website/` (0 lien cassé, sur 148 fichiers), vérification visuelle du menu et de l'accueil dans le navigateur.
- **Assistant FAQ intégré directement dans la page FAQ** (plus seulement une bulle flottante sur les autres pages) : widget toujours visible en haut de `faq.html`, même moteur de recherche locale (pas d'IA).
- Accueil : correctif d'un chiffre faux dans le bandeau « KALIX en chiffres » — affichait encore « 7 langues » alors que le polonais est publié depuis une évolution précédente (8 langues réelles).
- Testé : rebuild + `tests/verify.mjs` (0 erreur) après chaque étape ; affichage mobile (375 px) de l'accueil et de la FAQ vérifié, rien de cassé.
- **Relais email anonyme (Web3Forms) implémenté puis retiré le jour même**, sur décision de Loïs : voir `docs/DECISIONS.md` (DEC-036). Aucune clé n'a jamais été configurée ni de message envoyé ; code et exception CSP entièrement annulés.
- **Assistant élargi à tout le contenu du site** (plus seulement la FAQ), sur demande de Loïs qui le trouvait trop limité : l'index (`assets/faq-index.json`) relit maintenant aussi les sections des pages Découvrir, Fonctionnalités, IA KALIX, Banque KALIX, Confidentialité et sécurité, Compatibilité, Aide, Tutoriels et Téléchargements (200 → 463 entrées, 8 langues). Toujours une recherche locale par mots-clés, toujours sans IA, toujours sans requête réseau externe — **pas** un vrai moteur d'IA : un vrai assistant IA qui « connaît le projet » demanderait un service externe payant (API facturée à l'usage), ce qui contredirait le principe « 0 dépendance externe » du site et le badge « pas d'IA » déjà affiché partout ; non fait sans accord explicite de Loïs sur ce coût récurrent.
- Testé : rebuild + `tests/verify.mjs` (0 erreur) ; vérifié dans le navigateur qu'une question sans correspondance FAQ (ex. « comment importer mes relevés bancaires ») trouve désormais une réponse exacte tirée de la page Banque KALIX, avec un lien fonctionnel vers la section concernée.
- **Liste FAQ complète retirée de l'affichage** (sur demande de Loïs : « tout est dans le chatbot ») : seul l'assistant répond aux visiteurs sur `faq.html` ; l'accordéon de toutes les questions et son filtre par catégories ne sont plus affichés (les données restent utilisées en interne par l'assistant). Teaser FAQ de l'accueil remplacé par un simple encart « Posez-la à l'assistant ».
- **Correction d'un vrai bug de pertinence signalé par Loïs** : une question comme « est-ce qu'il y a un serveur ? » ne trouvait aucune réponse (le mot-clé « serveur » n'existait que dans le texte de certaines réponses, jamais dans une question, et pesait trop peu). Pondération du score revue façon IDF : un mot rare dans l'index compte davantage qu'un mot courant, même trouvé seulement dans une réponse. Revérifié : cette question précise trouve maintenant la bonne réponse (« Où vont les données ? »).
- **Simulateur remis dans le menu principal** : retiré par erreur lors du nettoyage du menu plus tôt dans la journée ; Loïs a signalé ne plus le trouver. Le fichier `simulateur.html` n'a jamais été touché (conformément à sa demande), seul le lien de menu avait disparu.
- **Assistant : tolérance aux variantes de mots (pluriels, conjugaisons)** : avant, « sauvegarder » ne retrouvait pas une réponse écrite avec « sauvegarde » (correspondance texte exacte uniquement). Ajout d'un repli sur une racine approximative du mot, avec un poids réduit — toujours une recherche locale par mots-clés, aucune vraie analyse linguistique.
- **Audit mobile (375 px) sur 7 pages** (fonctionnalites, decouvrir, banque, ia, compatibilite, faq, simulateur) avec un script qui détecte tout élément dépassant réellement la largeur de l'écran : **aucun débordement de page trouvé**. Les seuls éléments larges repérés (tableaux de `fonctionnalites.html`, onglets du simulateur) défilent horizontalement à l'intérieur de leur propre bloc, un choix volontaire déjà en place, pas un bug.
- **« FAQ » renommé « Assistant KALIX »** (sur demande de Loïs) : menu, titre de page et libellés de l'assistant dans les 7 langues. Le fichier reste `faq.html` (pas de nouveau lien à casser) mais rien n'affiche plus le mot « FAQ » aux visiteurs. Le message de repli de l'assistant (aucune réponse trouvée) pointe maintenant vers le Centre d'aide plutôt que vers une « FAQ complète » qui n'existe plus visuellement.
- Rappel documenté : le contenu indexé par l'assistant est régénéré à chaque `build-all.mjs`, donc toute nouvelle page ou tout nouveau texte y apparaît automatiquement, sans action manuelle.
- **Page Simulateur allégée** (Loïs a confirmé pouvoir y toucher, après l'avoir d'abord exclue) : texte d'intro raccourci (liste à puces réduite de 3 à 2 lignes, carte « Ce que le simulateur n'est pas » retirée car redondante avec l'avertissement), sans rien changer au fonctionnement du simulateur lui-même (ses écrans, calculs et données ne sont pas touchés). Traductions ajoutées dans les 7 langues pour les nouveaux textes.
- **Décision confirmée : pas de vraie IA externe pour l'assistant** — Loïs a redemandé un assistant qui « connaisse tout, même hors KALIX », ce qui suppose une IA externe payante. Question posée explicitement (compte à créer chez un fournisseur, clé API, facturation récurrente, retrait du badge « pas d'IA ») ; réponse de Loïs : « comme tu veux tant que c'est gratuit ». Décision : on reste sur la recherche locale (gratuite, privée), pas d'IA externe. Voir aussi [docs/DECISIONS.md](docs/DECISIONS.md).
- **Assistant : réponse « meilleure estimation »** quand aucune correspondance fiable n'est trouvée mais qu'une piste existe quand même (score faible) : au lieu de dire juste « je n'ai pas trouvé », l'assistant propose maintenant la question la plus proche avec « Pas sûr, mais voici ce qui s'en rapproche le plus : ». Le vrai échec (aucune piste du tout) renvoie toujours vers le Centre d'aide.
- **Animation de transition entre les pages renforcée** (Loïs trouvait l'effet existant pas assez visible) : rideau un peu plus lent (0,26 s → 0,34 s), gemme plus grande avec un effet de lueur pulsée pendant la fermeture, délai avant navigation allongé (260 ms → 360 ms) pour que l'effet soit clairement perçu plutôt qu'à peine visible.
- **Assistant : table de synonymes courants** (FR en priorité, amorcée pour les 6 autres langues) : « pub », « pirate », « sécurisé », « fric », « tel »… sont maintenant reliés aux mots réellement utilisés sur le site (« publicité », « confidentialité », « sécurité », « finances », « téléphone »…), pour retrouver une réponse même avec un vocabulaire différent. Toujours une recherche locale par mots-clés, pas une IA.
- **Décision confirmée une seconde fois : pas de vraie IA externe payante**, même après une nouvelle demande de Loïs pour « une vraie IA assez intelligente » — reposée explicitement (IA locale gratuite mais lourde/lente sur mobile, contraire à la priorité mobile déjà demandée, vs IA externe payante avec compte à créer) ; réponse : « gratuit, tu te débrouilles ». Voir [docs/DECISIONS.md](docs/DECISIONS.md).
- **Animations existantes amplifiées sur tout le site** (effet « wow » déjà en place, jugé trop discret) : apparition au défilement plus marquée (chute et flou plus prononcés, translateY 30px→44px, blur 6px→9px), inclinaison 3D du tableau de bord de l'accueil au survol plus prononcée (±12°/10° → ±18°/15°) avec un parallaxe plus marqué des cartes flottantes.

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
- **Nouvelle langue : russe (`ru`), 9ᵉ langue du site.** Traduction complète des 929+ chaînes traduisibles (`website-src/src/i18n/ru/dictionnaire.json`), `ru` ajouté à `LANGS` dans `build.mjs`. Build : `ru : 1075 entrées, 0 segment(s) non traduit(s)` (même niveau de complétude que les 8 autres langues). `tests/verify.mjs` : 138 pages vérifiées, 0 erreur (après correction du script de test lui-même, qui ignorait `ru` — voir ci-dessous).
- **Bug corrigé dans `tests/verify.mjs`** : son tableau `LANGS` interne (ligne 18) listait encore seulement 8 langues, sans `ru`. Conséquence : chaque page russe était testée comme si elle devait porter `lang="fr"`, ce qui faisait remonter 15 fausses erreurs. Corrigé en ajoutant `ru` à ce tableau et à la regex de détection de langue.
- **Bug réel trouvé et corrigé dans l'assistant (`v2/assets/js/assistant.js`)** : la recherche découpait la question en mots avec une expression régulière qui n'acceptait que les lettres latines (`a-z` + quelques lettres accentuées comme `é`, `ü`). En russe (alphabet cyrillique), et plus largement pour le polonais (lettres `ł ń ś ć ż źą ę` non couvertes), cette regex ne produisait aucun mot exploitable : l'assistant ne trouvait jamais de réponse, quelle que soit la question posée, silencieusement (pas d'erreur visible, juste « aucune réponse trouvée » à chaque fois). Remplacé par une classe Unicode générique (`\p{L}\p{N}`, propriété « toute lettre/chiffre de n'importe quelle langue ») : corrige le russe et le polonais, sans rien changer pour les 7 autres langues. Trouvé en testant une vraie question en russe dans le navigateur (« для кого предназначен каликс ») : aucune réponse avant la correction, réponse exacte avec lien après.
- **Complément manquant trouvé en testant** : les libellés propres de l'assistant (bulle, placeholder, messages) n'existaient que pour 6 langues sur 8 dans `assistant.js` (le polonais retombait silencieusement sur le français depuis son ajout, personne ne l'avait remarqué) ; ajout des libellés polonais et russes, plus les tables de synonymes correspondantes.
- Testé : rebuild complet (`node build-all.mjs`), `tests/verify.mjs` (138 pages, 0 erreur), vérification visuelle de `ru/index.html` (sélecteur de langue, contenu, dashboard illustratif) et test fonctionnel de l'assistant en russe dans le navigateur (avant/après le correctif de la regex).
- **Bug visuel réel trouvé et corrigé sur l'accueil (toutes les 9 langues)** : le gros logo décoratif (« gem ») placé au-dessus de la maquette de tableau de bord débordait sur le titre de la maquette (« Aperçu illustratif — données fictives »), le rendant partiellement illisible — cause : une règle CSS plus récente (`v2/assets/css/kalix-v2.css`) avait rapproché et rendu plus opaque ce logo sans ajuster sa position par rapport à la carte. Corrigé en remontant le logo et en ajoutant une marge au-dessus de la carte, vérifié en bureau et en mobile (375 px) dans le navigateur, avant/après.
- **Assistant local renforcé (sans IA externe, décision DEC-036 inchangée)** : table de synonymes élargie en français et en anglais (banque/bancaire, identifiants/mot de passe, hors ligne/connexion, export/import, inscription/compte, iPhone/iOS, Android, IA/intelligence artificielle…), pour mieux retrouver la bonne réponse quand la question utilise un mot différent de celui du site. Testé en direct : « mon téléphone android est compatible ? » trouve désormais une réponse pertinente alors qu'aucun mot de la question ne correspondait littéralement au contenu indexé.
- **Bug CSS réel trouvé et corrigé, large impact (toutes les pages, toutes les langues, écrans ≤ 820 px)** : la règle d'apparition au défilement (`v2/assets/js/lite.js` + `.kx-rise` dans `kalix-v2.css`) laissait environ deux blocs sur trois (titres, cartes, FAQ…) bloqués en position « pas encore apparue » (décalés et réduits) de façon définitive sur tablette et mobile, au lieu de se stabiliser après leur animation. Cause : une règle média (`@media (max-width:820px)`) avait exactement la même spécificité CSS que la règle qui marque l'élément comme « apparu », et passait après elle dans le fichier — elle gagnait donc toujours, même une fois l'animation censée être terminée. Conséquence concrète observée : sur `de/fonctionnalites.html` en largeur tablette (768 px), le titre « Die fünf Status » restait en permanence chevauché avec le premier badge de statut, illisible. Corrigé en limitant cette règle aux éléments pas encore apparus (`:not(.kx-in)`). Testé : rebuild complet, `tests/verify.mjs` (138 pages, 0 erreur), vérifié en direct en largeur tablette (768 px) avant/après sur la page allemande concernée, et en largeur bureau sur une autre page/langue pour confirmer l'absence de régression.
- **Bug réel trouvé et corrigé : l'assistant local donnait parfois une réponse fausse avec un ton confiant** (`v2/assets/js/assistant.js`). Deux causes distinctes, trouvées en testant des phrases réelles dans le navigateur : (1) les mots de politesse (« merci beaucoup », « bonjour »…) étaient traités comme des mots de recherche, et un mot comme « beaucoup » suffisait à faire matcher une section sans rapport — testé : « merci beaucoup » renvoyait tout un paragraphe sur les statistiques du tableau de bord, sans aucun avertissement d'incertitude ; (2) les mots grammaticaux français (« est », « que », « mes », « sont », « part »…) étaient eux aussi traités comme des mots de contenu et dominaient parfois le score sur de vrais mots-clés : testé, « est-ce que mes données bancaires sont envoyées quelque part ? » renvoyait la section sur les statistiques (score 25,7) au lieu de la bonne réponse « Où vont les données ? » (score 12,9) — un visiteur posant une vraie question de confidentialité pouvait recevoir une réponse hors sujet, présentée comme sûre. Corrigé en retirant ces mots (politesse + mots grammaticaux courants, français et anglais) avant la recherche. Testé en direct, avant/après, sur les trois phrases ci-dessus : les deux premières donnent désormais l'honnête « aucune réponse trouvée », la troisième renvoie la bonne section. Rebuild complet + `tests/verify.mjs` (138 pages, 0 erreur).

# Catalogue fonctionnel KALIX (8 000 identifiants)

Source : [reference/KALIX_Catalogue_8000_Fonctions_Integral.docx](reference/KALIX_Catalogue_8000_Fonctions_Integral.docx) (version 1.0, 22 novembre 2026). Le document `.docx` reste la référence des identifiants `KALIX-F00001` à `KALIX-F08000` ; ce fichier en donne la lecture et le suivi.

## Ce que contient réellement le catalogue
- **160 domaines × 50 actions types = 8 000 entrées.** Chaque domaine (ex. « Budgets mensuels ») est décliné avec les mêmes 50 actions (Créer, Consulter, Modifier, Archiver, Restaurer, Supprimer de façon contrôlée, Rechercher, Filtrer, Trier, Paginer, Exporter, Importer, Valider, Détecter les doublons, Gérer les conflits, Historique, Annuler, Confirmer une action sensible, Notifier, Préférences, État vide, Chargement, Erreurs, Hors ligne, Synchroniser, Permissions, Protéger les données, Accessibilité, Adapter l'interface, Localiser, Action rapide, Raccourci clavier, Glisser-déposer, Partager, Imprimer, Indicateurs, Comparer les périodes, Alertes, Automatiser, Tester les limites, Intégrité, Migrer, Documenter, Performance, Journaliser sans secret, Aide contextuelle, Versions, Compatibilité plateforme, Parcours complet, Preuve de recette).
- Les identifiants d'un domaine sont consécutifs : domaine *n* = `KALIX-F{50(n-1)+1}` à `KALIX-F{50n}`, l'action *k* (1–50) est à l'offset *k*.
- Beaucoup d'actions sont des **critères de qualité transverses** (accessibilité, erreurs, journalisation…) et non des fonctions à coder une par une ; certaines combinaisons n'ont pas de sens (ex. « Paginer » un code PIN). Le catalogue lui-même demande de fusionner les doublons après revue.
- Sections normatives utiles (§1–5, §7–11) : principes bancaires (lecture seule, jamais de mot de passe bancaire, consentement, révocation), identité et codes d'accès, matrice des plateformes, références CNIL, règles de livraison, format de suivi.

## Écarts avec le cahier des charges du 2026-12-06 (qui prévaut, DEC-013)
| Catalogue (22 nov.) | Référence actuelle |
|---|---|
| Priorité macOS, puis Android | **Android prioritaire**, puis macOS |
| Plan A–J centré sur la refonte visuelle macOS | Phases de `ROADMAP.md` |
| Finance, plateformes, banque, identité uniquement | Ajouter : documents, organisation personnelle, IA locale, modules, questionnaire, appareils (non couverts) |
| Profils enfant / famille / professionnel, passkeys, MFA de compte distant, paquets RPM/Flatpak | Hors périmètre immédiat (pas de compte central obligatoire, DEC-022) |

## Règles reprises
- Statuts autorisés : **EXISTANT VÉRIFIÉ**, **À CORRIGER**, **À DÉVELOPPER**, **OPTION FUTURE**, **BLOQUÉE PAR FOURNISSEUR**, **HORS PÉRIMÈTRE**, et **NON VÉRIFIÉ** tant qu'aucun test réel n'a été fait.
- « EXISTANT VÉRIFIÉ » exige un test réel et reproductible, cité dans `TESTING.md`.
- Format de suivi détaillé (par identifiant, lorsqu'un lot est traité) : ID · Fonction · Statut · Plateforme · Preuve / test · Dépendance / risque.

## Suivi par domaine
« Indices dans le code » = résultat d'une **recherche textuelle** dans `app/lib` (2026-12-06), pas une preuve de fonctionnement. Tous les domaines sont **NON VÉRIFIÉS** à ce jour ; la revue se fera domaine par domaine, en commençant par le socle financier (ROADMAP phase 4–6).

| Identifiants | Domaine | Indices dans le code | Statut |
|---|---|---|---|
| KALIX-F00001–00050 | Profil local et identité de l'utilisateur | `main.dart`, `models/user_profile.dart`, `pages/onboarding_page.dart` | NON VÉRIFIÉ |
| KALIX-F00051–00100 | Compte KALIX facultatif et synchronisation | `connect/discovery/local_device_discovery.dart`, `connect/pairing/secure_pairing_service.dart`, `services/crypto_pairing_service.dart` | NON VÉRIFIÉ |
| KALIX-F00101–00150 | Gestion multi-profils sur un appareil | `connect/discovery/local_device_discovery.dart`, `connect/pairing/secure_pairing_service.dart`, `main.dart` | NON VÉRIFIÉ |
| KALIX-F00151–00200 | Profil enfant supervisé et limites adaptées | — | NON VÉRIFIÉ |
| KALIX-F00201–00250 | Profil familial et espaces séparés | — | NON VÉRIFIÉ |
| KALIX-F00251–00300 | Profil professionnel individuel | — | NON VÉRIFIÉ |
| KALIX-F00301–00350 | Création et modification de profil | `main.dart`, `models/user_profile.dart`, `pages/onboarding_page.dart` | NON VÉRIFIÉ |
| KALIX-F00351–00400 | Préférences de confidentialité du profil | — | NON VÉRIFIÉ |
| KALIX-F00401–00450 | Code PIN local | `pages/backups_page.dart`, `pages/lock_screen.dart`, `pages/security_page.dart` | NON VÉRIFIÉ |
| KALIX-F00451–00500 | Mot de passe maître local | — | NON VÉRIFIÉ |
| KALIX-F00501–00550 | Déverrouillage biométrique macOS | `services/security_service.dart` | NON VÉRIFIÉ |
| KALIX-F00551–00600 | Déverrouillage biométrique Android | `services/security_service.dart` | NON VÉRIFIÉ |
| KALIX-F00601–00650 | Passkeys et clés de sécurité | — | NON VÉRIFIÉ |
| KALIX-F00651–00700 | Authentification multifacteur du compte distant | — | NON VÉRIFIÉ |
| KALIX-F00701–00750 | Gestion des appareils de confiance | `connect/pairing/secure_pairing_service.dart`, `services/local_sync_service.dart` | NON VÉRIFIÉ |
| KALIX-F00751–00800 | Historique des connexions | — | NON VÉRIFIÉ |
| KALIX-F00801–00850 | Alertes de connexion inhabituelle | — | NON VÉRIFIÉ |
| KALIX-F00851–00900 | Sessions et déconnexion à distance | — | NON VÉRIFIÉ |
| KALIX-F00901–00950 | Récupération et clé de secours | `pages/lock_screen.dart`, `pages/security_page.dart`, `services/security_service.dart` | NON VÉRIFIÉ |
| KALIX-F00951–01000 | Gestion des autorisations par profil | — | NON VÉRIFIÉ |
| KALIX-F01001–01050 | Application macOS native | `connect/discovery/local_device_discovery.dart`, `main.dart`, `pages/settings_page.dart` | NON VÉRIFIÉ |
| KALIX-F01051–01100 | Application Windows native | — | NON VÉRIFIÉ |
| KALIX-F01101–01150 | Application Linux native | — | NON VÉRIFIÉ |
| KALIX-F01151–01200 | Application Android native | `connect/discovery/local_device_discovery.dart`, `services/backup_service.dart` | NON VÉRIFIÉ |
| KALIX-F01201–01250 | Application iOS native | — | NON VÉRIFIÉ |
| KALIX-F01251–01300 | Installation macOS | — | NON VÉRIFIÉ |
| KALIX-F01301–01350 | Installation Windows | — | NON VÉRIFIÉ |
| KALIX-F01351–01400 | Installation Linux DEB | — | NON VÉRIFIÉ |
| KALIX-F01401–01450 | Installation Linux RPM | — | NON VÉRIFIÉ |
| KALIX-F01451–01500 | Installation Linux Flatpak | — | NON VÉRIFIÉ |
| KALIX-F01501–01550 | Installation Linux AppImage | — | NON VÉRIFIÉ |
| KALIX-F01551–01600 | Mise à jour macOS | — | NON VÉRIFIÉ |
| KALIX-F01601–01650 | Mise à jour Windows | — | NON VÉRIFIÉ |
| KALIX-F01651–01700 | Mise à jour Linux | — | NON VÉRIFIÉ |
| KALIX-F01701–01750 | Mise à jour Android | — | NON VÉRIFIÉ |
| KALIX-F01751–01800 | Mise à jour iOS | — | NON VÉRIFIÉ |
| KALIX-F01801–01850 | Fenêtres et redimensionnement macOS | — | NON VÉRIFIÉ |
| KALIX-F01851–01900 | Barre de menus macOS | — | NON VÉRIFIÉ |
| KALIX-F01901–01950 | Dock macOS et raccourcis | — | NON VÉRIFIÉ |
| KALIX-F01951–02000 | Notifications système macOS | `pages/notifications_page.dart`, `services/notification_service.dart` | NON VÉRIFIÉ |
| KALIX-F02001–02050 | Menu contextuel macOS | — | NON VÉRIFIÉ |
| KALIX-F02051–02100 | Glisser-déposer macOS | — | NON VÉRIFIÉ |
| KALIX-F02101–02150 | Plein écran macOS | — | NON VÉRIFIÉ |
| KALIX-F02151–02200 | Raccourcis clavier macOS | `main.dart` | NON VÉRIFIÉ |
| KALIX-F02201–02250 | Gestionnaire de fenêtres Windows | — | NON VÉRIFIÉ |
| KALIX-F02251–02300 | Menu Démarrer Windows | — | NON VÉRIFIÉ |
| KALIX-F02301–02350 | Notifications Windows | — | NON VÉRIFIÉ |
| KALIX-F02351–02400 | Démarrage automatique Windows | — | NON VÉRIFIÉ |
| KALIX-F02401–02450 | Intégration Linux desktop | — | NON VÉRIFIÉ |
| KALIX-F02451–02500 | Notifications Linux | — | NON VÉRIFIÉ |
| KALIX-F02501–02550 | XDG et chemins Linux | — | NON VÉRIFIÉ |
| KALIX-F02551–02600 | Gestionnaire de paquets Linux | — | NON VÉRIFIÉ |
| KALIX-F02601–02650 | Android intents et partage | — | NON VÉRIFIÉ |
| KALIX-F02651–02700 | Widgets Android | — | NON VÉRIFIÉ |
| KALIX-F02701–02750 | Notifications Android | `pages/notifications_page.dart`, `services/notification_service.dart` | NON VÉRIFIÉ |
| KALIX-F02751–02800 | iOS share sheet | — | NON VÉRIFIÉ |
| KALIX-F02801–02850 | Widgets iOS | — | NON VÉRIFIÉ |
| KALIX-F02851–02900 | Continuité multiplateforme | — | NON VÉRIFIÉ |
| KALIX-F02901–02950 | Détection de plateforme | — | NON VÉRIFIÉ |
| KALIX-F02951–03000 | Parité des fonctionnalités | — | NON VÉRIFIÉ |
| KALIX-F03001–03050 | Répertoire des banques compatibles | `models/account.dart`, `models/banking/bank_institution.dart`, `pages/banking_page.dart` | NON VÉRIFIÉ |
| KALIX-F03051–03100 | Recherche de banque | `pages/banking_page.dart`, `services/banking/bank_types.dart`, `services/banking/powens_bank_provider.dart` | NON VÉRIFIÉ |
| KALIX-F03101–03150 | Connexion bancaire lecture seule | `pages/bank_provider_page.dart`, `services/banking/bank_provider_registry.dart`, `services/banking/bank_types.dart` | NON VÉRIFIÉ |
| KALIX-F03151–03200 | Autorisation bancaire OAuth/redirection | — | NON VÉRIFIÉ |
| KALIX-F03201–03250 | Consentement bancaire | `pages/banking_page.dart`, `services/banking/bank_types.dart`, `services/banking/remote_bank_service.dart` | NON VÉRIFIÉ |
| KALIX-F03251–03300 | Révocation du consentement bancaire | — | NON VÉRIFIÉ |
| KALIX-F03301–03350 | Renouvellement du consentement | — | NON VÉRIFIÉ |
| KALIX-F03351–03400 | État de connexion bancaire | — | NON VÉRIFIÉ |
| KALIX-F03401–03450 | Synchronisation des comptes bancaires | — | NON VÉRIFIÉ |
| KALIX-F03451–03500 | Synchronisation des soldes | — | NON VÉRIFIÉ |
| KALIX-F03501–03550 | Synchronisation des transactions | `services/banking/bank_types.dart`, `services/banking/remote_bank_service.dart` | NON VÉRIFIÉ |
| KALIX-F03551–03600 | Transactions en attente bancaires | — | NON VÉRIFIÉ |
| KALIX-F03601–03650 | Historique bancaire paginé | — | NON VÉRIFIÉ |
| KALIX-F03651–03700 | Rapprochement des opérations | — | NON VÉRIFIÉ |
| KALIX-F03701–03750 | Détection de doublons bancaires | `models/banking/bank_transaction.dart`, `pages/import_csv_page.dart`, `pages/lock_screen.dart` | NON VÉRIFIÉ |
| KALIX-F03751–03800 | Détection des opérations annulées | — | NON VÉRIFIÉ |
| KALIX-F03801–03850 | Gestion des libellés bancaires | — | NON VÉRIFIÉ |
| KALIX-F03851–03900 | Normalisation des commerçants | — | NON VÉRIFIÉ |
| KALIX-F03901–03950 | Gestion des comptes joints | `pages/accounts_page.dart` | NON VÉRIFIÉ |
| KALIX-F03951–04000 | Gestion des comptes épargne bancaires | — | NON VÉRIFIÉ |
| KALIX-F04001–04050 | Gestion des cartes bancaires | `models/banking/bank_card.dart`, `models/wallet_card.dart`, `pages/wallet_page.dart` | NON VÉRIFIÉ |
| KALIX-F04051–04100 | Gestion des comptes courants | — | NON VÉRIFIÉ |
| KALIX-F04101–04150 | Gestion des comptes à terme | — | NON VÉRIFIÉ |
| KALIX-F04151–04200 | Gestion des crédits bancaires | `pages/accounts_page.dart` | NON VÉRIFIÉ |
| KALIX-F04201–04250 | Gestion des prêts immobiliers | — | NON VÉRIFIÉ |
| KALIX-F04251–04300 | Gestion des découverts | — | NON VÉRIFIÉ |
| KALIX-F04301–04350 | Frais bancaires et commissions | — | NON VÉRIFIÉ |
| KALIX-F04351–04400 | Intérêts et rémunérations | — | NON VÉRIFIÉ |
| KALIX-F04401–04450 | Relevés bancaires importés | — | NON VÉRIFIÉ |
| KALIX-F04451–04500 | État de santé des connecteurs | `pages/bank_provider_page.dart`, `pages/health_center_page.dart`, `services/banking/bank_types.dart` | NON VÉRIFIÉ |
| KALIX-F04501–04550 | Historique de synchronisation | `models/banking/bank_import.dart`, `services/banking/bank_types.dart`, `services/banking/remote_bank_service.dart` | NON VÉRIFIÉ |
| KALIX-F04551–04600 | Alertes d'indisponibilité bancaire | — | NON VÉRIFIÉ |
| KALIX-F04601–04650 | Comparaison des soldes importés | — | NON VÉRIFIÉ |
| KALIX-F04651–04700 | Import de relevé bancaire CSV | `pages/import_csv_page.dart`, `pages/transactions_page.dart`, `services/csv_file_service.dart` | NON VÉRIFIÉ |
| KALIX-F04701–04750 | Import de relevé bancaire OFX | `models/banking/bank_import.dart`, `models/banking/bank_transaction.dart`, `services/csv_file_service.dart` | NON VÉRIFIÉ |
| KALIX-F04751–04800 | Import de relevé bancaire QIF | `models/banking/bank_import.dart`, `models/banking/bank_transaction.dart`, `services/csv_file_service.dart` | NON VÉRIFIÉ |
| KALIX-F04801–04850 | Import de relevé bancaire CAMT | `models/banking/bank_import.dart`, `models/banking/bank_transaction.dart`, `services/csv_file_service.dart` | NON VÉRIFIÉ |
| KALIX-F04851–04900 | Import de relevé bancaire PDF avec validation | `pages/documents_page.dart`, `pages/transaction_documents_page.dart`, `services/document_service.dart` | NON VÉRIFIÉ |
| KALIX-F04901–04950 | Export des données bancaires | `main.dart`, `models/data_operation.dart`, `pages/backups_page.dart` | NON VÉRIFIÉ |
| KALIX-F04951–05000 | Mode multi-banques | — | NON VÉRIFIÉ |
| KALIX-F05001–05050 | Vue consolidée multi-banques | — | NON VÉRIFIÉ |
| KALIX-F05051–05100 | Comptes de trésorerie | `models/account.dart`, `pages/accounts_page.dart`, `pages/banking_page.dart` | NON VÉRIFIÉ |
| KALIX-F05101–05150 | Comptes espèces | `pages/accounts_page.dart` | NON VÉRIFIÉ |
| KALIX-F05151–05200 | Comptes épargne | `pages/accounts_page.dart` | NON VÉRIFIÉ |
| KALIX-F05201–05250 | Comptes de paiement | — | NON VÉRIFIÉ |
| KALIX-F05251–05300 | Comptes virtuels | — | NON VÉRIFIÉ |
| KALIX-F05301–05350 | Cartes de paiement suivies | `models/wallet_card.dart`, `pages/wallet_page.dart`, `services/wallet_service.dart` | NON VÉRIFIÉ |
| KALIX-F05351–05400 | Portefeuilles de liquidités | — | NON VÉRIFIÉ |
| KALIX-F05401–05450 | Soldes initiaux | `models/account.dart`, `pages/accounts_page.dart`, `pages/banking_page.dart` | NON VÉRIFIÉ |
| KALIX-F05451–05500 | Ajustements de solde | — | NON VÉRIFIÉ |
| KALIX-F05501–05550 | Transferts internes | `main.dart`, `models/banking/bank_transaction.dart`, `models/category.dart` | NON VÉRIFIÉ |
| KALIX-F05551–05600 | Transferts planifiés | — | NON VÉRIFIÉ |
| KALIX-F05601–05650 | Transactions manuelles | `pages/transactions_page.dart`, `services/backup_service.dart`, `services/database_service.dart` | NON VÉRIFIÉ |
| KALIX-F05651–05700 | Transactions récurrentes | `models/backup_models.dart`, `models/recurring_transaction.dart`, `pages/recurring_page.dart` | NON VÉRIFIÉ |
| KALIX-F05701–05750 | Transactions fractionnées | — | NON VÉRIFIÉ |
| KALIX-F05751–05800 | Transactions remboursées | `models/banking/bank_transaction.dart`, `pages/transactions_page.dart`, `services/database_service.dart` | NON VÉRIFIÉ |
| KALIX-F05801–05850 | Remboursements partiels | — | NON VÉRIFIÉ |
| KALIX-F05851–05900 | Dépenses partagées | — | NON VÉRIFIÉ |
| KALIX-F05901–05950 | Remboursements entre personnes | — | NON VÉRIFIÉ |
| KALIX-F05951–06000 | Avances et dettes personnelles | `models/account.dart`, `models/user_preferences.dart`, `pages/accounts_page.dart` | NON VÉRIFIÉ |
| KALIX-F06001–06050 | Créances personnelles | — | NON VÉRIFIÉ |
| KALIX-F06051–06100 | Création de transaction | `pages/transactions_page.dart`, `services/backup_service.dart`, `services/database_service.dart` | NON VÉRIFIÉ |
| KALIX-F06101–06150 | Modification de transaction | `pages/transactions_page.dart`, `services/database_service.dart` | NON VÉRIFIÉ |
| KALIX-F06151–06200 | Suppression logique de transaction | `services/database_service.dart`, `services/import_service.dart` | NON VÉRIFIÉ |
| KALIX-F06201–06250 | Restauration de transaction | `pages/transactions_page.dart`, `services/backup_service.dart`, `services/database_service.dart` | NON VÉRIFIÉ |
| KALIX-F06251–06300 | Duplication de transaction | — | NON VÉRIFIÉ |
| KALIX-F06301–06350 | Fractionnement de transaction | — | NON VÉRIFIÉ |
| KALIX-F06351–06400 | Fusion de transactions en doublon | — | NON VÉRIFIÉ |
| KALIX-F06401–06450 | Étiquettes de transaction | — | NON VÉRIFIÉ |
| KALIX-F06451–06500 | Notes de transaction | `connect/discovery/local_device_discovery.dart`, `main.dart`, `models/account.dart` | NON VÉRIFIÉ |
| KALIX-F06501–06550 | Pièces jointes de transaction | `models/transaction_document.dart`, `pages/documents_page.dart`, `pages/transaction_documents_page.dart` | NON VÉRIFIÉ |
| KALIX-F06551–06600 | Recherche de transaction | `pages/transactions_page.dart`, `services/transaction_filter_service.dart` | NON VÉRIFIÉ |
| KALIX-F06601–06650 | Filtres de transaction | `pages/transactions_page.dart`, `services/transaction_filter_service.dart` | NON VÉRIFIÉ |
| KALIX-F06651–06700 | Tri des transactions | — | NON VÉRIFIÉ |
| KALIX-F06701–06750 | Historique des modifications | — | NON VÉRIFIÉ |
| KALIX-F06751–06800 | Validation des transactions importées | `pages/import_csv_page.dart`, `services/database_service.dart` | NON VÉRIFIÉ |
| KALIX-F06801–06850 | Règles automatiques de transaction | `pages/import_csv_page.dart`, `services/ai_analysis_service.dart`, `services/recurring_expense_service.dart` | NON VÉRIFIÉ |
| KALIX-F06851–06900 | Détection des abonnements | `models/user_preferences.dart`, `pages/ai_page.dart`, `pages/categories_page.dart` | NON VÉRIFIÉ |
| KALIX-F06901–06950 | Détection des frais récurrents | `pages/reports_page.dart`, `services/ai_analysis_service.dart`, `services/recurring_expense_service.dart` | NON VÉRIFIÉ |
| KALIX-F06951–07000 | Gestion des transactions en attente | — | NON VÉRIFIÉ |
| KALIX-F07001–07050 | Gestion des transactions annulées | — | NON VÉRIFIÉ |
| KALIX-F07051–07100 | Budgets mensuels | `main.dart`, `pages/ai_page.dart`, `pages/budget_page.dart` | NON VÉRIFIÉ |
| KALIX-F07101–07150 | Budgets hebdomadaires | — | NON VÉRIFIÉ |
| KALIX-F07151–07200 | Budgets annuels | — | NON VÉRIFIÉ |
| KALIX-F07201–07250 | Budgets personnalisés | — | NON VÉRIFIÉ |
| KALIX-F07251–07300 | Budgets par catégorie | `main.dart`, `pages/ai_page.dart`, `pages/budget_page.dart` | NON VÉRIFIÉ |
| KALIX-F07301–07350 | Budgets par compte | — | NON VÉRIFIÉ |
| KALIX-F07351–07400 | Budgets par projet | — | NON VÉRIFIÉ |
| KALIX-F07401–07450 | Budgets partagés | — | NON VÉRIFIÉ |
| KALIX-F07451–07500 | Enveloppes budgétaires | — | NON VÉRIFIÉ |
| KALIX-F07501–07550 | Plafonds de dépenses | — | NON VÉRIFIÉ |
| KALIX-F07551–07600 | Reports de budget | — | NON VÉRIFIÉ |
| KALIX-F07601–07650 | Alertes de dépassement | `main.dart`, `pages/budget_page.dart` | NON VÉRIFIÉ |
| KALIX-F07651–07700 | Prévision de fin de mois | `pages/forecast_page.dart`, `services/forecast_service.dart` | NON VÉRIFIÉ |
| KALIX-F07701–07750 | Catégories principales | `pages/budget_page.dart`, `pages/categories_page.dart`, `pages/transactions_page.dart` | NON VÉRIFIÉ |
| KALIX-F07751–07800 | Sous-catégories | — | NON VÉRIFIÉ |
| KALIX-F07801–07850 | Catégories personnalisées | `pages/budget_page.dart`, `pages/categories_page.dart`, `pages/transactions_page.dart` | NON VÉRIFIÉ |
| KALIX-F07851–07900 | Règles de catégorisation | `pages/import_csv_page.dart`, `services/ai_analysis_service.dart`, `services/recurring_expense_service.dart` | NON VÉRIFIÉ |
| KALIX-F07901–07950 | Catégorisation assistée | — | NON VÉRIFIÉ |
| KALIX-F07951–08000 | Historique des catégories | — | NON VÉRIFIÉ |

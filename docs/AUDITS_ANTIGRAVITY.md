# 20 audits détaillés pour un agent délégué (Antigravity ou autre)

Document écrit le 2026-12-13, en complément de `docs/CAHIER_DES_CHARGES_ANTIGRAVITY.md` (qui reste la référence pour les règles absolues et les 5 tâches déjà priorisées — ne pas les refaire ici). Chaque audit ci-dessous correspond à un domaine précis du catalogue des 8000 fonctions (`docs/FUNCTIONAL_CATALOGUE.md`), avec son identifiant `KALIX-Fxxxxx`, le constat réel (fichiers, preuve), et un critère d'acceptation vérifiable. **Un domaine à la fois** (règle du catalogue) : ne pas paralléliser plusieurs audits sur les mêmes fichiers.

Avant de commencer : lire `CLAUDE.md`, puis `docs/FUNCTIONAL_CATALOGUE.md` en entier (table complète, 160 domaines) — les 20 ci-dessous sont un sous-ensemble choisi pour démarrer, pas la totalité des manques.

---

### Audit 1 — Gestion multi-profils sur un appareil (KALIX-F00101–00150)
**Constat :** `AppScope.activeUserId` est une constante `'primary'` (`lib/services/app_scope.dart`). La base sait isoler par `userId`, mais aucun écran ne crée ni ne change de profil. **Statut : ABSENT.**
**Fait quand :** un écran permet de créer un deuxième profil local, de basculer entre profils, et que les données (comptes, transactions, budgets) de chaque profil restent strictement isolées — testé par un test qui crée 2 profils et vérifie qu'aucune donnée ne fuit de l'un à l'autre.

### Audit 2 — Préférences de confidentialité du profil (KALIX-F00351–00400)
**Constat :** seul le consentement à l'IA distante est réglable (`lib/pages/ai_page.dart`). Aucune préférence de masquage des montants, de confidentialité d'affichage, etc. **Statut : INCOMPLET.**
**Fait quand :** au moins un réglage de confidentialité réel existe (ex. masquer les montants par défaut à l'ouverture), appliqué et testé.

### Audit 3 — Récupération et clé de secours (KALIX-F00901–00950)
**Constat :** code de secours fonctionnel (`security_service.dart`) mais **sans limitation de tentatives**. Pas de clé de récupération des données si le trousseau système est perdu : seule la sauvegarde portable protège contre ça. **Statut : INCOMPLET.**
**Fait quand :** le code de secours est limité en tentatives (comme le PIN), avec test ; et le risque « trousseau perdu = données perdues sans sauvegarde » est au minimum documenté clairement dans l'app (pas juste dans la doc technique).

### Audit 4 — Application Windows / Linux / iOS natives (KALIX-F01051–01250)
**Constat :** projets présents (`windows/`, `linux/`, `ios/`) mais **jamais construits depuis ce dépôt** (catalogue, lignes 22-25). **Statut : INCOMPLET.**
**Fait quand :** `flutter build windows`/`linux`/`ios` réussissent une fois chacun (commande + sortie collées dans `docs/TESTING.md`), avec les échecs réels documentés s'il y en a (ne pas prétendre un succès non obtenu).

### Audit 5 — Notifications système (macOS/Windows/Linux) (KALIX-F01951–02000, F02301–02350, F02451–02500)
**Constat :** `lib/services/notification_service.dart` ne gère que des alertes internes à l'app ; aucun plugin de notification système sur aucune plateforme desktop. **Statut : ABSENT** (les 3).
**Fait quand :** au moins une alerte (ex. solde négatif détecté, déjà codée mais jamais appelée — voir Audit 13) déclenche une vraie notification système sur macOS, testée manuellement avec capture d'écran dans `docs/TESTING.md`.

### Audit 6 — Barre de menus macOS (KALIX-F01851–01900)
**Constat :** `macos/Runner/AppDelegate.swift`, décalages d'index déjà corrigés le 2026-12-06 (lecture de code) mais **jamais essayé en exécution réelle**. **Statut : INCOMPLET.**
**Fait quand :** chaque entrée du menu « Aller » est cliquée sur l'app construite et ouvre bien l'écran annoncé — capture d'écran ou description précise dans `docs/TESTING.md`.

### Audit 7 — Glisser-déposer macOS (KALIX-F02051–02100)
**Constat :** `desktop_drop` déclaré dans `pubspec.yaml` mais **jamais utilisé** dans le code Flutter ; seul le dépôt sur l'icône Dock (`open_file` natif) fonctionne. **Statut : INCOMPLET.**
**Fait quand :** déposer un fichier (CSV, OFX...) directement dans la fenêtre de l'app déclenche l'import, pas seulement le dépôt sur l'icône.

### Audit 8 — Répertoire et recherche de banque (KALIX-F03001–03100)
**Constat :** liste déroulante simple sans recherche (`banking_page.dart`, `_BankAuthorizationDialog`) ; table locale `bank_institutions` jamais utilisée par l'UI. **Statut : INCOMPLET.**
**Fait quand :** un champ de recherche texte filtre la liste des banques (déjà récupérée par pays, voir le sélecteur de pays ajouté le 2026-12-13), testé avec au moins 1 widget test.

### Audit 9 — Historique bancaire paginé + transactions bancaires importées jamais affichées (KALIX-F03501–03600, F03601–03650)
**Constat :** les opérations GoCardless sont importées dans `bank_transactions` (`remote_bank_service.dart`) mais **`getBankTransactions` n'est appelé par aucun écran** (`lib/pages`). Aucune pagination ni affichage. **Statut : INCOMPLET / ABSENT.**
**Fait quand :** un écran affiche les transactions bancaires importées, avec pagination, et un test vérifie qu'une transaction importée en base apparaît bien à l'écran.

### Audit 10 — Renouvellement du consentement bancaire (KALIX-F03301–03350)
**Constat :** l'expiration est détectée (statut `EX` dans `remote_bank_service.dart`) mais **aucun parcours pour renouveler** le consentement expiré. **Statut : ABSENT.**
**Fait quand :** quand une connexion expire, l'app propose un bouton « Renouveler » qui relance le parcours d'autorisation, testé avec le connecteur mocké.

### Audit 11 — Gestion des cartes bancaires (KALIX-F04001–04050)
**Constat :** table `bank_cards` existe mais **inutilisée par l'UI** ; la fiche « Moyen de paiement » du Portefeuille (`wallet_page.dart`) ne relie pas carte ↔ compte ↔ opérations. **Statut : INCOMPLET.**
**Fait quand :** une carte créée dans le Portefeuille est liée à un compte réel, et les opérations de ce compte affichent de quelle carte elles viennent (si l'information existe à l'import).

### Audit 12 — Export des données bancaires dans la sauvegarde (KALIX-F04901–04950)
**Constat :** l'export CSV des transactions existe, mais la sauvegarde complète (`backup_service.dart`) **n'inclut pas** `bank_transactions` ni les connexions bancaires. **Statut : INCOMPLET.**
**Fait quand :** une sauvegarde portable restaurée récupère aussi les transactions bancaires importées et les connexions — testé par un cycle sauvegarde → suppression → restauration.

### Audit 13 — Alerte de solde négatif jamais déclenchée (KALIX-F04251–04300, lié à notifications)
**Constat :** `notification_service.dart` contient `checkNegativeBalance()` mais **cette méthode n'est appelée nulle part** dans le code. Règle écrite, jamais active. **Statut : INCOMPLET.**
**Fait quand :** `checkNegativeBalance()` est appelée à un moment pertinent (ex. après chaque transaction ou au chargement du compte), avec un test qui vérifie qu'une alerte apparaît pour un solde négatif simulé.

### Audit 14 — Frais bancaires, commissions, intérêts (KALIX-F04301–04400)
**Constat :** aucune catégorie ni détection dédiée pour les frais bancaires ou intérêts. **Statut : ABSENT** (les deux).
**Fait quand :** au moins une catégorie « Frais bancaires » existe par défaut et une règle simple (mot-clé dans le libellé, ex. « COTIS », « FRAIS », « AGIOS ») la propose automatiquement à l'import — avec test.

### Audit 15 — État de santé des connecteurs vs Centre de Santé (KALIX-F04451–04500)
**Constat :** `bank_provider_page.dart` a un test ponctuel de joignabilité ; le vrai « Centre de Santé » (`health_center_page.dart`) ne contrôle que les données locales, pas les connecteurs bancaires. **Statut : INCOMPLET.**
**Fait quand :** le Centre de Santé affiche aussi l'état de santé des connecteurs bancaires configurés (dernière vérification, résultat), pas seulement les données locales.

### Audit 16 — Mode multi-banques et vue consolidée (KALIX-F04951–05100)
**Constat :** le code supporte plusieurs connexions (`getConnections`), mais un seul connecteur est configurable en pratique et jamais essayé en réel ; la vue consolidée (`totalsByCurrency`) n'inclut pas les données bancaires importées. **Statut : INCOMPLET.**
**Fait quand :** au moins deux connexions bancaires simultanées (même fictives en test) apparaissent correctement séparées à l'écran, et leurs soldes/opérations entrent dans les totaux consolidés.

### Audit 17 — Rapprochement bancaire réel (KALIX-F03651–03700)
**Constat :** le pointage dans `transactions_page.dart` est manuel, ligne par ligne ; **aucun rapprochement automatique** entre une opération bancaire importée et une transaction locale déjà saisie (pour éviter les doublons de saisie manuelle + import). **Statut : INCOMPLET.**
**Fait quand :** quand une opération importée correspond (date + montant proches) à une transaction locale déjà existante, l'app le signale et propose de fusionner plutôt que dupliquer — testé avec des cas réels de correspondance et de non-correspondance.

### Audit 18 — Parité des fonctionnalités entre plateformes (KALIX-F02951–03000)
**Constat :** aucune matrice ni test de parité ; seules macOS et Linux ont des raccourcis clavier complets (catalogue, ligne 60). **Statut : ABSENT.**
**Fait quand :** un tableau simple (dans `docs/SPECIFICATIONS.md` ou équivalent) liste, par plateforme (macOS/Windows/Linux/Android/iOS/Web), ce qui marche réellement — pas une nouvelle fonctionnalité, un audit honnête à jour.

### Audit 19 — Comptes à terme et prêts immobiliers détaillés (KALIX-F04101–04150, F04201–04250)
**Constat :** aucun type de compte à terme ; les prêts (`patrimoine_page.dart`) ne stockent qu'un montant générique, sans taux, échéancier ni capital restant dû. **Statut : ABSENT / INCOMPLET.**
**Fait quand :** un prêt immobilier peut être saisi avec montant, taux, durée, et affiche un tableau d'amortissement calculé (pas de connexion bancaire requise, pur calcul local) — avec test sur un cas connu (vérifier les mensualités contre un calcul de référence).

### Audit 20 — Import de relevé PDF (KALIX-F04851–04900)
**Constat :** un PDF ne peut être joint qu'en justificatif (`document_service.dart`) ; **aucune extraction d'opérations** depuis un PDF de relevé. **Statut : ABSENT.**
**Fait quand :** reconnaître que l'extraction fiable depuis un PDF est complexe (mise en page variable par banque) — ne pas promettre un import universel. Un premier pas acceptable : extraire le texte brut d'un PDF et permettre à l'utilisateur de coller/corriger manuellement les lignes dans l'écran d'import CSV existant, plutôt qu'un parseur magique non fiable.

---

## Rappel
Chaque audit terminé se documente à l'endroit prévu par `CLAUDE.md` (CHANGELOG, DECISIONS, KNOWN_ISSUES, TESTING selon le cas) et se fait valider par un commit proposé à Loïs — jamais commité ni poussé sans son accord explicite.

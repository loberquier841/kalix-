# Feuille de route KALIX

Ordre imposé par le brief ; chaque phase se termine par `flutter analyze` sans erreur et `flutter test` entièrement vert.

## État au 2026-12-16, fin du programme faisable sans appareil ni décision
Restent, et pourquoi :
- Synchronisation Wi-Fi automatique : à concevoir après l'essai réel du transfert Mac + Android.
- IA locale (vrai modèle) : demande de choisir et télécharger un modèle.
- NFC : l'usage attendu n'est pas défini, et il faut le téléphone.
- Bridge / Crédit Agricole : périmètre « un peu plus que lecture seule » à préciser, et connexion réelle avec Loïs.
- Refonte de l'interface : direction visuelle à valider avec Loïs.

## Programme de travail continu — 4h, par lot, sans pause (défini avec Loïs le 2026-12-16)
Travail non-stop, un lot à la fois, chaque lot sur un chantier différent pour que tout avance en parallèle. **10 minutes avant la fin des 4h** : revue complète (`flutter analyze` + `flutter test`), puis rapport honnête lot par lot (fait / pas fait / ce qu'il reste et combien de temps ça prendrait). Case cochée + lien `CHANGELOG.md` une fois un lot traité ; Loïs voit l'avancement sans suivre chaque étape, je choisis moi-même l'ordre exact à l'intérieur de chaque chantier.

**Limite posée dès maintenant, pour ne pas surprendre en fin de session** : cet environnement n'a ni appareil Android/iOS physique, ni lecteur NFC, ni deuxième machine pour tester une synchronisation réelle entre deux appareils. Le NFC et le test de synchronisation Wi-Fi bout en bout entre deux appareils physiques ne peuvent donc pas être vérifiés ici — j'écris et teste le code (logique, chiffrement, protocole) autant que possible en isolation, et je le dis clairement dans le rapport final plutôt que de prétendre que c'est vérifié.

### Chantier 1 — Sécurité et intégrité des données
- [x] Revue des points S1/S2/S5 de `SECURITY.md` — tous les trois confirmés corrigés et vérifiés (2026-12-16)
- [x] Test de restauration automatisé de bout en bout (sinistre complet : base supprimée puis reconstituée) (2026-12-16)
- [ ] Étude SQLCipher (chiffrement intégral) : faisabilité et plan de migration écrits — **pas de migration réelle des données sans accord explicite de Loïs sur l'étape précise**, conformément à CLAUDE.md

### Chantier 2 — Synchronisation Mac ↔ Android (Wi-Fi local)
- [ ] Modèle de compte lié à plusieurs appareils (un compte local, plusieurs appareils appairés) — socle de données et règles d'appairage
- [ ] Transport réseau local (TCP/TLS ou Noise) entre deux instances de `LocalSyncService`/`SecurePairingService`, testé par un test d'intégration simulant deux appareils dans le même process
- [ ] Résolution de conflits et journal de synchronisation
- [x] Première étape : copie ponctuelle chiffrée d'un appareil à l'autre par Wi-Fi (2026-12-16), écran « Transfert Wi-Fi »
- [ ] Essai réel avec Loïs sur son Mac et son Android (prévu à la fin de la session de travail)

### Chantier 3 — Modules financiers
- [x] Plafonds de dépenses contournables via le dialogue complet de transaction (corrigé 2026-12-15)
- [x] `getAccountBalanceHistory` ignorait les remboursements (corrigé 2026-12-16)
- [x] Même oubli des remboursements dans 4 services réellement utilisés (corrigé 2026-12-16)
- [x] « Reports de budget » — ajouté 2026-12-16, limité au seul mois précédent (pas de chaînage multi-mois)
- [ ] Plafond de dépenses « bloquant » (empêcher réellement de dépasser, pas seulement avertir)
- [ ] Compte à terme : champs échéance / taux / blocage de retrait manquants
- [x] Sous-catégories, un niveau (2026-12-16) ; totaux par parent restent à faire
- [x] Étiquettes de transaction — saisie, recherche, sauvegarde (2026-12-16) ; filtre dédié et export CSV restent à faire
- [ ] Remboursements partiels (lier une dépense à son remboursement) — catalogue, ligne 117
- [ ] Budgets hebdomadaires/annuels/personnalisés — catalogue, lignes 143–145

### Chantier 4 — Automatisations, NFC, IA locale
- [ ] Automatisations existantes (récurrences, règles de catégorisation) : combler les lacunes connues (`RecurringTransactionService` mort à documenter/supprimer si confirmé)
- [ ] Import de relevés bancaires (CSV/OFX/QIF) et export des relevés — automatiser le rapprochement avec les transactions existantes
- [ ] Connexions bancaires (Bridge, dont Crédit Agricole) : automatiser au maximum le rafraîchissement et la catégorisation à l'import — **le parcours Bridge réel reste non testé dans l'interface Flutter ici** (seul le connecteur Dart a été exercé)
- [ ] NFC : écrire le code d'intégration (lecture de carte/paiement sans contact) — **non testable sans lecteur NFC physique**, à documenter comme tel
- [ ] IA locale réelle : runtime (`llama_cpp_dart` ou autre) et modèle, en remplacement des outils déterministes actuels — gros chantier, avancer par étapes vérifiables

### Chantier 5 — Refonte de l'interface et questionnaire de personnalisation
- [x] Questionnaire d'onboarding : les objectifs choisis déterminent les cartes du tableau de bord (2026-12-16). `ConfigurationService` reste non branché
- [ ] Cohérence visuelle mobile/PC (design system KALIX, déjà partiellement fait sur le site — à vérifier côté app)
- [ ] Notifications : étendre `notification_service.dart`/`notifications_page.dart` (plus de types d'alerte, réglages fins par catégorie/compte)
- [ ] Réglages (`SettingsPage`) : développer les options encore sommaires (à inventorier avant de coder)

### Autres éléments déjà identifiés
- [ ] `RecurringTransactionService` mort (227 lignes, doublon) — supprimer seulement si Loïs confirme qu'aucun usage n'est prévu
- [ ] P0 — données personnelles dans l'historique Git public : en attente d'autorisation explicite de Loïs pour une réécriture d'historique
- [ ] Parcours Bridge complet testé dans l'interface Flutter
- [ ] Continuer l'audit méthode par méthode des services financiers restants
- [ ] Étendre la couverture de tests directs des services encore à zéro test direct

## Phase 1–3 — Audit, documentation, centralisation (en cours)
- [x] Audit des emplacements, du code, des tests (2026-12-06)
- [x] Documentation de reprise (ce dossier)
- [x] Compilation rétablie : 0 erreur, 391/391 tests (2026-12-06)
- [x] Dépôt préparé localement dans `/Users/loisberquier/kalix-repo` (2026-12-06)
- [x] Publication sur `github.com/loberquier841/kalix-` (2026-12-06, public)
- [ ] Décisions ouvertes DEC-025 à DEC-029 (DEC-024 tranchée le 2026-12-06) (docs/DECISIONS.md)

## Phase 4 — Stabilisation (priorité immédiate)
1. ~~Rétablir la compilation~~, ~~tests autonomes~~, ~~tests d'appairage~~ — faits le 2026-12-06.
2. ~~Débloquer les builds natifs~~ — `flutter_llama` retiré (DEC-024), 2026-12-06.
5. Activer `flutter_lints` (le déplacer en `dev_dependencies`).
6. Lancer l'application sur macOS et sur le Redmi Note 14, établir une checklist manuelle.

## Phase 5 — Sécurité
1. S1 : verrouillage en échec fermé (fail-closed) avec écran d'erreur explicite.
2. S2 : supprimer la clé éphémère ou lever une erreur si aucun store n'est configuré.
3. S5 : condensat du code de secours.
4. Étude SQLCipher (`sqflite_sqlcipher` / `sqlite3` + SQLCipher) avec migration de la base en clair, test sur Android et macOS.
5. Clé de signature Android de release (hors Git), procédure de sauvegarde de la clé.
6. Test de restauration automatisé de bout en bout.

## Phase 6 — Fonctionnalités
1. Brancher `ModuleRegistry` (espaces actifs par défaut, désactivables).
2. Unifier le questionnaire (`OnboardingPage` + `ConfigurationService`), centre de configuration.
3. Migration `applicationId` → `fr.kalix.kalix` avec export/import guidé.
4. Interface Android dédiée, typographies, design system KALIX.
5. IA locale réelle : mesure de Qwen 2.5 0.5B via un runtime à choisir (`flutter_llama` corrigé, `llama_cpp_dart` ou autre) sur M2 et Redmi ; téléchargement réel vérifié (somme SHA-256) ou import de fichier.
6. Documents, puis organisation (notes, listes, rappels).

## Phase 7 — Synchronisation
Transport local (TCP/TLS ou Noise), appairage à usage unique, anti-rejeu, résolution de conflits, journal, révocation ; tests Mac ↔ Android.

## Phase 8 — Site Internet
Voir WEBSITE_SPECIFICATIONS.md et WEBSITE_ARCHITECTURE.md.

## Phase 9 — Publication
Voir RELEASE_PROCESS.md. Android puis macOS.

# Feuille de route KALIX

Ordre imposé par le brief ; chaque phase se termine par `flutter analyze` sans erreur et `flutter test` entièrement vert.

## File d'attente des prochains lots (2026-12-16)
Liste de suivi pour les sessions de travail continu (audit → correction → test → documentation, sans pause) : chaque ligne devient une entrée `CHANGELOG.md`/`docs/KNOWN_ISSUES.md` une fois traitée, cochée ici en retour. Ordre de priorité fixé par DEC-039 : intégrité des données > sécurité > synchronisation Mac-Android > fonctions financières > automatisations > IA locale > UX > autres plateformes. Je choisis moi-même l'ordre exact dans cette liste ; Loïs voit juste ce qui est fait (case cochée + lien CHANGELOG).

- [x] Plafonds de dépenses contournables via le dialogue complet de transaction (corrigé 2026-12-15)
- [x] `getAccountBalanceHistory` ignorait les remboursements (corrigé 2026-12-16, code pas encore utilisé par un écran)
- [x] Même oubli des remboursements dans 4 services réellement utilisés (tableau de bord, prévisions, rapports, IA) (corrigé 2026-12-16)
- [ ] Plafond de dépenses « bloquant » (empêcher réellement de dépasser, pas seulement avertir) — décision produit à trancher avec Loïs avant de coder (comportement différent d'une simple validation)
- [x] « Reports de budget » — ajouté 2026-12-16, limité au seul mois précédent (pas de chaînage multi-mois)
- [ ] Compte à terme : champs échéance / taux / blocage de retrait manquants
- [ ] Sous-catégories (hiérarchie parent/enfant) — fonctionnalité absente (catalogue, ligne 156)
- [ ] Étiquettes de transaction (tags libres en plus de la catégorie) — fonctionnalité absente (catalogue, ligne 129)
- [ ] Remboursements partiels (lier une dépense à son remboursement) — fonctionnalité absente (catalogue, ligne 117)
- [ ] Budgets hebdomadaires/annuels/personnalisés (seule la période mensuelle existe) — fonctionnalité absente (catalogue, lignes 143–145)
- [ ] `RecurringTransactionService` mort (227 lignes, doublon de `RecurringRuleService`) — supprimer seulement si Loïs confirme qu'aucun usage n'est prévu
- [ ] P0 — données personnelles dans l'historique Git public : en attente d'autorisation explicite de Loïs pour une réécriture d'historique (`git filter-repo` + push forcé)
- [ ] Étude SQLCipher (chiffrement intégral de la base) — lot à part, pas à improviser (Phase 5.4)
- [ ] Parcours Bridge complet testé dans l'interface Flutter (seul le connecteur Dart a été exercé directement à ce jour)
- [ ] Continuer l'audit méthode par méthode des services financiers restants (sur le modèle de `getAccountBalances`/`getAccountBalanceHistory`) pour trouver d'autres incohérences de calcul
- [ ] Étendre la couverture de tests directs des services encore à zéro test direct (vérifier au fur et à mesure, ne pas supposer)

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

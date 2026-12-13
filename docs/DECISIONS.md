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

### DEC-035 | 2026-12-13 | ACTIVE | Fournisseur bancaire de référence : Powens
Décidé par Loïs : **Powens** (ex-Budget Insight) devient le fournisseur de données bancaires de référence pour KALIX (AIS, lecture seule), au lieu de GoCardless. Raison donnée : plus gros acteur français, meilleure couverture bancaire, programme Launchpad pour les startups. *(Révise DEC-018, qui ne citait Powens que comme fournisseur étudié mais refusé explicitement — `UnsupportedError` dans `bank_provider_registry.dart`.)*

Conséquences :
- Un connecteur Powens réel existe désormais dans `connector/` (`lib/powens_client.dart`, `lib/powens_normalizer.dart`, `bin/server_powens.dart`), bâti sur la documentation officielle (docs.powens.com) lue le 2026-12-13 — endpoints `/auth/init`, `/auth/token/code`, la webview `webview.powens.com/{lang}/connect`, `/users/{id}/connections`, `/users/{id}/accounts`, `/users/{id}/accounts/{id}/transactions`. Testé (35 tests, mocks HTTP) ; **jamais essayé avec un vrai compte Powens**.
- GoCardless reste dans le code (`connector/bin/server.dart`) : rien n'est supprimé. Le choix du fournisseur actif se fait en choisissant quel connecteur Loïs héberge (`server.dart` ou `server_powens.dart`), configuré côté app via `bank_provider_registry.dart`/l'URL du connecteur — aucun changement côté app Flutter n'est nécessaire, le protocole HTTP exposé par les deux connecteurs est identique.
- `PowensBankProvider` (`app/lib/services/banking/powens_bank_provider.dart`) et `bank_provider_registry.dart` doivent être mis à jour pour ne plus lever `UnsupportedError` sur Powens (reste à faire, voir `docs/KNOWN_ISSUES.md`).
- Accès production : nécessite que Loïs crée un compte développeur sur le portail Powens (console Powens), obtienne `client_id`/`client_secret` d'application, et demande l'accès production via le programme Launchpad en expliquant le projet. **Non gratuit en production** (tarif sur demande, selon le nombre de comptes connectés actifs) ; le sandbox de développement est gratuit. Claude ne demandera, ne recevra et ne saisira jamais ces identifiants lui-même.

### DEC-024 | 2026-12-06 | ACTIVE | Retrait temporaire de `flutter_llama`
Sur instruction de Loïs (« faire l'app »), `flutter_llama` 1.2.1 est retiré de `app/pubspec.yaml` : il bloquait les builds macOS et Android et aucun fichier de `lib/` ne l'utilisait. Son test optionnel est archivé dans `docs/history/ai/`. L'IA reste en mode outils déterministes ; le runtime LLM sera réévalué en phase IA, avec mesures sur M2 et Redmi.

### Repris sans changement
- DEC-010 (tests) : cible `flutter analyze` 0 erreur et `flutter test` vert avant toute livraison ; couverture chiffrée non mesurée à ce jour.
- DEC-011 (versions) : SemVer `x.y.z+build`, tags annotés, CHANGELOG, artefacts sur GitHub Releases après accord.
- DEC-008 (design) : un seul système de tokens ; palette noir profond, anthracite, blanc, gris clair, or discret ; Outfit / Work Sans / Fira Code.

## Décisions ouvertes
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

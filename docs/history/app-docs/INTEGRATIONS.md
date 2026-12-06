# Intégrations optionnelles et limites réelles

Ce document décrit ce qui est réellement branché dans KALIX. Aucune intégration
n'est active par défaut : l'application reste utilisable hors ligne avec les
comptes, budgets, transactions et sauvegardes locaux.

## GoCardless Bank Account Data

### Service distant (`connector/`)

- Paquet Dart autonome (sans Flutter), exécuté par l'utilisateur.
- Configuration **uniquement** par variables d'environnement :
  `GOCARDLESS_SECRET_ID`, `GOCARDLESS_SECRET_KEY`, `KALIX_REDIRECT_URL`,
  `PORT`, `GOCARDLESS_BASE_URL` optionnel.
- Endpoints officiels utilisés : `/api/v2/token/new/`,
  `/api/v2/token/refresh/`, `/api/v2/institutions/`,
  `/api/v2/agreements/enduser/`, `/api/v2/requisitions/`, puis
  `/api/v2/accounts/{id}/details|balances|transactions/`.
- Jetons et secrets conservés **en mémoire uniquement** dans le processus du
  connecteur. Aucun fichier de jeton, aucun secret dans le code source, aucune
  clé via `String.fromEnvironment`.
- Serveur lié à `127.0.0.1` par défaut ; CORS désactivé. Avant une exposition
  réelle : authentification, TLS, limitation de débit et journalisation sûre
  sont à ajouter.
- Booked et pending sont fusionnés, les montants sont convertis en centimes
  entiers sans virgule flottante, et les doublons sont détectés par identifiant
  ou empreinte locale non cryptographique.
- Codes de statut GoCardless transmis tels quels ; expiration, suspension,
  refus et erreurs API remontés à l'application.

### Application Flutter

- Aucun secret GoCardless dans KALIX. L'application connaît seulement l'URL du
  connecteur et un identifiant de session opaque.
- L'URL doit être HTTPS, sauf `localhost`/`127.0.0.1` en développement.
- Une case à cocher explicite est requise avant la création de la requisition.
  L'autorisation bancaire se fait dans le navigateur de la personne ; le retour
  dans l'application se fait manuellement puis le statut est vérifié par
  interrogations de la requisition (`Vérifier`). Il n'y a **pas** de deep link
  universel automatique dans cette version.
- Les opérations ne sont importées que sur action explicite, dans la table
  locale `bank_transactions` (jamais dans les transactions budgétaires), avec
  détection de doublons par empreinte.
- La déconnexion supprime la requisition côté connecteur ; l'utilisateur peut
  choisir de supprimer aussi les opérations importées.
- Tests : faux serveur HTTP (`MockClient`) pour le client Flutter et
  faux serveur HTTP pour le connecteur. **Aucune connexion bancaire réelle**
  n'a été effectuée ni prétendue.

## Gemini

- Fournisseur optionnel basé sur l'API Interactions v1 de Google
  (`POST https://generativelanguage.googleapis.com/v1/interactions`), modèle
  par défaut `gemini-3.8-flash`, modèle alternatif `gemini-4-hydrogen`, ou
  identifiant personnalisé.
- Le fournisseur par défaut reste `NoOpAiProvider` : aucun appel réseau sans
  configuration, clé et consentement explicite.
- La clé API est lue dans le trousseau système via `SecureStorageKeyStore`,
  jamais dans `SharedPreferences` ni dans une variable d'environnement.
  Les préférences ne contiennent que le fournisseur, le modèle, l'URL et le
  consentement. La clé peut être remplacée ou révoquée depuis les réglages IA.
- Seuls le message saisi et l'historique de la conversation sont envoyés.
  Aucune donnée financière n'est jointe automatiquement et aucune opération
  financière n'est déclenchée par Gemini.
- `store: false` demande à Google de ne pas conserver l'interaction. Cela ne
  remplace pas une décision juridique ou contractuelle sur le traitement des
  données ; pour une clé de production protégée côté serveur, un relais
  serveur dédié reste nécessaire.
- Erreurs typées : clé absente/invalide/révoquée, quota, erreur serveur,
  timeout, réponse vide ou invalide. La clé est retirée des messages d'erreur.
- Tests : `MockClient` uniquement. **Aucun appel Gemini réel** n'a été effectué.

## Identité visuelle

- Sources SVG et PNG dans `assets/branding/`, icône canonique sans texte dans
  `assets/kalix_icon.png`.
- Icônes natives générées pour Android, iOS, macOS, Windows, Linux et Web.
- Voir `docs/BRANDING.md` pour les chemins exacts et la régénération.

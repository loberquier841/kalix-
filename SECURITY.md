# Sécurité de KALIX — état réel et limites

Aucun audit externe n'a été réalisé. KALIX ne doit pas être présenté comme « sécurisé » sans réserve.
Constats issus de la lecture du code le 2026-12-06 (commit `8b39e8d`).

## Ce qui existe
| Domaine | Implémentation | Fichier |
|---|---|---|
| Chiffrement au repos | AES-256-GCM **par champ** (montant, description, note…) avec préfixe `tena1:` ; le fichier SQLite lui-même n'est pas chiffré | `lib/services/crypto_service.dart` |
| Clé maîtresse | `flutter_secure_storage` : Keychain (iOS/macOS, non synchronisée iCloud), Android Keystore, DPAPI, libsecret ; migration de l'ancienne clé `tena_budget_master_key` | `lib/services/secure_key_store.dart` |
| Repli en clair | `PreferencesKeyStore` (SharedPreferences) désactivé par défaut (`_allowPlaintextFallback = false`) | `crypto_service.dart`, `main.dart` |
| Erreurs crypto | `CryptoException` : un montant indéchiffrable lève une erreur au lieu de devenir 0 | `crypto_service.dart` |
| PIN ou mot de passe | 4–8 chiffres, ou 10 caractères avec majuscule, minuscule et chiffre ; condensat Argon2id (19 Mio, 2 passes) + sel depuis le 2026-12-26, les anciens condensats SHA-256 sont convertis au premier déverrouillage réussi ; stocké dans le trousseau, comparaison à temps constant, temporisation après échecs | `security_service.dart`, `pages/lock_screen.dart` |
| Biométrie | `local_auth`, uniquement en complément du PIN | `security_service.dart` |
| Sauvegardes portables | Argon2id (repli PBKDF2-HMAC-SHA256) + AES-GCM, paramètres bornés | `backup_service.dart` |
| IA distante | Gemini désactivé sans consentement explicite **et** clé ; clé dans le trousseau | `ai_provider.dart` |

## Faiblesses identifiées
| # | Gravité | Problème |
|---|---|---|
| S1 | Haute | **Déverrouillage par défaut en cas d'erreur** : `hasPin()`/`hasLock()` renvoient `false` si le trousseau échoue → l'application s'ouvre sans PIN. <br>**CORRIGÉ et commité (`8e4661a`), vérifié le 2026-12-13 (`flutter test test/services/security_fail_closed_test.dart` : 9 réussis) : `hasPin`/`hasLock`/`biometricsEnabled` lèvent `SecurityStorageException` ; `main.dart` reste verrouillé et `LockScreen` affiche « Réessayer » ; action sensible des sauvegardes refusée. Non essayé sur un appareil réel (seulement en test automatisé).** |
| S2 | Haute | **Clé éphémère silencieuse** : sans `SecretKeyStore` configuré, `CryptoService` chiffre avec une clé de session non persistée → données illisibles au redémarrage. <br>**CORRIGÉ et commité (`8e4661a`) : `CryptoService` lève `KEYSTORE_NOT_CONFIGURED` au lieu d'utiliser une clé de session. Les tests installent `MemoryKeyStore` (`test/helpers/`).** |
| S3 | Moyenne | Base SQLite non chiffrée **comme fichier** : structure des tables, identifiants (`id`, `account_id`, `userId`) et indicateurs (`is_deleted`) lisibles en clair à même le fichier `.db`. **Précision apportée le 2026-12-15** (relecture du code, `lib/services/database_service.dart::_toRow`, et `test/encryption_cycle_test.dart` : montant, catégorie, description, date et note *sont* chiffrés champ par champ — l'énoncé précédent de ce constat était inexact sur ce point). Reste exposé en clair si le fichier `.db` est extrait : structure des tables, comptage de lignes, et les identifiants eux-mêmes (sans leur contenu). SQLCipher (chiffrement du fichier entier) non intégré — évaluation demandée par le cahier des charges KALIX V3 (LOT 15, DEC-039) : aucun package SQLCipher présent dans `pubspec.yaml` à ce jour ; migration des bases existantes non triviale, à traiter comme un lot à part avec tests de migration réels avant toute intégration. |
| S4 | Moyenne | **Atténué le 2026-12-26** (Argon2id). Une ancienne version de l'app ne sait pas lire le nouveau condensat. PIN :  un PIN à 4 chiffres reste cassable hors ligne si le condensat fuit (atténué par le stockage dans le trousseau). |
| S5 | Moyenne | Code de secours stocké **en clair** dans le trousseau et comparé avec `==` (non constant). <br>**CORRIGÉ et commité (`8e4661a`), vérifié le 2026-12-13 : code de secours stocké sous forme de condensat salé, comparaison à temps constant, ancien code en clair migré à la première vérification réussie. Tests : `security_fail_closed_test.dart`.** |
| S6 | Moyenne | Release Android signée avec la clé debug. |
| S7 | Info | `_FallbackKeyStore.read()` avale l'erreur du keystore principal ; si le repli est activé un jour, il bascule silencieusement en clair. |
| S8 | Info | Transfert Wi-Fi (2026-12-16) : HTTP sur le réseau local, contenu chiffré de bout en bout (Argon2id + AES-GCM, code de 80 bits jamais transmis). Restent visibles sur le réseau : l'existence du transfert et sa taille ; un tiers sur le même réseau peut le faire échouer. Pas d'audit externe, pas encore essayé sur appareils réels. Aucune synchronisation continue : ne pas l'annoncer. |
| S9 | Info | `apps/web` : next-auth + bcrypt + middleware : surface serveur inutile pour un site vitrine. |
| S10 | Moyenne | **Notifications en clair** dans `SharedPreferences` (constaté le 2026-12-16). <br>**CORRIGÉ le 2026-12-16 (non commité)** : chiffrées via `CryptoService`, anciennes entrées chiffrées à la première lecture. Tests : `notification_rules_month_test.dart`. |
| S11 | Moyenne | **Conversations IA en clair** (titres et messages, tables `ai_conversations` / `ai_messages`, constaté le 2026-12-16). <br>**CORRIGÉ le 2026-12-16 (non commité)** : chiffrées via `CryptoService`, lignes existantes chiffrées à la première lecture. Tests : `ai_conversation_service_test.dart`. Les anciennes valeurs peuvent subsister dans les pages libres du fichier SQLite ou d'anciennes copies. |
| S12 | ~~Moyenne~~ | **Corrigé le 2026-12-26 (Lot 23).** Les justificatifs (images, PDF) sont chiffrés au repos (AES-256-GCM, en-tête `KXB1`, même clé que la base) ; les fichiers déjà présents en clair sont chiffrés sur place au prochain démarrage (`document_service_test.dart`). Ouverts hors de l'app, ils sont illisibles. |

## Précisions du 2026-12-26
- **S3 en pratique** : une personne qui copie le fichier `.db` ne lit ni montants ni libellés, mais voit combien de lignes existent et comment elles sont liées. Résolu seulement par SQLCipher ([étude](docs/SQLCIPHER_STUDY.md), non implémenté).
- **S6** : la signature de publication est prête (`android/key.properties`) ; la clé reste à créer par Loïs. Tant qu'elle n'existe pas, la release reste signée en debug.
- **S7** : limite assumée. Le repli est désactivé (`_allowPlaintextFallback = false`) ; son comportement est couvert par `crypto_service_secure_fallback_test.dart`. Ne pas l'activer.
- **S8** : limite assumée et documentée ci-dessus.
- **S9** : `apps/web` n'existe pas dans ce dépôt (archive `KALIX/` seulement). Sans objet ici.

## Protections ajoutées (2026-12-26)
- PIN propre à chaque profil (facultatif) ; un profil sans PIN reste protégé par celui de l'app. Le code de secours ouvre tous les profils.
- Verrouillage après inactivité (5 min par défaut), en plus du verrouillage en arrière-plan.
- PIN ou biométrie redemandé avant l'export CSV et la déconnexion d'une banque (les sauvegardes le faisaient déjà).
- Presse-papiers vidé après 45 s pour le CSV et la clé de secours du compte.
- Android : captures d'écran bloquées dans toute l'app (`FLAG_SECURE`), non vérifié sur téléphone.
- Journal chiffré des déverrouillages, alerte après 3 codes faux en 2 minutes.
- Masquage des montants par profil (affichage seulement). KALIX n'envoie aucune notification système : rien n'apparaît sur l'écran de verrouillage.
- Justificatifs chiffrés au repos (Lot 23). Un export CSV redemande le code avant d'être généré (`transactions_page.dart`). Les tickets scannés (copies temporaires) sont effacés après l'import, jamais un fichier choisi par la personne.

## Ce que KALIX écrit sur le disque (inventaire, Lot 23)
| Écriture | Emplacement | Au repos |
|---|---|---|
| Base SQLite | dossier de données de l'app | champs sensibles chiffrés (`tena1:`) ; fichier `.db` non chiffré en lui-même |
| Justificatifs | `kalix_attachments/<profil>/` | **chiffrés** (`KXB1`, depuis le Lot 23) |
| Sauvegardes locales/portables | dossier choisi | chiffrées (AES-GCM ; portable : Argon2id) |
| Ticket scanné (temporaire) | cache système | effacé dès l'import terminé |
| Export CSV | chemin choisi par la personne | en clair, mais seulement après ressaisie du code |
| Copie pour « Ouvrir » un justificatif | `cache/kalix_open/` | en clair, transitoire, remplacée à chaque ouverture |

## Pas fait
Épinglage de certificat (la banque passe par le serveur : à concevoir avec lui), détection root/jailbreak, attestation d'intégrité, obfuscation Dart (`--obfuscate --split-debug-info` au moment de la release), KDF Argon2id pour le PIN et mot de passe long (DEC-043).

## Durcissement mobile (Lot 19, 2026-12-26)
| Protection | État |
|---|---|
| Clé de chiffrement dans le trousseau système (Keychain iOS / Keystore Android) | **fait** (`SecureStorageKeyStore`, repli `PreferencesKeyStore` désactivé) |
| Verrouillage automatique après inactivité (délai réglable) | **fait** (`main.dart`, minuteur d'inactivité ; réglage dans Sécurité) |
| Blocage des captures d'écran (pages sensibles) | **fait** sur Android (`FLAG_SECURE`) ; iOS/desktop : non applicable / à vérifier sur appareil |
| Re-authentification avant action sensible (export, sauvegarde, transfert, déconnexion banque, suppression de compte) | **fait** (`confirmIdentity` / `_authorizeSensitiveAction`) |
| Nettoyage automatique du presse-papiers (montant/IBAN/clé copiés) | **fait** (`copySensitive`, effacement après 45 s si rien d'autre n'a été copié) |
| Détection root/jailbreak (avertir, jamais bloquer) | **fait au mieux** (`DeviceIntegrityService` : indicateurs connus ; bannière dans Sécurité ; ne refuse aucune donnée) |
| Épinglage de certificat sur les appels Bridge, sans repli silencieux | **reporté au Jour 3** (dépend de l'intégration Bridge ; principe retenu : bloquer et avertir, jamais continuer en clair) |
| Obfuscation R8/ProGuard du code de release Android | à activer à la release (`flutter build apk --obfuscate --split-debug-info=...`), cf. RELEASE_PROCESS.md |
| Attestation d'intégrité (Play Integrity / App Attest) | **reporté** (piste documentée, trop lourd cette semaine) |

## Cryptographie et anti-arnaque (Lot 20, 2026-12-26)
- Architecture des clés : voir `docs/CRYPTO_ARCHITECTURE.md` (chaque clé, où elle vit, sa protection, perte).
- Écran d'aide anti-arnaque (`ScamHelpPage`, accessible depuis Sécurité) : rappelle que KALIX ne demande JAMAIS le PIN, le mot de passe ni un export par téléphone, SMS ou email.
- **Attaques menées (point 4) :**
  - (a) Extraire la clé/les libellés d'une sauvegarde ou du fichier de base sans passer par le déverrouillage → **bloqué** (`backup_key_exposure_test.dart`, `crypto_service` : tout est chiffré AES-GCM, clé hors fichier).
  - (b) Déclencher une réinitialisation de mot de passe sur un compte tiers en ne connaissant que l'email → **sans objet dans l'app** : DEC-044 a écarté la réinitialisation par email. La récupération côté compte distant passe par le code de secours, avec limite de tentatives et expiration (API testée, `deploy/web-worker/test/api.test.mjs`, 28/28).
  - (c) Hameçonnage « faux support KALIX » demandant le PIN ou un export → **l'app ne demande cela nulle part** ; l'écran anti-arnaque indique que ce serait toujours une arnaque.
- **Fenêtre de prudence après réinitialisation par email (point 3) : sans objet** — DEC-044 n'autorise pas la réinitialisation par email ni la clé séquestrée. À revoir seulement si cette décision change.
- **Reste à faire (non bloquant aujourd'hui) :**
  - Point 5 — parcours « vrai client » de bout en bout avec banque en bac à sable : dépend du Jour 3 (connexion Bridge). Le questionnaire, les transactions, budgets et rapports sont déjà couverts par les tests ; la partie banque est à rejouer au Jour 3.
  - Point 6 — mêmes attaques (réinitialisation sur compte tiers, hameçonnage) à tester côté **site vitrine** : à reprendre au Jour 6/10 ; rien de spécifique à corriger côté app aujourd'hui.

## Attaques rejouées (2026-12-27)
| Attaque | Résultat |
|---|---|
| Force brute du code PIN | Attente 5 s, 15 s, 60 s, puis 5 min après 10 échecs et 1 h après 15, conservée après redémarrage (`security_attack_test.dart`). Limite : avancer l'horloge de l'appareil raccourcit l'attente. |
| Secrets dans les journaux | Aucun affichage de PIN, mot de passe, jeton ou clé trouvé dans `app/lib` (recherche dans le code, pas une preuve sur appareil). |
| Fichiers importés abîmés ou piégés | 300 fichiers aléatoires et 100 faux classeurs : refus propre (`hostile_import_test.dart`). |
| Formules cachées dans un export CSV | Neutralisées par une apostrophe, retirée à l'import. |
| Requêtes absurdes, injection SQL, jeton démesuré, essais répétés sur le serveur | Refusés (`deploy/web-worker/test/api.test.mjs`). |
| Deviner un code e-mail | 6 chiffres, 10 minutes, 5 essais, 5 envois par heure. |
| Bloc chiffré d'un autre compte | Accessible seulement avec la session du compte (aucun identifiant dans l'adresse). |
| Réseau local (transfert et synchro) | HTTP, mais contenu chiffré AES-256-GCM ; pas de confidentialité persistante (DEC-045). |

Non testé : interception sur Wi-Fi public des appels Bridge (identifiants absents), stockage réel du navigateur, appareils physiques.

## E-mails et adresses
- Trois motifs seulement : vérification, mot de passe (changement ou code demandé), plus aucun appareil connecté. Jamais de pièce jointe.
- Avec le secret `DATA_KEY`, les adresses sont rangées à part et chiffrées ; la base seule ne les donne pas.
- L'oubli du mot de passe par e-mail est éteint sans `ESCROW_KEY` (DEC-044). Activé, il faut le savoir : le serveur et ses secrets, ou la boîte mail, permettent alors d'ouvrir le compte qui l'a choisi.

## Âge minimum
KALIX est réservé aux 16 ans et plus : question à la première ouverture, case à cocher à la création du compte, refus par le serveur sans cette confirmation. C'est une déclaration de la personne ; rien ne vérifie son âge réel.

## Règles
- Ne jamais réactiver le repli `PreferencesKeyStore` sans décision écrite.
- Toute modification du format de chiffrement passe par une migration testée (lecture de l'ancien format).
- Une sauvegarde n'est valide qu'après un test de restauration.
- Signaler une vulnérabilité : canal à définir par Loïs (aucune adresse publiée).

## Synchronisation automatique entre appareils (2026-12-16)
- Sur l'appareil « principal », KALIX écoute le port 47653 tant que l'application est ouverte, déverrouillée et la synchro activée. Seules les adresses privées sont acceptées.
- Requêtes et réponses en AES-256-GCM, clé dérivée d'un code aléatoire de 80 bits ; requête refusée si rejouée ou datée de plus de 5 minutes.
- Le code vaut accès en lecture et écriture aux comptes, transactions, budgets et objectifs : « Désactiver » puis réactiver en génère un nouveau. Il est stocké dans le trousseau système.
- Pas de confidentialité persistante : quelqu'un qui enregistre le trafic et obtient le code plus tard peut déchiffrer ces échanges.

## Sauvegarde automatique (2026-12-16)
- Fichiers chiffrés avec la clé locale, dans le dossier de sauvegardes de l'appareil. Perdre l'appareil ou son trousseau les rend inutilisables : une copie portable (avec phrase secrète) reste nécessaire.

## Trousseau macOS (2026-12-16)
- Sur macOS la clé maîtresse est dans le trousseau de session (`usesDataProtectionKeychain: false`).
- Une clé historique en clair dans les préférences est déplacée dans le trousseau, et supprimée des préférences seulement après relecture réussie. Aucun repli en clair si le trousseau échoue.

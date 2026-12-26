# Clés et secrets de KALIX

État au 2026-12-26, lu dans le code. Aucun audit externe.

| Secret | Rôle | Où il vit | Protection | S'il est perdu |
|---|---|---|---|---|
| Clé maîtresse (`kalix_master_key`) | chiffre les champs sensibles de la base (AES-256-GCM) | trousseau du système | Keychain / Keystore / DPAPI / libsecret ; aléatoire, **non dérivée du PIN** | données locales illisibles ; restaurer une sauvegarde portable |
| PIN ou mot de passe de l'app et par profil (`tena_pin`, `tena_pin_<profil>`) | ouvre l'interface ; ne chiffre rien | trousseau | condensat salé **Argon2id** (19 Mio, 2 passes, format `v3`/`v3pw`) depuis le Lot 21 ; anciens condensats SHA-256 convertis au 1er déverrouillage ; temporisation après échecs | code de secours ; sinon réinitialisation |
| Code de secours (`tena_backup_code`) | ouvre l'interface, tous profils | trousseau | condensat salé, même temporisation que le PIN | en définir un nouveau |
| Clé des justificatifs | chiffre les pièces jointes au repos (`KXB1`) | dérivée de la clé maîtresse (même clé) | AES-256-GCM, par fichier | comme la clé maîtresse |
| Phrase des sauvegardes portables | chiffre un fichier exporté | nulle part (mémoire de la personne) | Argon2id (repli PBKDF2) + AES-GCM | ce fichier est définitivement illisible |
| Code de liaison de la synchro (`kalix_linked_sync`) | accès lecture/écriture à l'autre appareil | trousseau | 80 bits aléatoires, jamais transmis | « Désactiver » puis réactiver |
| Mot de passe du compte KALIX | dérive `authKey` et `encKey` | jamais stocké | PBKDF2 (≥ 200 000) puis HKDF ; le serveur ne voit pas `encKey` | clé de secours du compte |
| Clé de secours du compte | retrouve la clé de données | affichée une fois | aléatoire | avec le mot de passe perdu : données du compte irrécupérables (DEC-031) |
| Clé privée d'appareil (`CryptoPairingService`) | appairage (pas encore relié à un écran) | SharedPreferences, chiffrée par la clé maîtresse | AES-GCM | réappairer |
| Clé Gemini (`kalix_gemini_api_key`) | IA distante, facultative | trousseau | — | en créer une autre chez Google |
| Clé de signature Android | signe l'APK publié | hors Git, chez Loïs | voir RELEASE_PROCESS.md | impossible de mettre à jour l'app publiée |

## Ce qui n'existe pas (volontairement ou pas encore)
- Aucune réinitialisation de code par email, aucune clé séquestrée : **décidé (DEC-044, 2026-12-26)**. Un email piraté ne doit jamais ouvrir les finances ; ce choix confirme le principe « serveur aveugle » de DEC-031.
- Aucune clé de récupération des données locales (options : DECISIONS.md, DEC-042).

## Attaques essayées (2026-12-26)
| Attaque | Résultat |
|---|---|
| Lire la clé ou un libellé dans le fichier `.db` ou une sauvegarde locale | bloqué (`backup_key_exposure_test.dart`) |
| Ouvrir une sauvegarde locale avec une autre clé | refusé (même test) |
| Réinitialiser le mot de passe d'un tiers avec son seul email | aucun parcours par email (DEC-044) ; la récupération du compte distant exige la clé de secours, avec limite de tentatives et expiration (API testée, 28/28) |
| Hameçonnage « donnez votre PIN » | l'app ne demande le PIN que pour déverrouiller, changer de profil ou confirmer une action ; écran « Attention aux arnaques » dans Sécurité |
| Extraction de la clé depuis la mémoire d'un appareil compromis | **non testé** ; appareil rooté/jailbreaké détecté au mieux et signalé (Lot 19, `DeviceIntegrityService`) |
| Lire un justificatif joint directement sur le disque | bloqué depuis le Lot 23 (chiffré AES-GCM, en-tête `KXB1`) |

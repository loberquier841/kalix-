# Clés et secrets de KALIX

État au 2026-12-26, lu dans le code. Aucun audit externe.

| Secret | Rôle | Où il vit | Protection | S'il est perdu |
|---|---|---|---|---|
| Clé maîtresse (`kalix_master_key`) | chiffre les champs sensibles de la base (AES-256-GCM) | trousseau du système | Keychain / Keystore / DPAPI / libsecret ; aléatoire, **non dérivée du PIN** | données locales illisibles ; restaurer une sauvegarde portable |
| PIN de l'app et PIN par profil (`tena_pin`, `tena_pin_<profil>`) | ouvre l'interface ; ne chiffre rien | trousseau | condensat salé SHA-256 itéré (S4), temporisation après échecs | code de secours ; sinon réinitialisation |
| Code de secours (`tena_backup_code`) | ouvre l'interface, tous profils | trousseau | condensat salé, même temporisation que le PIN | en définir un nouveau |
| Phrase des sauvegardes portables | chiffre un fichier exporté | nulle part (mémoire de la personne) | Argon2id (repli PBKDF2) + AES-GCM | ce fichier est définitivement illisible |
| Code de liaison de la synchro (`kalix_linked_sync`) | accès lecture/écriture à l'autre appareil | trousseau | 80 bits aléatoires, jamais transmis | « Désactiver » puis réactiver |
| Mot de passe du compte KALIX | dérive `authKey` et `encKey` | jamais stocké | PBKDF2 (≥ 200 000) puis HKDF ; le serveur ne voit pas `encKey` | clé de secours du compte |
| Clé de secours du compte | retrouve la clé de données | affichée une fois | aléatoire | avec le mot de passe perdu : données du compte irrécupérables (DEC-031) |
| Clé privée d'appareil (`CryptoPairingService`) | appairage (pas encore relié à un écran) | SharedPreferences, chiffrée par la clé maîtresse | AES-GCM | réappairer |
| Clé Gemini (`kalix_gemini_api_key`) | IA distante, facultative | trousseau | — | en créer une autre chez Google |
| Clé de signature Android | signe l'APK publié | hors Git, chez Loïs | voir RELEASE_PROCESS.md | impossible de mettre à jour l'app publiée |

## Ce qui n'existe pas (volontairement ou pas encore)
- Aucune réinitialisation de code par email, aucune clé séquestrée. La proposition du plan du Jour 1 (séquestre) contredit le principe « serveur aveugle » de DEC-031 : à trancher avant tout code.
- Aucune clé de récupération des données locales (options : DECISIONS.md, DEC-042).

## Attaques essayées (2026-12-26)
| Attaque | Résultat |
|---|---|
| Lire la clé ou un libellé dans le fichier `.db` ou une sauvegarde locale | bloqué (`backup_key_exposure_test.dart`) |
| Ouvrir une sauvegarde locale avec une autre clé | refusé (même test) |
| Réinitialiser le mot de passe d'un tiers avec son seul email | pas de parcours par email dans l'app ; la route `/api/recover` du serveur exige la clé de secours (non re-testée ce jour) |
| Hameçonnage « donnez votre PIN » | l'app ne demande le PIN que pour déverrouiller, changer de profil ou confirmer une action ; écran « Attention aux arnaques » dans Sécurité |
| Extraction de la clé depuis la mémoire d'un appareil compromis | **non testé** ; non couvert |
| Lire un justificatif joint directement sur le disque | bloqué depuis le Lot 23 (chiffré AES-GCM, en-tête `KXB1`) |

# État des cahiers, jours 1 à 15

Au 27/12/2026. « Fait » veut dire codé et couvert par des essais automatiques ou vu à l'écran ;
ce n'est pas un essai sur un vrai téléphone.

## En attente d'une décision ou d'un accès de Loïs
- Mettre les comptes en ligne (Cloudflare, envoi d'e-mails Resend) : sans cela l'app affiche « Comptes indisponibles ».
- Compte administrateur personnel.
- Adresse de support et nom de l'éditeur (mentions légales).
- Clé de signature Android ; iPhone pour tous (compte Apple payant) ; essai Windows.
- Banque réelle (compte Bridge et service en ligne : la page « Ma banque » est prête, la connexion directe est inactive) ; essais sur appareils réels et entre deux appareils.
- Trancher DEC-044 bis (oubli du mot de passe par e-mail, désactivé par défaut).
- Envoyer `.github/workflows/` (droit `workflow` du jeton GitHub).

## Jours 1 à 11 : ce qui n'est pas fait
- Stockage Cloudflare R2 et chiffrement post-quantique (le cahier demande 3 options avant de coder).
- Notifications du système : alertes sur Android, iPhone et Mac quand l'application tourne ou se ferme, pas de notification poussée application fermée ; rien sur Windows, Linux et web.
- Refonte visuelle complète, lots du site web (simulateurs), mode démonstration.
- Modèle d'IA embarqué dans l'application ; comparatif concurrents.

## Jour 12
| Lot | État |
|---|---|
| Patrimoine, prêts et échéancier | Fait |
| Cartes de fidélité | Fait ; cashback gagné et utilisé, noté à la main |
| Partage famille et clés par membre | Fait, essayé avec le serveur d'essai ; demande le serveur en ligne |
| Modes de budget | Fait (simple, détaillé, enveloppes, 50/30/20) |
| Comparateur de prix | Fait avec Open Prices, couverture partielle |
| Magasins proches | Fait : distance à vol d'oiseau et carte |
| Suggestion de comparaison avant une dépense | Fait |
| Dettes entre amis | Fait (partage égal, rappel à 7 jours) |
| Module Pro | Fait (étiquettes « pro » et « tva:20 », export CSV) ; pas certifié |
| Budget voyage | Fait, avec devise étrangère et dernier taux connu |
| Widgets | Android : « nouvelle dépense » et « solde » (désactivé par défaut), pas encore vus sur un téléphone ; iPhone absent |

## Jour 13
Alertes (hausse, double prélèvement, frais bancaires, remboursement attendu), abonnements
probablement oubliés, découvert prévu, somme dépensable sans risque, note détaillée avec
conseils : fait. L'évolution de la note est affichée en courbe et en chiffres.

## Jour 14
Questions précises (catégorie, période, justificatifs) sans réseau : fait.
Facture PDF contenant du texte : montant, date et émetteur lus, lien avec une opération (bouton dans Documents). Photo de facture : lue sur iPhone et Mac (Vision), pas encore essayée avec une vraie photo ; absente sur Android, Windows, Linux et web.

## Jour 15
| Lot | État |
|---|---|
| Conditions, confidentialité, mentions | Écrit, non publié, éditeur à compléter |
| Aide et contact | Fait, adresse à définir |
| Paliers gratuits | E-mails : fait ; requêtes et stockage : à surveiller chez Cloudflare |
| Remontée de plantages | Fait, désactivé par défaut (envoi anonyme au serveur) |
| Statistiques d'usage | Absent (rien n'est collecté) |
| Accessibilité | Accueil, transactions, budget, préférences |
| Historique de l'IA | Replié : seuls les derniers messages sont affichés |
| Migrations de base | Fait (essais existants) |
| Essais à chaque envoi | Écrit, pas envoyé |
| Surveillance de panne, continuité des accès | Documenté (`OPS_CONTINUITY.md`), à faire par Loïs |
| Compteur de comptes | Fait (totaux, nouveaux sur 7 et 30 jours) |

## Demandes ajoutées le 27/12
- 16 ans minimum : fait.
- Modules au choix, dans le questionnaire et dans Préférences : fait.
- « Ma banque » sans choix de fournisseur, recherche de la banque : fait (essai réel à faire).
- Les listes « entre amis » et « voyage » sont dans la sauvegarde, pas dans la synchronisation.
- Banque : relais Bridge dans le serveur, testé avec un faux Bridge seulement.
- Plantages : rapport gardé sur l'appareil ; envoi anonyme seulement si la personne l'active.
- Cryptomonnaies : suivi avec cours CoinGecko (service gratuit, limité en nombre d'appels).

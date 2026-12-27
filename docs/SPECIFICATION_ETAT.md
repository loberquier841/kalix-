# Spécification complète (27/12/2026) : où en est l'application

Comparaison section par section. « Fait » : codé et couvert par des essais, pas forcément vu
sur un vrai appareil.

| Section | Fait | Manque |
|---|---|---|
| 1. Comptes et sécurité | Compte facultatif, profils, questionnaire, PIN, mot de passe, biométrie, Argon2id local, anti-capture Android, presse-papiers vidé, journal et appareils, clé de secours, mot de passe de compte avec majuscule, minuscule et chiffre, comptes en ligne | Échange de clés post-quantique, sauvegarde R2 et page de récupération de fichier, SQLCipher, épinglage de certificat, ré-authentification avant chaque action sensible |
| 2. Banque et données | Types de comptes, prêts, découvert, transferts, fractionnement, étiquettes, historique, rapprochement, frais | Banque réelle jamais essayée (compte Bridge), révocation chez Bridge, relevé PDF bancaire |
| 3. Plateformes | Mac, Android, Linux ARM, web, simulateur iOS, menus et ouverture de fichiers | Windows non construit ni publié, mise à jour vérifiée dans l'application, widgets iPhone, démarrage automatique (à décider) |
| 4. Budgets | Périodes, enveloppes, reports, modes, apprentissage des catégories, alertes prédictives, reste de fin de mois, résumé hebdomadaire, budgets automatiques | Questions posées quand le rangement est incertain |
| 5. IA | Assistant local à règles sur les vraies données, sans réseau | Modèle de langage embarqué, mémoire consultable, voie web WebGPU |
| 6. Modules | Modules au choix, usage (pour moi, famille, indépendant), patrimoine, famille, comparateur, amis, voyage, Pro, cartes | Organisation personnelle (à décider), comparatif concurrents, lecture de photo hors Apple |
| 7. Notifications et e-mail | Familles et profils d'alerte, avis anonymes, envoi d'e-mails codé | Notifications programmées application fermée, résumé du soir, Resend non configuré |
| 8. Interface | Couleur et seconde couleur, camembert ou barres, ordre de l'accueil, accessibilité principale | Refonte visuelle en verre dépoli (identité « Apple » du document), relecture écran par écran |
| 9. Site et légal | Page de téléchargement, conditions, confidentialité, mentions, aide, drapeau premium | Site vitrine et simulateurs (hors de ce dépôt), éditeur et adresse de support, mode démonstration |
| 10. Exploitation | Migrations, essais, entretien nocturne, rapports d'erreurs et statistiques sur demande, compteur de comptes | Surveillance externe, essais sur appareils réels |

## Choix qui restent à Loïs
Ils sont signalés dans la spécification et aucun n'a été tranché ici : réinitialisation par
e-mail, SQLCipher, mise à jour automatique, démarrage automatique, organisation personnelle,
comptes d'épargne et patrimoine, dépenses partagées simples, tarifs premium.

## Écarts avec la spécification
- Le document demande de proposer trois options avant tout nouveau mécanisme de sécurité :
  le post-quantique, la sauvegarde R2 et SQLCipher attendent donc ces options.
- Une application « sans aucune statistique » devient « statistiques seulement sur demande ».

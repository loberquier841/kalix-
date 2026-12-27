# Garder la main sur les comptes de KALIX

Liste à faire par Loïs. Aucun secret, code ou mot de passe ne doit être écrit ici.
Rien n'est coché : rien n'a été vérifié.

| Compte | Double authentification | Codes de secours rangés hors du dépôt | Second contact à jour |
|---|---|---|---|
| GitHub | à faire | à faire | à faire |
| Cloudflare | à faire | à faire | à faire |
| Resend | à faire | à faire | à faire |

Secrets du serveur (`DATA_KEY`, `ESCROW_KEY`, clé Resend) : en garder une copie hors ligne.
Perdre `DATA_KEY` rend les adresses illisibles.

## Surveillance de panne (à faire après la mise en ligne)

Créer un moniteur gratuit (par exemple UptimeRobot) sur `https://<site>/api/status`,
toutes les 5 minutes, avec alerte par e-mail. Essayer en coupant le serveur d'essai :
l'alerte doit arriver en moins de 10 minutes.

## Paliers gratuits

Le serveur écrit à `ADMIN_EMAIL` à 80 % du palier d'e-mails (76 sur 24 h, 2400 dans le mois),
et refuse d'envoyer au-delà de 95 par jour. Les requêtes Cloudflare et le stockage se
surveillent dans le tableau de bord Cloudflare (alertes à activer là-bas).

## Essais automatiques sur GitHub

`.github/workflows/tests.yml` est prêt sur le Mac mais pas envoyé : le jeton GitHub n'a pas
le droit `workflow`. Pour l'envoyer : `gh auth refresh -h github.com -s workflow`,
puis demander l'envoi.

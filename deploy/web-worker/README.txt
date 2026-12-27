KALIX Web — projet Cloudflare Worker (application web)

Contenu : wrangler.jsonc, src/worker.js (entêtes de sécurité), public/ (l'application compilée).

Le plus simple (Mac) : double-clique sur DEPLOYER_KALIX_WEB.command (il guide chaque étape).
Si macOS refuse de l'ouvrir : clic droit sur le fichier > Ouvrir > Ouvrir.

Ou à la main (une fois Node.js installé) :
  1. Dans ce dossier :   npx wrangler login
  2. Puis :              npx wrangler deploy
Le Worker s'appelle « kalix-web » (modifiable dans wrangler.jsonc). Cloudflare affiche son adresse à la fin.

Limites à connaître :
- Les données restent dans le navigateur de l'utilisateur (IndexedDB) : aucun serveur ne les voit.
- Pas de compte ni de synchronisation dans cette version.
- Le site de présentation est un autre projet (Cloudflare Pages).


COMPTES (chiffrés de bout en bout)
- Le Worker expose /api/* (inscription, connexion, sessions, synchro chiffrée, clé de secours). Il faut la base D1 « kalix-comptes » :
  DEPLOYER_KALIX_WEB.command la crée et applique migrations/0001_comptes.sql tout seul.
- Le serveur ne reçoit jamais le mot de passe ni les données en clair (voir src/api.js).
- Essais : node test/api.test.mjs (base SQLite de Python, rien à installer). Non testé : le déploiement D1 réel sur Cloudflare.

E-MAILS ET CRÉATEUR (facultatif)
- Secrets à poser : RESEND_API_KEY, MAIL_FROM (domaine vérifié SPF/DKIM chez Resend), ADMIN_EMAIL.
  npx wrangler secret put RESEND_API_KEY   (idem pour les deux autres)
- Appliquer migrations/0002_mail_admin.sql : npx wrangler d1 migrations apply kalix-comptes --remote
- Trois motifs d'e-mail seulement (src/mail.js). Sans clé, aucun envoi et l'app fonctionne.

SECRETS OPTIONNELS (wrangler secret put ...)
- DATA_KEY  : les adresses e-mail sont rangées à part et chiffrées.
- ESCROW_KEY: autorise « mot de passe oublié par e-mail » pour les comptes qui l'activent.
  Compromis : le serveur peut alors, avec ces deux secrets et la base, ouvrir ces comptes-là.
Ne perds pas ces deux secrets : sans DATA_KEY les comptes ne sont plus retrouvés.
Migrations à appliquer dans l'ordre : 0001, 0002, 0003.

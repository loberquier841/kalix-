#!/bin/bash
# KALIX Web — déploiement sur Cloudflare Workers (double-clic sur Mac).
cd "$(dirname "$0")" || exit 1
clear
echo "=============================================="
echo "  KALIX Web — déploiement sur Cloudflare"
echo "=============================================="
echo
if ! command -v node >/dev/null 2>&1; then
  echo "Node.js n'est pas installé (il est nécessaire une seule fois)."
  echo "Je t'ouvre la page de téléchargement : installe la version « LTS »,"
  echo "puis double-clique de nouveau sur ce fichier."
  open "https://nodejs.org/fr/download"
  echo
  read -n 1 -s -r -p "Appuie sur une touche pour fermer."
  exit 1
fi
echo "Étape 1/3 — Connexion à Cloudflare."
echo "Une page de ton navigateur va s'ouvrir : clique sur « Allow » / « Autoriser »."
echo
npx --yes wrangler@4 login || { echo; echo "La connexion a échoué."; read -n 1 -s -r -p "Appuie sur une touche pour fermer."; exit 1; }
echo
echo "Étape 2/3 — Base des comptes (D1, gratuite)."
if grep -q "A_REMPLACER" wrangler.jsonc; then
  OUT=$(npx --yes wrangler@4 d1 create kalix-comptes 2>&1); echo "$OUT"
  ID=$(echo "$OUT" | grep -Eo '[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}' | head -1)
  if [ -z "$ID" ]; then
    ID=$(npx --yes wrangler@4 d1 list --json 2>/dev/null | node -e "let s='';process.stdin.on('data',d=>s+=d).on('end',()=>{try{const l=JSON.parse(s).find(x=>x.name==='kalix-comptes');console.log(l?(l.uuid||l.id):'')}catch(e){console.log('')}})")
  fi
  if [ -z "$ID" ]; then echo "Impossible de lire l'identifiant de la base. Copie le message ci-dessus et envoie-le moi."; read -n 1 -s -r -p "Appuie sur une touche."; exit 1; fi
  sed -i '' "s/A_REMPLACER/$ID/" wrangler.jsonc
fi
npx --yes wrangler@4 d1 migrations apply kalix-comptes --remote || { echo "La création des tables a échoué."; read -n 1 -s -r -p "Appuie sur une touche."; exit 1; }
echo
# La version web construite la plus récente, si elle existe.
[ -f ../../app/build/web/index.html ] && cp -R ../../app/build/web/. public/
echo "Étape 3/3 — Envoi de KALIX Web (quelques dizaines de secondes)…"
echo
npx --yes wrangler@4 deploy
echo
echo "Banque (facultatif) : il faut un compte sur dashboard.bridgeapi.io."
read -p "Ajouter tes identifiants Bridge maintenant ? (o/n) " BANQUE
if [ "$BANQUE" = "o" ]; then
  echo "Colle-les quand on te les demande : ils vont directement chez Cloudflare."
  npx --yes wrangler@4 secret put BRIDGE_CLIENT_ID
  npx --yes wrangler@4 secret put BRIDGE_CLIENT_SECRET
fi
echo "=============================================="
echo "Cherche plus haut la ligne qui contient « https://kalix-app… workers.dev » :"
echo "c'est l'adresse de ton application. Copie-la et envoie-la moi dans le chat."
echo "=============================================="
read -n 1 -s -r -p "Appuie sur une touche pour fermer."

#!/bin/bash
# Fabrique le dossier « App + comptes » pour Cloudflare Pages (mode avancé : _worker.js unique) à partir de public/, src/api.js, src/worker.js.
# Usage : bash deploy/web-worker/make_pages_bundle.sh <dossier_sortie>   puis zipper le contenu du dossier.
set -e
cd "$(dirname "$0")"; OUT="${1:?dossier de sortie}"; rm -rf "$OUT"; mkdir -p "$OUT"; cp -R public/. "$OUT/"
python3 - "$OUT" <<'PY'
import re,sys
T=sys.argv[1]
api=open('src/api.js',encoding='utf8').read().replace('export async function handleApi','async function handleApi')
w=re.sub(r"import \{ handleApi \} from './api.js';\n","",open('src/worker.js',encoding='utf8').read())
open(T+'/_worker.js','w',encoding='utf8').write("// KALIX Web — Pages (mode avancé). Généré depuis src/api.js + src/worker.js.\n"+api+"\n"+w)
open(T+'/SCHEMA_A_COLLER.sql','w',encoding='utf8').write(open('migrations/0001_comptes.sql',encoding='utf8').read())
open(T+'/LISEZ_MOI_COMPTES.txt','w',encoding='utf8').write("COMPTES KALIX (facultatif)\n1. Cloudflare > D1 > créer la base « kalix-comptes ».\n2. Base > Console : coller SCHEMA_A_COLLER.sql > Exécuter.\n3. Projet Pages > Paramètres > Fonctions > Liaisons D1 : variable « DB » -> kalix-comptes (production ET aperçu), puis redéployer.\nL'écran « Compte KALIX » indique l'étape manquante.\n")
PY

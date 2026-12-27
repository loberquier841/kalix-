#!/bin/sh
# Page de téléchargement à côté des fichiers : n'affiche que ceux présents.
# Usage : sh installer/download_page.sh <dossier des fichiers>
set -eu
out=${1:?dossier manquant}
page="$out/telecharger.html"
row() { # fichier, appareil, comment l'installer
  [ -f "$out/$1" ] || return 0
  size=$(($(wc -c < "$out/$1") / 1000000))
  sum=$(shasum -a 256 "$out/$1" | cut -d' ' -f1)
  cat <<ROW
<section data-os="$4">
<h2>$2</h2>
<p><a class="b" href="$1" download>Télécharger ($size Mo)</a></p>
<p>$3</p>
<details><summary>Empreinte SHA-256</summary><code>$sum</code></details>
</section>
ROW
}
{
cat <<'HEAD'
<!doctype html>
<html lang="fr"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Télécharger KALIX</title>
<style>
:root{color-scheme:light dark}
body{font:16px/1.5 system-ui,sans-serif;max-width:640px;margin:0 auto;padding:24px}
section{border:1px solid #8886;border-radius:12px;padding:0 16px 12px;margin:16px 0}
section.mine{border:2px solid #b8962e}
.b{display:inline-block;background:#d4af37;color:#000;padding:10px 18px;border-radius:8px;text-decoration:none;font-weight:700}
code{word-break:break-all}
</style></head><body>
<h1>Télécharger KALIX</h1>
<p>Gratuit. Les comptes en ligne ne sont pas encore activés : l’application fonctionne sur ton appareil.</p>
<main>
HEAD
row KALIX-android.apk "Android" "Ouvre le fichier sur le téléphone et autorise l’installation quand Android le demande. Version d’essai, signée avec une clé de test." android
row KALIX-mac.dmg "Mac" "Ouvre le fichier et glisse KALIX dans Applications. Au premier lancement, macOS bloque une app non identifiée : Réglages Système, Confidentialité et sécurité, « Ouvrir quand même »." mac
for f in "$out"/kalix_*arm64.deb; do [ -f "$f" ] && row "$(basename "$f")" "Linux ARM64 (Debian, Ubuntu)" "Pour les processeurs ARM uniquement, pas les PC Intel ou AMD." linux; done
for f in "$out"/kalix-*aarch64.rpm; do [ -f "$f" ] && row "$(basename "$f")" "Linux ARM64 (Fedora)" "Pour les processeurs ARM uniquement, pas les PC Intel ou AMD." linux; done
cat <<'FOOT'
</main>
<h2>Pas encore disponible</h2>
<p>Windows, Linux sur PC Intel ou AMD, et iPhone ou iPad.</p>
<script>
var u=navigator.userAgent,os=/Android/.test(u)?'android':/iPhone|iPad/.test(u)?'':/Mac/.test(u)?'mac':/Linux/.test(u)?'linux':'';
var m=document.querySelector('main');
document.querySelectorAll('section[data-os="'+os+'"]').forEach(function(s){s.className='mine';m.prepend(s)});
</script>
</body></html>
FOOT
} > "$page"
echo "page : $page"

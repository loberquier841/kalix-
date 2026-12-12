/* KALIX — applique le thème choisi avant l'affichage (évite le flash). Stockage local uniquement. */
(function () {
  var t = 'dark';
  try { var v = localStorage.getItem('kalix_theme'); if (v === '"light"' || v === '"dark"') t = JSON.parse(v); else if (window.matchMedia && matchMedia('(prefers-color-scheme: light)').matches && v === null) t = 'dark'; } catch (e) {}
  document.documentElement.setAttribute('data-theme', t);
})();

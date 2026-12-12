/* KALIX — écran d'accueil du simulateur : « Commencer » charge le simulateur à la demande
   (états : chargement, prêt, erreur) ; « Réinitialiser » efface les données fictives locales. */
(function () {
  'use strict';
  var d = document, SITE = window.KALIX_SITE;
  var KT = (SITE && SITE.t) || function (x) { return x; };
  var ROOT = d.body.getAttribute('data-root') || '';
  var intro = d.getElementById('sim-intro'), app = d.getElementById('demo-app'), start = d.getElementById('sim-start'),
      reset = d.getElementById('sim-reset'), status = d.getElementById('sim-status');
  if (!intro || !app || !start) return;
  var KEY = 'kalix_demo_v1', loaded = false;

  function hasData() { try { return !!(SITE && SITE.store.get(KEY, null)); } catch (e) { return false; } }
  function sync() { if (reset) reset.hidden = !hasData(); }
  sync();

  function load(src) {
    return new Promise(function (ok, ko) {
      var s = d.createElement('script'); s.src = src + '?v=' + (start.getAttribute('data-v') || ''); s.async = false;
      s.onload = ok; s.onerror = function () { ko(new Error(src)); }; d.head.appendChild(s);
    });
  }
  function go() {
    if (loaded) return;
    start.classList.add('is-loading'); start.disabled = true; status.textContent = KT('Chargement du simulateur…');
    load(ROOT + 'assets/js/sim/chart.js').then(function () { return load(ROOT + 'assets/js/demo.js'); }).then(function () {
      loaded = true; intro.hidden = true; app.hidden = false;
      var t = d.getElementById('demo-title'); if (t) t.focus();
      if (history.replaceState) history.replaceState(null, '', '#simulateur');
    }).catch(function () {
      start.classList.remove('is-loading'); start.disabled = false;
      status.textContent = KT('Le simulateur n’a pas pu être chargé. Vérifiez votre connexion puis réessayez.');
      status.className = 'small muted error-text';
    });
  }
  start.addEventListener('click', go);
  if (reset) reset.addEventListener('click', function () {
    if (SITE) SITE.store.del(KEY);
    sync(); status.textContent = KT('Données fictives réinitialisées : le simulateur repartira de l’exemple d’origine.');
    if (SITE) SITE.toast(KT('Données fictives réinitialisées.'), 'ok');
  });
  if (location.hash === '#simulateur') go();
})();

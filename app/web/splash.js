/* Retire l'écran de chargement quand Flutter a dessiné sa première image. */
(function () {
  'use strict';
  var s = document.getElementById('kalix-splash');
  if (!s) return;
  function done() { s.classList.add('done'); setTimeout(function () { if (s.parentNode) s.parentNode.removeChild(s); }, 600); }
  window.addEventListener('flutter-first-frame', done, { once: true });
  setTimeout(done, 20000); /* filet de sécurité si l'événement n'arrive pas */
})();

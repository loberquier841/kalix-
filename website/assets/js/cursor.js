/* KALIX — curseur personnalisé (façon studio créatif) : un point + un anneau qui suit avec retard,
   grossit sur les éléments interactifs. Purement décoratif, désactivé sur tactile et "réduire les
   animations" ; le curseur système reste toujours disponible en secours (classe ajoutée seulement
   après confirmation que la souris est fine). Aucune dépendance. */
(function () {
  'use strict';
  var d = document, w = window;
  var reduce = (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches) || d.body.classList.contains('motion-off');
  var fine = w.matchMedia && w.matchMedia('(pointer: fine)').matches;
  if (reduce || !fine) return;

  var dot = d.createElement('div'); dot.className = 'kx-cursor-dot'; dot.setAttribute('aria-hidden', 'true');
  var ring = d.createElement('div'); ring.className = 'kx-cursor-ring'; ring.setAttribute('aria-hidden', 'true');
  d.body.appendChild(dot); d.body.appendChild(ring);

  var started = false;
  function start() {
    if (started) return; started = true;
    d.documentElement.classList.add('kx-cursor-on');
  }

  var mx = w.innerWidth / 2, my = w.innerHeight / 2, rx = mx, ry = my;
  d.addEventListener('pointermove', function (e) {
    start();
    mx = e.clientX; my = e.clientY;
    dot.style.transform = 'translate(' + mx + 'px,' + my + 'px) translate(-50%,-50%)';
  }, { passive: true });

  var HOVER = 'a, button, [role="button"], input, textarea, select, summary, label, .btn, .card-link, .tab, [data-tilt]';
  d.addEventListener('pointerover', function (e) {
    var t = e.target.closest && e.target.closest(HOVER);
    ring.classList.toggle('is-hover', !!t);
  }, { passive: true });
  d.addEventListener('pointerdown', function () { ring.classList.add('is-down'); }, { passive: true });
  d.addEventListener('pointerup', function () { ring.classList.remove('is-down'); }, { passive: true });
  d.addEventListener('pointerleave', function () { dot.style.opacity = 0; ring.style.opacity = 0; });
  d.addEventListener('pointerenter', function () { dot.style.opacity = ''; ring.style.opacity = ''; });

  function tick() {
    rx += (mx - rx) * 0.18; ry += (my - ry) * 0.18;
    ring.style.transform = 'translate(' + rx + 'px,' + ry + 'px) translate(-50%,-50%)';
    w.requestAnimationFrame(tick);
  }
  w.requestAnimationFrame(tick);
})();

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

  var isHover = false, isDown = false;
  var HOVER = 'a, button, [role="button"], input, textarea, select, summary, label, .btn, .card-link, .tab, [data-tilt]';
  d.addEventListener('pointerover', function (e) {
    var t = e.target.closest && e.target.closest(HOVER);
    isHover = !!t; ring.classList.toggle('is-hover', isHover);
  }, { passive: true });
  d.addEventListener('pointerdown', function (e) {
    isDown = true; ring.classList.add('is-down');
    var p = d.createElement('div'); p.className = 'kx-click-pulse'; p.setAttribute('aria-hidden', 'true');
    p.style.left = e.clientX + 'px'; p.style.top = e.clientY + 'px';
    d.body.appendChild(p); setTimeout(function () { p.remove(); }, 520);
  }, { passive: true });
  d.addEventListener('pointerup', function () { isDown = false; ring.classList.remove('is-down'); }, { passive: true });
  d.addEventListener('pointerleave', function () { dot.style.opacity = 0; ring.style.opacity = 0; });
  d.addEventListener('pointerenter', function () { dot.style.opacity = ''; ring.style.opacity = ''; });

  var lx = mx, ly = my;
  function tick() {
    rx += (mx - rx) * 0.18; ry += (my - ry) * 0.18;
    var vx = mx - lx, vy = my - ly; lx = mx; ly = my;
    var speed = Math.min(Math.sqrt(vx * vx + vy * vy), 40);
    var t = 'translate(' + rx + 'px,' + ry + 'px) translate(-50%,-50%)';
    if (!isHover && !isDown && speed > 1.5) {
      var angle = Math.atan2(vy, vx) * 180 / Math.PI;
      t += ' rotate(' + angle.toFixed(1) + 'deg) scale(' + (1 + speed * 0.012).toFixed(2) + ',' + (1 - speed * 0.004).toFixed(2) + ') rotate(' + (-angle).toFixed(1) + 'deg)';
    }
    ring.style.transform = t;
    w.requestAnimationFrame(tick);
  }
  w.requestAnimationFrame(tick);
})();

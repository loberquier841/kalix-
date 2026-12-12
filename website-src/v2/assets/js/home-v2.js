/* KALIX — accueil : logo KALIX incliné en 3D selon le curseur, compteurs. Respecte prefers-reduced-motion. */
(function () {
  'use strict';
  var d = document, w = window;
  var reduce = w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches || d.body.classList.contains('motion-off');
  var gem = d.querySelector('.kx-gem'); if (gem) gem.style.cssText = 'will-change:transform;transform-origin:50% 50%';
  if (gem && !reduce && !(w.matchMedia && w.matchMedia('(pointer: coarse)').matches)) {
    var ax = 0, ay = 0, tx = 0, ty = 0, run = false;
    function loop() { ax += (tx - ax) * .08; ay += (ty - ay) * .08; gem.style.transform = 'perspective(700px) rotateY(' + ax + 'deg) rotateX(' + ay + 'deg)'; if (Math.abs(tx - ax) > .02 || Math.abs(ty - ay) > .02) w.requestAnimationFrame(loop); else run = false; }
    w.addEventListener('pointermove', function (e) { if (e.pointerType !== 'mouse') return; tx = (e.clientX / w.innerWidth - .5) * 34; ty = -(e.clientY / w.innerHeight - .5) * 24; if (!run) { run = true; w.requestAnimationFrame(loop); } }, { passive: true });
  }
  var nf = new Intl.NumberFormat(d.documentElement.lang || 'fr');
  d.querySelectorAll('[data-fact]').forEach(function (el) {
    var end = parseInt(el.getAttribute('data-fact'), 10); if (reduce || !('IntersectionObserver' in w)) { el.textContent = nf.format(end); return; }
    var io = new IntersectionObserver(function (es) { es.forEach(function (e) { if (!e.isIntersecting) return; io.disconnect(); var t0 = performance.now(); (function s(t) { var k = Math.min(1, (t - t0) / 1200); el.textContent = nf.format(Math.round(end * (1 - Math.pow(1 - k, 3)))); if (k < 1) w.requestAnimationFrame(s); })(t0); }); }, { threshold: .5 });
    io.observe(el);
  });
})();

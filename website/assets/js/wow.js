/* KALIX — « wow » : lueur qui suit le curseur, apparitions au défilement, tilt 3D du tableau de bord, parallaxe, barres qui se remplissent. */
(function () {
  'use strict';
  var d = document, w = window, root = d.documentElement;
  var calm = function () { return d.body.classList.contains('motion-off') || (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches); };
  if (calm()) return;
  root.classList.add('js-wow');
  /* lueur qui suit le curseur */
  if (!(w.matchMedia && w.matchMedia('(pointer: coarse)').matches)) {
    var sp = d.createElement('div'); sp.className = 'wow-spot'; sp.setAttribute('aria-hidden', 'true'); sp.style.cssText = 'position:fixed;inset:0;pointer-events:none;z-index:1;opacity:0'; d.body.appendChild(sp);
    var mx = 0, my = 0, ticking = false;
    d.addEventListener('pointermove', function (e) { mx = e.clientX; my = e.clientY; sp.style.opacity = 1; if (!ticking) { ticking = true; requestAnimationFrame(function () { sp.style.setProperty('--mx', mx + 'px'); sp.style.setProperty('--my', my + 'px'); ticking = false; }); } }, { passive: true });
    d.addEventListener('pointerleave', function () { sp.style.opacity = 0; });
  }
  /* apparitions au défilement */
  var SEL = 'main .card, main .fiche, main .feature-card, main .fact, main .planner-cta, main section h2, main .section-head, main .steps li, main .rm-card, main .check-list li, main .badge-row, main .callout, main .table-wrap, main .pl-kpis .kpi, main .gl-item, main figure';
  var skip = '.demo-shell, #lab-sim, #lab-grid, .page-hero, .hero-visual, .reveal, .gs-overlay, .pl-grid .pl-form';
  var els = Array.prototype.filter.call(d.querySelectorAll(SEL), function (el) { return !el.closest(skip) && !el.classList.contains('wow-r'); });
  var io = 'IntersectionObserver' in w ? new IntersectionObserver(function (es) { es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('wow-in'); io.unobserve(e.target); } }); }, { rootMargin: '0px 0px -8% 0px', threshold: 0.08 }) : null;
  els.forEach(function (el, i) { el.classList.add('wow-r'); var sib = el.parentNode ? Array.prototype.indexOf.call(el.parentNode.children, el) : 0; el.style.setProperty('--d', Math.min(sib, 8) * 70 + 'ms'); if (io) io.observe(el); else el.classList.add('wow-in'); });
  /* en-tête : ombre au défilement */
  var hd = d.querySelector('header'); function sc() { if (hd) hd.classList.toggle('scrolled', w.scrollY > 12); }
  /* tilt 3D du tableau de bord + parallaxe */
  var hv = d.querySelector('.hero-visual'), con = hv && hv.querySelector('.console'), fa = hv && hv.querySelectorAll('.float-card'), gem = d.querySelector('.prism-gem');
  if (con) {
    con.removeAttribute('data-tilt'); con.style.willChange = 'transform';
    hv.addEventListener('pointermove', function (e) { var r = hv.getBoundingClientRect(), x = (e.clientX - r.left) / r.width - .5, y = (e.clientY - r.top) / r.height - .5; con.style.animation = 'none'; con.style.transform = 'perspective(1100px) rotateY(' + (x * 12) + 'deg) rotateX(' + (-y * 10) + 'deg) translateZ(0)'; Array.prototype.forEach.call(fa, function (f, i) { f.style.translate = (-x * (24 + i * 14)) + 'px ' + (-y * (20 + i * 10)) + 'px'; }); });
    hv.addEventListener('pointerleave', function () { con.style.transform = ''; con.style.animation = ''; Array.prototype.forEach.call(fa, function (f) { f.style.translate = ''; }); });
    var bars = hv.querySelectorAll('.progress > span'); bars.forEach(function (b) { b.dataset.w = b.style.width; b.style.width = '0'; });
    var fill = function () { bars.forEach(function (b, i) { setTimeout(function () { b.style.width = b.dataset.w; }, 500 + i * 180); }); };
    if (d.body.classList.contains('intro-on')) setTimeout(fill, 2200); else fill();
  }
  var tick = false;
  w.addEventListener('scroll', function () { if (tick) return; tick = true; requestAnimationFrame(function () { var y = w.scrollY; sc(); if (y < 1400) { if (gem) gem.style.translate = '0 ' + (y * .14) + 'px'; if (con) con.parentNode.style.setProperty('--py', (y * -.06) + 'px'); } tick = false; }); }, { passive: true });
  sc();
})();

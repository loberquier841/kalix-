/* KALIX — page Simulateur : démarrage direct façon application, peu de texte, navigation basse sur mobile. */
(function () {
  'use strict';
  var d = document, w = window;
  var hero = d.querySelector('.page-hero'); if (hero) hero.classList.add('demo-compact');
  var grid = d.querySelector('#demo-app ~ .grid'); if (grid) { var det = d.createElement('details'); det.className = 'demo-more'; var sm = d.createElement('summary'); sm.textContent = 'Infos'; det.appendChild(sm); grid.parentNode.insertBefore(det, grid); det.appendChild(grid); }
  function start() { var b = d.getElementById('sim-start'); if (b && !b.disabled && d.getElementById('demo-app').hidden) b.click(); }
  var reduceNav = w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches;
  if (w.location.hash !== '#intro') { if (d.readyState === 'complete') setTimeout(start, 150); else w.addEventListener('load', function () { setTimeout(start, 150); }); }
  var app = d.getElementById('demo-app');
  if (app && 'MutationObserver' in w && !reduceNav) {
    var t; new MutationObserver(function () { var m = app.querySelector('.demo-main'); if (!m) return; clearTimeout(t); t = setTimeout(function () { m.classList.remove('demo-swap'); void m.offsetWidth; m.classList.add('demo-swap'); }, 0); }).observe(app, { childList: true, subtree: true });
  }
})();
/* Raccourcis clavier, bouton d'action flottant, balayage entre écrans, ondulation au toucher, indicateur de navigation animé. */
(function () {
  'use strict';
  var d = document, app = d.getElementById('demo-app'); if (!app) return;
  var calm = function () { return d.body.classList.contains('motion-off') || (window.matchMedia && window.matchMedia('(prefers-reduced-motion: reduce)').matches); };
  function nav() { return Array.prototype.slice.call(app.querySelectorAll('.demo-nav button, .demo-side ul button')); }
  function cur() { var n = nav(); for (var i = 0; i < n.length; i++) if (n[i].getAttribute('aria-current') || n[i].classList.contains('active') || n[i].getAttribute('aria-selected') === 'true') return i; return 0; }
  function go(i) { var n = nav(); if (n[i]) n[i].click(); }
  function typing(e) { var t = e.target; return t && (/^(INPUT|TEXTAREA|SELECT)$/.test(t.tagName) || t.isContentEditable); }
  d.addEventListener('keydown', function (e) {
    if (app.hidden || e.metaKey || e.ctrlKey || e.altKey || typing(e) || d.querySelector('dialog[open]')) return;
    if (/^[1-8]$/.test(e.key)) { go(+e.key - 1); e.preventDefault(); }
    else if (e.key === '/') { var s = app.querySelector('.demo-search input'); if (s) { s.focus(); e.preventDefault(); } }
    else if (e.key === 'n') { var b = Array.prototype.find.call(app.querySelectorAll('button'), function (x) { return /Nouvelle opération/.test(x.textContent); }); if (b) { b.click(); e.preventDefault(); } }
    else if (e.key === 'ArrowRight' && e.shiftKey) go(cur() + 1); else if (e.key === 'ArrowLeft' && e.shiftKey) go(cur() - 1);
  });
  /* bouton flottant « + » (mobile) */
  var fab = d.createElement('button'); fab.type = 'button'; fab.className = 'demo-fab'; fab.style.position = 'fixed'; fab.textContent = '+'; fab.setAttribute('aria-label', 'Nouvelle opération'); fab.hidden = true; d.body.appendChild(fab);
  fab.addEventListener('click', function () { var b = Array.prototype.find.call(app.querySelectorAll('button'), function (x) { return /Nouvelle opération/.test(x.textContent); }); if (b) b.click(); });
  /* indice des raccourcis : ancré au bas du cadre de démonstration (pas du viewport), pour ne jamais recouvrir le contenu réel */
  var hint = d.createElement('div'); hint.className = 'demo-keys'; hint.innerHTML = '<kbd>1</kbd>–<kbd>8</kbd> écrans · <kbd>/</kbd> recherche · <kbd>N</kbd> nouvelle opération'; hint.hidden = true; d.body.appendChild(hint);
  var placeTick = false;
  function placeHint() {
    if (placeTick) return; placeTick = true;
    requestAnimationFrame(function () {
      placeTick = false; if (hint.hidden) return;
      var shell = app.querySelector('.demo-shell'); if (!shell) return;
      var r = shell.getBoundingClientRect();
      hint.style.top = (r.bottom + window.scrollY - hint.offsetHeight - 14) + 'px';
      hint.style.left = (r.left + r.width / 2) + 'px';
    });
  }
  new MutationObserver(function () { fab.hidden = app.hidden; hint.hidden = app.hidden; placeHint(); }).observe(app, { attributes: true, attributeFilter: ['hidden'] });
  new MutationObserver(placeHint).observe(app, { childList: true, subtree: true });
  window.addEventListener('scroll', placeHint, { passive: true });
  window.addEventListener('resize', placeHint, { passive: true });
  /* balayage horizontal entre écrans */
  var x0 = null, y0 = 0;
  app.addEventListener('touchstart', function (e) { if (e.touches.length === 1 && !e.target.closest('input,select,textarea,.table-wrap')) { x0 = e.touches[0].clientX; y0 = e.touches[0].clientY; } }, { passive: true });
  app.addEventListener('touchend', function (e) { if (x0 == null) return; var dx = e.changedTouches[0].clientX - x0, dy = e.changedTouches[0].clientY - y0; x0 = null; if (Math.abs(dx) > 70 && Math.abs(dx) > Math.abs(dy) * 1.8) go(cur() + (dx < 0 ? 1 : -1)); }, { passive: true });
  /* ondulation au clic */
  d.addEventListener('pointerdown', function (e) {
    if (calm()) return; var b = e.target.closest && e.target.closest('#demo-app button, .demo-fab'); if (!b) return;
    var r = b.getBoundingClientRect(), s = Math.max(r.width, r.height) * 2, el = d.createElement('span'); el.className = 'ripple';
    el.style.cssText = 'width:' + s + 'px;height:' + s + 'px;left:' + (e.clientX - r.left - s / 2) + 'px;top:' + (e.clientY - r.top - s / 2) + 'px'; b.classList.add('has-ripple'); b.appendChild(el); setTimeout(function () { el.remove(); }, 650);
  });
})();

/* KALIX — comportements communs du site (navigation, effets, utilitaires).
   Aucun traceur, aucune requête réseau. */
(function () {
  'use strict';
  var d = document, w = window;
  d.documentElement.classList.remove('no-js');

  var reduce = w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches;
  var fine = w.matchMedia && w.matchMedia('(pointer: fine)').matches;

  /* ---------- Stockage local sûr (navigation privée, quotas) */
  var store = {
    get: function (k, def) { try { var v = w.localStorage.getItem(k); return v === null ? def : JSON.parse(v); } catch (e) { return def; } },
    set: function (k, v) { try { w.localStorage.setItem(k, JSON.stringify(v)); return true; } catch (e) { return false; } },
    del: function (k) { try { w.localStorage.removeItem(k); } catch (e) {} },
    keys: function (prefix) { var out = []; try { for (var i = 0; i < w.localStorage.length; i++) { var k = w.localStorage.key(i); if (k && k.indexOf(prefix) === 0) out.push(k); } } catch (e) {} return out; }
  };

  /* Préférence « effets réduits » choisie sur le site */
  if (store.get('kalix_pref_motion_off', false)) { d.body.classList.add('motion-off'); reduce = true; }

  /* Transitions de page natives (View Transitions, Chromium) : annulées si le site ou le système demande moins de mouvement.
     L’écoute est posée ici (page de départ) donc toujours active avant qu’une navigation ne commence. */
  var navBar = d.getElementById('nav-progress');
  d.addEventListener('pageswap', function (e) {
    if (e.viewTransition && reduce) { e.viewTransition.skipTransition(); return; }
    if (navBar && !reduce) navBar.classList.add('is-leaving');
  });
  if (navBar && !reduce) {
    requestAnimationFrame(function () {
      navBar.classList.add('is-arriving');
      setTimeout(function () { navBar.classList.add('is-done'); }, 420);
    });
  }

  /* ---------- Textes traduits (dictionnaire JSON injecté par le build pour les langues autres que le français) */
  var I18N = {};
  try { var i18nEl = d.getElementById('kalix-i18n'); if (i18nEl) I18N = JSON.parse(i18nEl.textContent) || {}; } catch (e) { I18N = {}; }
  function KT(s) { return Object.prototype.hasOwnProperty.call(I18N, s) ? I18N[s] : s; }

  /* ---------- Échappement HTML (toute donnée saisie passe par ici) */
  function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }

  /* ---------- Toasts accessibles */
  var toastBox;
  function toast(msg, kind) {
    if (!toastBox) { toastBox = d.createElement('div'); toastBox.className = 'toasts'; toastBox.setAttribute('role', 'status'); toastBox.setAttribute('aria-live', 'polite'); d.body.appendChild(toastBox); }
    var t = d.createElement('div'); t.className = 'toast' + (kind ? ' ' + kind : ''); t.textContent = msg;
    toastBox.appendChild(t); setTimeout(function () { t.remove(); }, 3800);
  }

  /* ---------- Menu mobile */
  var toggle = d.querySelector('.nav-toggle'), panel = d.getElementById('nav-panel');
  function closeNav(focusBack) {
    if (!panel) return; panel.classList.remove('open'); toggle.setAttribute('aria-expanded', 'false'); d.body.classList.remove('nav-open');
    if (focusBack) toggle.focus();
  }
  if (toggle && panel) {
    toggle.addEventListener('click', function () {
      var open = toggle.getAttribute('aria-expanded') !== 'true';
      toggle.setAttribute('aria-expanded', String(open)); panel.classList.toggle('open', open); d.body.classList.toggle('nav-open', open);
      if (open) { var f = panel.querySelector('a'); if (f) f.focus(); }
    });
    d.addEventListener('keydown', function (e) { if (e.key === 'Escape' && panel.classList.contains('open')) closeNav(true); });
    panel.addEventListener('click', function (e) { if (e.target.closest('a')) closeNav(false); });
    w.addEventListener('resize', function () { if (w.innerWidth > 1180) closeNav(false); });
  }

  /* ---------- En-tête au défilement */
  var header = d.querySelector('.site-header');
  function onScroll() { if (header) header.classList.toggle('scrolled', w.scrollY > 8); }
  w.addEventListener('scroll', onScroll, { passive: true }); onScroll();

  /* ---------- Halo du curseur (souris uniquement, rAF) */
  var glow = d.getElementById('cursor-glow');
  if (glow && fine && !reduce) {
    var gx = 0, gy = 0, tx = 0, ty = 0, raf = 0;
    var loop = function () { gx += (tx - gx) * .18; gy += (ty - gy) * .18; glow.style.transform = 'translate3d(' + gx + 'px,' + gy + 'px,0)'; raf = (Math.abs(tx - gx) + Math.abs(ty - gy) > .5) ? requestAnimationFrame(loop) : 0; };
    w.addEventListener('pointermove', function (e) { if (e.pointerType !== 'mouse') return; tx = e.clientX; ty = e.clientY; d.body.classList.add('has-glow'); if (!raf) raf = requestAnimationFrame(loop); }, { passive: true });
    d.addEventListener('pointerleave', function () { d.body.classList.remove('has-glow'); });
  }

  /* ---------- Apparitions au défilement */
  var revealEls = d.querySelectorAll('.reveal');
  if ('IntersectionObserver' in w && !reduce) {
    var io = new IntersectionObserver(function (entries) { entries.forEach(function (en) { if (en.isIntersecting) { en.target.classList.add('is-visible'); io.unobserve(en.target); } }); }, { rootMargin: '0px 0px -8% 0px', threshold: .08 });
    revealEls.forEach(function (el) { io.observe(el); });
  } else { revealEls.forEach(function (el) { el.classList.add('is-visible'); }); }

  /* ---------- Inclinaison 3D légère (souris uniquement) */
  if (fine && !reduce) {
    d.querySelectorAll('[data-tilt]').forEach(function (el) {
      var shine = d.createElement('span'); shine.className = 'tilt-shine'; shine.setAttribute('aria-hidden', 'true'); el.appendChild(shine);
      var max = parseFloat(el.getAttribute('data-tilt')) || 5, rid = 0, ev = null;
      function apply() { rid = 0; var r = el.getBoundingClientRect(), px = (ev.clientX - r.left) / r.width, py = (ev.clientY - r.top) / r.height;
        el.style.transform = 'perspective(900px) rotateX(' + ((.5 - py) * max).toFixed(2) + 'deg) rotateY(' + ((px - .5) * max).toFixed(2) + 'deg) translateY(-3px)';
        el.style.setProperty('--mx', (px * 100).toFixed(1) + '%'); el.style.setProperty('--my', (py * 100).toFixed(1) + '%'); }
      el.addEventListener('pointermove', function (e) { if (e.pointerType !== 'mouse') return; ev = e; if (!rid) rid = requestAnimationFrame(apply); });
      el.addEventListener('pointerleave', function () { el.style.transform = ''; });
    });
  }

  /* ---------- Parallaxe mesurée */
  var par = d.querySelectorAll('[data-parallax]');
  if (par.length && !reduce && w.innerWidth > 760) {
    var ticking = false;
    var upd = function () { ticking = false; var y = w.scrollY; par.forEach(function (el) { var f = parseFloat(el.getAttribute('data-parallax')) || .1; el.style.transform = 'translate3d(0,' + (y * f).toFixed(1) + 'px,0)'; }); };
    w.addEventListener('scroll', function () { if (!ticking) { ticking = true; requestAnimationFrame(upd); } }, { passive: true });
  }

  /* ---------- Compteurs animés (la valeur finale est déjà dans le HTML) */
  var counters = d.querySelectorAll('[data-count]');
  if (counters.length && 'IntersectionObserver' in w && !reduce) {
    var fmt = new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR' });
    var cio = new IntersectionObserver(function (ents) {
      ents.forEach(function (en) { if (!en.isIntersecting) return; cio.unobserve(en.target);
        var el = en.target, target = parseInt(el.getAttribute('data-count'), 10), sign = el.getAttribute('data-sign') || '', t0 = performance.now(), dur = 1100;
        (function step(t) { var k = Math.min(1, (t - t0) / dur), e = 1 - Math.pow(1 - k, 3); el.textContent = sign + fmt.format(Math.round(target * e) / 100); if (k < 1) requestAnimationFrame(step); })(t0);
      });
    }, { threshold: .4 });
    counters.forEach(function (el) { cio.observe(el); });
  }

  /* ---------- Bouton « effets réduits » */
  d.querySelectorAll('[data-motion-toggle]').forEach(function (b) {
    var sync = function () { var off = d.body.classList.contains('motion-off'); b.setAttribute('aria-pressed', String(off)); b.textContent = off ? KT('Réactiver les animations') : KT('Réduire les animations'); };
    sync();
    b.addEventListener('click', function () { var off = !d.body.classList.contains('motion-off'); d.body.classList.toggle('motion-off', off); store.set('kalix_pref_motion_off', off); sync(); toast(off ? KT('Animations réduites sur ce site.') : KT('Animations réactivées (rechargez la page pour les effets de défilement).')); });
  });

  /* ---------- Onglets accessibles génériques [data-tabs] */
  d.querySelectorAll('[data-tabs]').forEach(function (root) { initTabs(root); });
  function initTabs(root) {
    var tabs = Array.prototype.slice.call(root.querySelectorAll('[role="tab"]'));
    function sel(t, focus) { tabs.forEach(function (x) { var on = x === t; x.setAttribute('aria-selected', String(on)); x.tabIndex = on ? 0 : -1; var p = d.getElementById(x.getAttribute('aria-controls')); if (p) p.hidden = !on; }); if (focus) t.focus(); }
    tabs.forEach(function (t, i) {
      t.addEventListener('click', function () { sel(t); });
      t.addEventListener('keydown', function (e) { var k = e.key, j = i; if (k === 'ArrowRight') j = (i + 1) % tabs.length; else if (k === 'ArrowLeft') j = (i - 1 + tabs.length) % tabs.length; else if (k === 'Home') j = 0; else if (k === 'End') j = tabs.length - 1; else return; e.preventDefault(); sel(tabs[j], true); });
    });
  }

  /* ---------- Recherche locale dans une liste [data-filter-input] */
  d.querySelectorAll('[data-filter-input]').forEach(function (inp) {
    var scope = d.querySelector(inp.getAttribute('data-filter-input')); if (!scope) return;
    var items = scope.querySelectorAll('[data-filter-item]'), out = d.querySelector(inp.getAttribute('data-filter-count') || '#none');
    var chips = d.querySelectorAll('[data-filter-cat]'), cat = 'all';
    function norm(s) { return s.toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''); }
    function run() {
      var q = norm(inp.value.trim()), n = 0;
      items.forEach(function (it) { var okc = cat === 'all' || (it.getAttribute('data-cat') || '').split(' ').indexOf(cat) >= 0; var okq = !q || norm(it.textContent).indexOf(q) >= 0; var show = okc && okq; it.hidden = !show; if (show) n++; if (q && show && it.tagName === 'DETAILS') it.open = true; });
      if (out) out.textContent = n + ' ' + (n > 1 ? KT('résultats') : KT('résultat'));
      var emp = scope.querySelector('[data-filter-empty]'); if (emp) emp.hidden = n > 0;
    }
    var clr = d.querySelector('[data-filter-clear="#' + inp.id + '"]');
    function syncClear() { if (clr) clr.hidden = !inp.value; }
    if (clr) clr.addEventListener('click', function () { inp.value = ''; syncClear(); run(); inp.focus(); });
    inp.addEventListener('keydown', function (e) { if (e.key === 'Escape' && inp.value) { inp.value = ''; syncClear(); run(); } });
    inp.addEventListener('input', function () { syncClear(); run(); });
    chips.forEach(function (c) { c.addEventListener('click', function () { cat = c.getAttribute('data-filter-cat'); chips.forEach(function (x) { x.setAttribute('aria-pressed', String(x === c)); }); run(); }); });
    var qs = new URLSearchParams(w.location.search).get('q'); if (qs) { inp.value = qs; }
    syncClear(); run();
  });

  /* ---------- Effacement des données locales du site */
  d.querySelectorAll('[data-clear-local]').forEach(function (b) {
    b.addEventListener('click', function () {
      var ks = store.keys('kalix_'); ks.forEach(store.del);
      toast(ks.length ? ks.length + ' ' + KT('élément(s) supprimé(s) de ce navigateur.') : KT('Aucune donnée KALIX n’était enregistrée dans ce navigateur.'), 'ok');
      var out = d.getElementById('local-keys'); if (out) out.textContent = KT('Aucune donnée enregistrée.');
    });
  });
  var lk = d.getElementById('local-keys');
  if (lk) { var ks = store.keys('kalix_'); lk.textContent = ks.length ? ks.join(', ') : KT('Aucune donnée enregistrée.'); }

  /* ---------- Année du pied de page */
  d.querySelectorAll('[data-year]').forEach(function (el) { el.textContent = new Date().getFullYear(); });

  w.KALIX_SITE = { t: KT, store: store, esc: esc, toast: toast, initTabs: initTabs, reduceMotion: function () { return reduce; } };
})();

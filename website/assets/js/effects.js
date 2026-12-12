/* KALIX — effets premium : intro, particules dorées, titres animés, reflets sur cartes, boutons magnétiques.
   Tout est décoratif, désactivé avec « réduire les animations » (système ou bouton du site) et sur écran tactile quand c'est coûteux. */
(function () {
  'use strict';
  var d = document, w = window;
  var reduce = (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches) || d.body.classList.contains('motion-off');
  var fine = w.matchMedia && w.matchMedia('(pointer: fine)').matches;
  if (reduce) return;
  var isHome = /(^|\/)(index\.html)?$/.test(w.location.pathname) || /\/(en|de|nl|es|pt|it)\/?(index\.html)?$/.test(w.location.pathname);

  /* ---------- 1. Intro (accueil, une fois par session, passable) */
  var seen = false; try { seen = w.sessionStorage.getItem('kalix_intro') === '1'; } catch (e) {}
  if (isHome && !seen) {
    var ov = d.createElement('div'); ov.className = 'intro'; ov.style.cssText = 'position:fixed;inset:0;z-index:5000;background:#0B0C0F'; ov.setAttribute('aria-hidden', 'true');
    ov.innerHTML = '<svg viewBox="0 0 64 64" class="intro-gem" focusable="false"><path d="M32 3 56 17 32 32z" fill="#E8D09A"/><path d="M56 17v28L32 32z" fill="#A98A4E"/><path d="M56 45 32 61 32 32z" fill="#C9A45C"/><path d="M32 61 8 45 32 32z" fill="#3A3B44"/><path d="M8 45V17l24 15z" fill="#23242A"/><path d="M8 17 32 3v29z" fill="#5A5C66"/><path d="M24 20v24M25 32l13-12M28 30l11 14" fill="none" stroke="#0B0C0F" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/></svg><span class="intro-word">KALIX</span>';
    d.body.appendChild(ov); d.body.classList.add('intro-on');
    var done = function () { if (!ov.parentNode) return; ov.classList.add('out'); d.body.classList.remove('intro-on'); try { w.sessionStorage.setItem('kalix_intro', '1'); } catch (e) {} setTimeout(function () { ov.remove(); }, 700); };
    setTimeout(done, 1900); ov.addEventListener('click', done); d.addEventListener('keydown', done, { once: true });
  }

  /* ---------- 2. Titres animés mot à mot (texte conservé tel quel pour les lecteurs d'écran) */
  d.querySelectorAll('.hero h1, .page-hero h1').forEach(function (h) {
    if (h.dataset.split) return; h.dataset.split = '1'; var n = 0;
    (function walk(node) {
      Array.prototype.slice.call(node.childNodes).forEach(function (c) {
        if (c.nodeType === 3) {
          var frag = d.createDocumentFragment();
          c.textContent.split(/(\s+)/).forEach(function (t) { if (!t) return; if (/^\s+$/.test(t)) { frag.appendChild(d.createTextNode(t)); return; } var s = d.createElement('span'); s.className = 'sw'; s.setAttribute('aria-hidden', 'true'); s.style.setProperty('--i', n++); s.textContent = t; frag.appendChild(s); });
          node.replaceChild(frag, c);
        } else if (c.nodeType === 1) walk(c);
      });
    })(h);
    var txt = h.textContent.replace(/\s+/g, ' ').trim(); h.setAttribute('aria-label', txt);
    h.classList.add('split-ready');
  });

  /* ---------- 3. Reflet qui suit la souris sur les cartes (verre dépoli) */
  if (fine) {
    d.addEventListener('pointermove', function (e) {
      var c = e.target.closest && e.target.closest('.card, .rm-card, .fact, .kpi'); if (!c) return;
      var r = c.getBoundingClientRect(); c.style.setProperty('--gx', (e.clientX - r.left) + 'px'); c.style.setProperty('--gy', (e.clientY - r.top) + 'px');
    }, { passive: true });
  }

  /* ---------- 4. Boutons magnétiques */
  if (fine) {
    var mag = null;
    d.addEventListener('pointermove', function (e) {
      var b = e.target.closest && e.target.closest('.btn-primary'); if (mag && mag !== b) { mag.style.transform = ''; mag = null; }
      if (!b) return; mag = b; var r = b.getBoundingClientRect(), x = e.clientX - (r.left + r.width / 2), y = e.clientY - (r.top + r.height / 2);
      b.style.transform = 'translate(' + (x * .12).toFixed(1) + 'px,' + (y * .22).toFixed(1) + 'px)';
    }, { passive: true });
    d.addEventListener('pointerleave', function () { if (mag) { mag.style.transform = ''; mag = null; } });
  }

  /* ---------- 5. Poussière dorée (canvas fixe, très léger) */
  var cv = d.createElement('canvas'); cv.className = 'dust'; cv.style.cssText = 'position:fixed;inset:0;width:100%;height:100%;pointer-events:none;z-index:0'; cv.setAttribute('aria-hidden', 'true'); d.body.insertBefore(cv, d.body.firstChild);
  var ctx = cv.getContext('2d'), W = 0, H = 0, N = (w.innerWidth < 760 ? 22 : 46), P = [], mx = -999, my = -999, run = true;
  function size() { W = cv.width = w.innerWidth; H = cv.height = w.innerHeight; }
  size(); w.addEventListener('resize', size);
  for (var i = 0; i < N; i++) P.push({ x: Math.random() * W, y: Math.random() * H, r: .6 + Math.random() * 1.6, vx: (Math.random() - .5) * .15, vy: -.05 - Math.random() * .25, a: .15 + Math.random() * .45 });
  w.addEventListener('pointermove', function (e) { mx = e.clientX; my = e.clientY; }, { passive: true });
  d.addEventListener('visibilitychange', function () { run = !d.hidden; if (run) w.requestAnimationFrame(tick); });
  function tick() {
    if (!run) return; ctx.clearRect(0, 0, W, H);
    for (var k = 0; k < P.length; k++) {
      var p = P[k], dx = p.x - mx, dy = p.y - my, dd = dx * dx + dy * dy;
      if (dd < 14000) { var f = (14000 - dd) / 14000; p.x += dx / 90 * f * 4; p.y += dy / 90 * f * 4; }
      p.x += p.vx; p.y += p.vy; if (p.y < -5) { p.y = H + 5; p.x = Math.random() * W; } if (p.x < -5) p.x = W + 5; if (p.x > W + 5) p.x = -5;
      ctx.beginPath(); ctx.arc(p.x, p.y, p.r, 0, 6.283); ctx.fillStyle = 'rgba(232,208,154,' + p.a + ')'; ctx.fill();
    }
    w.requestAnimationFrame(tick);
  }
  w.requestAnimationFrame(tick);
})();

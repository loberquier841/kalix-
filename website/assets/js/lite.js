/* KALIX — moins de texte, plus de mouvement : paragraphes longs repliés (toujours dans la page, lisibles au toucher),
   entrée en cascade des blocs à chaque page. Respecte « réduire les animations ». Pages juridiques/formules : intactes. */
(function () {
  'use strict';
  var d = document, w = window, b = d.body;
  var calm = b.classList.contains('motion-off') || (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches);
  var skip = /^(mentions|confidentialite|securite|formules|glossaire|documentation|journal|notfound)$/.test(b.getAttribute('data-page') || '');
  var main = d.querySelector('main'); if (!main) return;

  // 1) paragraphes longs → 2 lignes + « Lire la suite » (bouton, aria-expanded)
  if (!skip) {
    var more = { fr: 'Lire la suite', en: 'Read more', de: 'Mehr lesen', nl: 'Meer lezen', es: 'Leer más', pt: 'Ler mais', it: 'Leggi tutto' }[d.documentElement.lang] || 'Read more';
    var less = { fr: 'Réduire', en: 'Less', de: 'Weniger', nl: 'Minder', es: 'Menos', pt: 'Menos', it: 'Meno' }[d.documentElement.lang] || 'Less';
    main.querySelectorAll('p:not(.lead):not(.hero-note):not([class*="eyebrow"])').forEach(function (p) {
      if (p.closest('.hero, .page-hero, .callout, .planner-cta, nav, form, details, table, .sim, [data-sim]')) return;
      var words = (p.textContent || '').trim().split(/\s+/).length; if (words < 24) return;
      p.classList.add('kx-clamp');
      var btn = d.createElement('button'); btn.type = 'button'; btn.className = 'kx-more'; btn.textContent = more; btn.setAttribute('aria-expanded', 'false');
      btn.addEventListener('click', function () { var open = p.classList.toggle('kx-open'); btn.setAttribute('aria-expanded', open ? 'true' : 'false'); btn.textContent = open ? less : more; });
      p.insertAdjacentElement('afterend', btn);
    });
  }

  // 1b) accueil / découvrir : les sections détaillées sont repliées (titre visible, « + » pour ouvrir)
  if (/^(index|decouvrir|compatibilite)$/.test(b.getAttribute('data-page') || '')) {
    var secs = main.querySelectorAll(':scope > section'), fid = 0;
    secs.forEach(function (sec, idx) {
      if (idx < 3 || idx === secs.length - 1) return;
      var h = sec.querySelector('h2'); if (!h || sec.innerText.split(/\s+/).length < 40) return;
      var cont = h.closest('.container'); if (!cont || !sec.contains(cont)) return;
      var head = h; while (head.parentNode !== cont) head = head.parentNode;
      var rest = []; for (var n = head.nextElementSibling; n; n = n.nextElementSibling) rest.push(n); if (!rest.length) return;
      var fold = d.createElement('div'), inner = d.createElement('div'), id = 'kx-fold-' + (++fid);
      fold.className = 'kx-fold'; fold.id = id; inner.className = 'kx-fold-in'; fold.appendChild(inner); rest.forEach(function (n) { inner.appendChild(n); }); inner.inert = true;
      var btn = d.createElement('button'); btn.type = 'button'; btn.className = 'kx-fold-btn'; btn.setAttribute('aria-expanded', 'false'); btn.setAttribute('aria-controls', id);
      btn.setAttribute('aria-label', (h.textContent || '').trim()); btn.innerHTML = '<span class="kx-plus" aria-hidden="true"></span>';
      var open = function (v) { fold.classList.toggle('kx-fold-open', v); btn.setAttribute('aria-expanded', v ? 'true' : 'false'); inner.inert = !v; };
      btn.addEventListener('click', function () { open(!fold.classList.contains('kx-fold-open')); });
      h.classList.add('kx-fold-h'); h.addEventListener('click', function () { btn.click(); });
      head.insertAdjacentElement('afterend', btn); btn.insertAdjacentElement('afterend', fold); btn.style.display = 'flex'; btn.style.margin = '14px auto 0';
      sec.classList.add('kx-folded'); sec._open = open;
    });
    var reveal = function () { var t = location.hash && d.getElementById(location.hash.slice(1)); if (t) { var sc = t.closest('.kx-folded'); if (sc && sc._open) sc._open(true); } };
    w.addEventListener('hashchange', reveal); reveal();
  }

  // 2) entrée en cascade : chaque bloc arrive avec un léger décalage, alterné gauche/droite/bas
  if (calm || !('IntersectionObserver' in w)) return;
  var items = main.querySelectorAll('.card, .tile, .feature, .step, .stat, .glass, li.check, .grid > *, .cards > *, .faq-item, details, h2, .section-head');
  var i = 0;
  var io = new IntersectionObserver(function (es) { es.forEach(function (e) { if (e.isIntersecting) { e.target.classList.add('kx-in'); io.unobserve(e.target); } }); }, { rootMargin: '0px 0px -8% 0px', threshold: .08 });
  items.forEach(function (el) { var k = i++ % 3; el.classList.add('kx-rise', 'kx-d' + k); io.observe(el); });
})();

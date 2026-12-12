/* KALIX — moins de texte : les longs paragraphes sont résumés sur 2 lignes, un clic les déploie. Pages de référence exclues. */
(function () {
  'use strict';
  var d = document, page = d.body.getAttribute('data-page') || '';
  if (/^(mentions|confidentialite|glossaire|faq|formules|aide|journal|notfound|simulateur|laboratoire)$/.test(page)) return;
  var L = { fr: 'Déployer', en: 'Expand', de: 'Aufklappen', nl: 'Uitklappen', es: 'Desplegar', pt: 'Expandir', it: 'Espandi' }[(d.documentElement.lang || 'fr').slice(0, 2)] || 'Expand';
  d.querySelectorAll('main p, main dd, main .prose li').forEach(function (p) {
    if (p.closest('.page-hero, .callout, table, .console, details, .no-clamp, .hero, .facts, .planner-cta, .pl-form, .gl-list, form, nav, .lab-disclaimer')) return;
    if ((p.textContent || '').length < 150) return;
    p.classList.add('tl'); p.tabIndex = 0; p.setAttribute('role', 'button'); p.setAttribute('aria-expanded', 'false'); p.setAttribute('aria-label', L + ' : ' + p.textContent.slice(0, 40) + '…');
    function t() { var o = p.classList.toggle('open'); p.setAttribute('aria-expanded', o ? 'true' : 'false'); }
    p.addEventListener('click', function (e) { if (e.target.closest('a')) return; t(); });
    p.addEventListener('keydown', function (e) { if ((e.key === 'Enter' || e.key === ' ') && !e.target.closest('a')) { e.preventDefault(); t(); } });
  });
})();

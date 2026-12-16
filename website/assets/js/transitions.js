/* KALIX — transitions entre pages : rideau doré avec le logo, ouverture à l'arrivée. Respecte « réduire les animations ». */
(function () {
  'use strict';
  var d = document, w = window;
  var calm = function () { return d.body.classList.contains('motion-off') || (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches); };
  var GEM = '<svg viewBox="0 0 64 64" class="pt-gem" aria-hidden="true"><path d="M32 3 56 17 32 32z" fill="#E8D09A"/><path d="M56 17v28L32 32z" fill="#A98A4E"/><path d="M56 45 32 61 32 32z" fill="#C9A45C"/><path d="M32 61 8 45 32 32z" fill="#3A3B44"/><path d="M8 45V17l24 15z" fill="#23242A"/><path d="M8 17 32 3v29z" fill="#5A5C66"/><path d="M24 20v24M25 32l13-12M28 30l11 14" fill="none" stroke="#0B0C0F" stroke-width="3.4" stroke-linecap="round" stroke-linejoin="round"/></svg>';
  var cur = d.createElement('div'); cur.className = 'pt-curtain'; cur.style.cssText = 'position:fixed;inset:0;z-index:4900;pointer-events:none;visibility:hidden'; cur.setAttribute('aria-hidden', 'true'); cur.innerHTML = '<div class="pt-panel pt-a"></div><div class="pt-panel pt-b"></div>' + GEM;
  d.body.appendChild(cur);
  var arriving = false; try { arriving = w.sessionStorage.getItem('kalix_pt') === '1'; w.sessionStorage.removeItem('kalix_pt'); } catch (e) {}
  if (arriving && !calm() && !d.body.classList.contains('intro-on')) { cur.classList.add('cover'); requestAnimationFrame(function () { requestAnimationFrame(function () { cur.classList.remove('cover'); cur.classList.add('open'); setTimeout(function () { cur.classList.remove('open'); }, 650); }); }); }
  d.body.classList.add('page-in');
  w.addEventListener('pageshow', function (e) { if (e.persisted) cur.classList.remove('cover', 'open'); });
  d.addEventListener('click', function (e) {
    if (e.defaultPrevented || e.button || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || calm()) return;
    var a = e.target.closest && e.target.closest('a[href]'); if (!a || a.target || a.hasAttribute('download')) return;
    var u; try { u = new URL(a.href, location.href); } catch (x) { return; }
    if (u.origin !== location.origin || (u.pathname === location.pathname && u.search === location.search)) return;
    if (!/\.html$|\/$/.test(u.pathname) && u.pathname.indexOf('.') !== -1) return;
    e.preventDefault(); try { w.sessionStorage.setItem('kalix_pt', '1'); } catch (x) {}
    cur.classList.remove('open'); cur.classList.add('cover'); d.body.classList.add('page-out');
    setTimeout(function () { location.href = a.href; }, 360);
  });
})();

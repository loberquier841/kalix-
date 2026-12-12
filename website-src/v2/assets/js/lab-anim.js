/* KALIX — laboratoire : animations (cartes en cascade, chiffres qui défilent, courbes qui se tracent). Respecte « réduire les animations ». */
(function () {
  'use strict';
  var d = document, w = window;
  var calm = function () { return d.body.classList.contains('motion-off') || (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches); };
  var busy = false;
  function cards() {
    d.querySelectorAll('#lab-grid .sim-card:not([data-in])').forEach(function (c, i) { c.setAttribute('data-in', ''); c.style.setProperty('--i', Math.min(i, 24)); });
  }
  var prev = {};
  function parse(t) {
    var m = t.match(/^([−-]?)([\d  .,]*\d)(.*)$/); if (!m) return null;
    var num = m[2], dec = 0, sep = '', grp = '';
    var last = Math.max(num.lastIndexOf(','), num.lastIndexOf('.'));
    if (last >= 0 && num.length - last - 1 <= 2) { dec = num.length - last - 1; }
    var g = num.match(/[  .,]/g) || []; grp = g.find(function (c) { return dec === 0 || num.lastIndexOf(c) !== last; }) || '';
    var decChar = dec ? num.charAt(last) : '';
    var clean = num.replace(/[  ]/g, '');
    if (decChar) { clean = clean.split(decChar === ',' ? '.' : ',').join('').replace(decChar, '.'); } else { clean = clean.replace(/[.,]/g, ''); }
    var v = parseFloat(clean); if (!isFinite(v)) return null;
    return { sign: m[1], v: v, dec: dec, grp: grp, decChar: decChar, tail: m[3] };
  }
  function fmt(p, x) {
    var s = Math.abs(x).toFixed(p.dec), a = s.split('.'), i = a[0];
    if (p.grp && p.grp !== p.decChar) i = i.replace(/\B(?=(\d{3})+(?!\d))/g, p.grp);
    return p.sign + i + (p.dec ? p.decChar + a[1] : '') + p.tail;
  }
  function count(el) {
    if (calm()) return;
    var t = el.textContent, key = el.previousElementSibling ? el.previousElementSibling.textContent : '', p = parse(t); if (!p) return;
    var from = prev[key] != null ? prev[key] : 0, to = p.v * (p.sign ? -1 : 1); prev[key] = to;
    if (Math.abs(from - to) < 1e-9) return;
    var t0 = performance.now(), dur = 650; el.classList.add('kpi-pop');
    (function step(now) {
      var k = Math.min(1, (now - t0) / dur), e = 1 - Math.pow(1 - k, 3), x = from + (to - from) * e;
      busy = true; el.textContent = k >= 1 ? t : fmt(Object.assign({}, p, { sign: x < 0 ? '−' : '' }), x); busy = false;
      if (k < 1) requestAnimationFrame(step); else el.classList.remove('kpi-pop');
    })(t0);
  }
  function charts() {
    if (calm()) return;
    d.querySelectorAll('.chart-card svg:not([data-draw]), #demo-app [id^="ch-"] svg:not([data-draw]), #demo-app [id^="st-"] svg:not([data-draw])').forEach(function (svg) {
      svg.setAttribute('data-draw', '');
      svg.querySelectorAll('path').forEach(function (p) {
        var st = p.getAttribute('stroke'); var fill = p.getAttribute('fill');
        if (st && st !== 'none' && (!fill || fill === 'none') && p.getTotalLength) { var L = p.getTotalLength(); p.style.strokeDasharray = L; p.style.strokeDashoffset = L; p.getBoundingClientRect(); p.style.transition = 'stroke-dashoffset 1.1s cubic-bezier(.2,.7,.2,1)'; p.style.strokeDashoffset = 0; }
      });
      var rs = svg.querySelectorAll('rect[height]'); rs.forEach(function (r, i) { r.style.transformBox = 'fill-box'; r.style.transformOrigin = 'bottom'; r.style.animation = 'barGrow .7s cubic-bezier(.2,.7,.2,1) both'; r.style.animationDelay = Math.min(i, 30) * 25 + 'ms'; });
    });
  }
  function pass() {
    if (busy) return;
    cards(); charts();
    d.querySelectorAll('#lab-sim .kpi-value, #demo-app .kpi-value').forEach(function (el) { if (el.getAttribute('data-c') !== el.textContent) { el.setAttribute('data-c', el.textContent); count(el); el.setAttribute('data-c', el.textContent); } });
    var sim = d.getElementById('lab-sim'); if (sim && !sim.hidden && !sim.classList.contains('lab-open')) sim.classList.add('lab-open'); if (sim && sim.hidden) { sim.classList.remove('lab-open'); prev = {}; }
  }
  var pend = 0;
  new MutationObserver(function () { if (busy) return; cancelAnimationFrame(pend); pend = requestAnimationFrame(pass); }).observe(d.querySelector('main') || d.body, { childList: true, subtree: true });
  pass();
})();

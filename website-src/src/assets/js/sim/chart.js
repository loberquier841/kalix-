/* KALIX — Graphiques SVG légers et accessibles (courbes, barres groupées/empilées, anneau).
   - Aucune dépendance externe. Les données affichées sont exactement celles du calcul.
   - Chaque graphique est accompagné d'un tableau de données (alternative textuelle).
   - Infobulle au survol et au toucher, redimensionnement automatique. */
(function (G) {
  'use strict';
  var NS = 'http://www.w3.org/2000/svg';
  var nfC = new Intl.NumberFormat('fr-FR', { style: 'currency', currency: 'EUR' });
  function sp(s) { return String(s).replace(/[\u202f\u00a0]/g, '\u00a0'); }
  function fmtVal(v, unit) { return sp(fmtVal0(v, unit)); }
  function fmtVal0(v, unit) { if (v == null || !isFinite(v)) return '—'; if (unit === 'money') return nfC.format(v / 100); if (unit === 'pct') return new Intl.NumberFormat('fr-FR', { maximumFractionDigits: 1 }).format(v) + ' %'; return new Intl.NumberFormat('fr-FR', { maximumFractionDigits: 2 }).format(v); }
  function fmtTick(v, unit) {
    if (unit === 'money') { var e = v / 100, a = Math.abs(e); if (a >= 1e6) return (e / 1e6).toLocaleString('fr-FR', { maximumFractionDigits: 1 }) + ' M€'; if (a >= 1e4) return Math.round(e / 1e3).toLocaleString('fr-FR') + ' k€'; if (a >= 1e3) return (e / 1e3).toLocaleString('fr-FR', { maximumFractionDigits: 1 }) + ' k€'; return Math.round(e).toLocaleString('fr-FR') + ' €'; }
    return v.toLocaleString('fr-FR', { maximumFractionDigits: 1 });
  }
  function nice(lo, hi, n) {
    if (lo === hi) { if (lo === 0) { hi = 1; } else { var d = Math.abs(lo) * .1; lo -= d; hi += d; } }
    var span = hi - lo, step = Math.pow(10, Math.floor(Math.log10(span / n))), err = n / span * step;
    if (err <= .15) step *= 10; else if (err <= .35) step *= 5; else if (err <= .75) step *= 2;
    var a = Math.floor(lo / step) * step, b = Math.ceil(hi / step) * step, ticks = [];
    for (var v = a; v <= b + step / 2; v += step) ticks.push(Math.round(v * 1e6) / 1e6);
    return { min: a, max: b, ticks: ticks };
  }
  function el(tag, attrs, parent) { var e = document.createElementNS(NS, tag); for (var k in attrs) e.setAttribute(k, attrs[k]); if (parent) parent.appendChild(e); return e; }
  function esc(s) { return String(s).replace(/[&<>"']/g, function (c) { return { '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c]; }); }

  function summaryText(spec) {
    var u = spec.unit, parts = (spec.series || []).map(function (s) { var d = (s.data || []).filter(function (x) { return x != null && isFinite(x); }); if (!d.length) return s.name + ' : aucune donnée'; if (spec.type === 'donut') return null; return s.name + ' de ' + fmtVal(d[0], u) + ' à ' + fmtVal(d[d.length - 1], u) + ' (min ' + fmtVal(Math.min.apply(null, d), u) + ', max ' + fmtVal(Math.max.apply(null, d), u) + ')'; }).filter(Boolean);
    if (spec.type === 'donut') { var s0 = spec.series[0], tot = s0.data.reduce(function (a, b) { return a + Math.max(0, b); }, 0); parts = spec.labels.map(function (l, i) { return l + ' ' + fmtVal(s0.data[i], u) + (tot ? ' (' + Math.round(s0.data[i] / tot * 100) + ' %)' : ''); }); }
    return (spec.title ? spec.title + '. ' : '') + parts.join(' ; ') + '.';
  }

  function dataTable(spec) {
    var html = '<details class="chart-data no-print"><summary class="small">Voir les données du graphique</summary><div class="table-wrap" style="margin-top:8px"><table class="table"><thead><tr><th scope="col">Libellé</th>';
    spec.series.forEach(function (s) { html += '<th scope="col" class="n">' + esc(s.name) + '</th>'; }); html += '</tr></thead><tbody>';
    spec.labels.forEach(function (l, i) { html += '<tr><th scope="row">' + esc(l) + '</th>'; spec.series.forEach(function (s) { html += '<td class="n">' + fmtVal(s.data[i], spec.unit) + '</td>'; }); html += '</tr>'; });
    return html + '</tbody></table></div></details>';
  }

  function render(container, spec) {
    container.innerHTML = '';
    container.classList.add('chart');
    var title = document.createElement('div'); title.className = 'chart-title'; title.textContent = spec.title || ''; container.appendChild(title);
    var holder = document.createElement('div'); holder.style.position = 'relative'; container.appendChild(holder);
    var tip = document.createElement('div'); tip.className = 'chart-tip'; tip.setAttribute('aria-hidden', 'true'); holder.appendChild(tip);
    var legend = document.createElement('div'); legend.className = 'chart-legend'; container.appendChild(legend);
    var dt = document.createElement('div'); dt.innerHTML = dataTable(spec); container.appendChild(dt.firstChild);
    function draw() {
      var old = holder.querySelector('svg'); if (old) old.remove();
      var W = Math.max(260, Math.round(holder.clientWidth || container.clientWidth || 600)), narrow = W < 480;
      var svg = spec.type === 'donut' ? drawDonut(spec, W, narrow, tip, holder) : drawXY(spec, W, narrow, tip, holder);
      svg.setAttribute('role', 'img'); svg.setAttribute('aria-label', summaryText(spec)); svg.setAttribute('focusable', 'false');
      holder.insertBefore(svg, tip);
    }
    draw();
    legend.innerHTML = (spec.type === 'donut' ? spec.labels.map(function (l, i) { var tot = spec.series[0].data.reduce(function (a, b) { return a + Math.max(0, b); }, 0), v = spec.series[0].data[i]; return '<span><i class="bg-s' + (i % 8 + 1) + '"></i>' + esc(l) + ' — ' + fmtVal(v, spec.unit) + (tot ? ' (' + Math.round(Math.max(0, v) / tot * 1000) / 10 + ' %)' : '') + '</span>'; }) : spec.series.map(function (s, i) { return '<span><i class="bg-s' + (i % 8 + 1) + (s.dashed ? ' dash' : '') + '"></i>' + esc(s.name) + '</span>'; })).join('');
    if ('ResizeObserver' in window) { var lastW = holder.clientWidth, ro = new ResizeObserver(function () { if (Math.abs(holder.clientWidth - lastW) > 24) { lastW = holder.clientWidth; draw(); } }); ro.observe(holder); }
  }

  function drawXY(spec, W, narrow, tip, holder) {
    var H = narrow ? 230 : 300, pad = { l: narrow ? 50 : 64, r: 12, t: 12, b: 34 };
    var stacked = spec.type === 'stacked' || spec.stacked, isBar = spec.type === 'bar' || stacked, n = spec.labels.length, S = spec.series;
    var vals = [];
    if (stacked) { for (var i = 0; i < n; i++) { var pos = 0, neg = 0; S.forEach(function (s) { var v = s.data[i] || 0; if (v >= 0) pos += v; else neg += v; }); vals.push(pos, neg); } }
    else S.forEach(function (s) { s.data.forEach(function (v) { if (v != null && isFinite(v)) vals.push(v); }); });
    var lo = Math.min.apply(null, vals.concat(isBar ? [0] : [])), hi = Math.max.apply(null, vals.concat(isBar ? [0] : []));
    if (!isBar && lo > 0 && lo < hi * .35) lo = 0;
    var sc = nice(lo, hi, narrow ? 4 : 5), iw = W - pad.l - pad.r, ih = H - pad.t - pad.b;
    var y = function (v) { return pad.t + ih - (v - sc.min) / (sc.max - sc.min) * ih; };
    var bandW = iw / Math.max(1, n), x = function (i) { return isBar ? pad.l + bandW * (i + .5) : pad.l + (n <= 1 ? iw / 2 : iw * i / (n - 1)); };
    var svg = el('svg', { viewBox: '0 0 ' + W + ' ' + H, width: W, height: H });
    var g = el('g', { class: 'axis' }, svg);
    sc.ticks.forEach(function (t) { el('line', { x1: pad.l, x2: W - pad.r, y1: y(t), y2: y(t), class: t === 0 ? 'zero-line' : 'grid-line' }, g); var tx = el('text', { x: pad.l - 8, y: y(t) + 4, 'text-anchor': 'end' }, g); tx.textContent = fmtTick(t, spec.unit); });
    var maxLabels = Math.max(2, Math.floor(iw / (narrow ? 46 : 64))), every = Math.ceil(n / maxLabels);
    spec.labels.forEach(function (l, i) { if (i % every !== 0 && i !== n - 1) return; if (i === n - 1 && i % every !== 0 && (n - 1) % every < every * .6) return; var tx = el('text', { x: x(i), y: H - 12, 'text-anchor': 'middle' }, g); tx.textContent = String(l).length > 12 ? String(l).slice(0, 11) + '…' : l; });
    var plot = el('g', {}, svg);
    if (isBar) {
      var groupW = bandW * .74, bw = stacked ? groupW : groupW / S.length;
      for (var i2 = 0; i2 < n; i2++) {
        var accP = 0, accN = 0;
        S.forEach(function (s, k) {
          var v = s.data[i2] || 0, bx, by, bh;
          if (stacked) { var base = v >= 0 ? accP : accN; var top = base + v; by = y(Math.max(base, top)); bh = Math.abs(y(base) - y(top)); if (v >= 0) accP = top; else accN = top; bx = x(i2) - groupW / 2; }
          else { by = y(Math.max(0, v)); bh = Math.abs(y(0) - y(v)); bx = x(i2) - groupW / 2 + k * bw; }
          el('rect', { x: bx.toFixed(1), y: by.toFixed(1), width: Math.max(1, bw - (stacked ? 0 : 2)).toFixed(1), height: Math.max(v ? 1 : 0, bh).toFixed(1), rx: Math.min(4, bw / 4), class: 'f-s' + (k % 8 + 1) + (v < 0 && S.length === 1 ? ' f-neg' : '') }, plot);
        });
      }
    } else {
      S.forEach(function (s, k) {
        var d = '', started = false;
        s.data.forEach(function (v, i) { if (v == null || !isFinite(v)) { started = false; return; } d += (started ? 'L' : 'M') + x(i).toFixed(1) + ' ' + y(v).toFixed(1); started = true; });
        if (k === 0 && S.length === 1 && !s.dashed) { var area = d + 'L' + x(n - 1).toFixed(1) + ' ' + y(Math.max(sc.min, 0)).toFixed(1) + 'L' + x(0).toFixed(1) + ' ' + y(Math.max(sc.min, 0)).toFixed(1) + 'Z'; el('path', { d: area, class: 'area-s1' }, plot); }
        el('path', { d: d, class: 's-s' + (k % 8 + 1) + (s.dashed ? ' dashed' : ''), fill: 'none' }, plot);
        if (n <= 40) s.data.forEach(function (v, i) { if (v != null && isFinite(v)) el('circle', { cx: x(i).toFixed(1), cy: y(v).toFixed(1), r: narrow ? 2.2 : 2.8, class: 'f-s' + (k % 8 + 1) }, plot); });
      });
    }
    var guide = el('line', { x1: 0, x2: 0, y1: pad.t, y2: pad.t + ih, class: 'guide' }, svg); guide.style.opacity = 0;
    var hit = el('rect', { x: pad.l, y: pad.t, width: iw, height: ih, fill: 'transparent' }, svg);
    function show(ev) {
      var r = svg.getBoundingClientRect(), px = (ev.clientX - r.left) * W / r.width, idx = isBar ? Math.floor((px - pad.l) / bandW) : Math.round((px - pad.l) / (iw / Math.max(1, n - 1)));
      idx = Math.max(0, Math.min(n - 1, idx));
      guide.setAttribute('x1', x(idx)); guide.setAttribute('x2', x(idx)); guide.style.opacity = 1;
      tip.innerHTML = '<strong>' + esc(spec.labels[idx]) + '</strong><br>' + S.map(function (s) { return esc(s.name) + ' : ' + fmtVal(s.data[idx], spec.unit); }).join('<br>');
      tip.style.left = Math.min(Math.max(x(idx) / W * r.width, 70), r.width - 70) + 'px'; tip.style.top = (pad.t / H * r.height + 10) + 'px'; tip.classList.add('show');
    }
    hit.addEventListener('pointermove', show); hit.addEventListener('pointerdown', show);
    hit.addEventListener('pointerleave', function () { tip.classList.remove('show'); guide.style.opacity = 0; });
    return svg;
  }

  function drawDonut(spec, W, narrow, tip) {
    var size = Math.min(W, narrow ? 240 : 280), H = size, cx = W / 2, cy = H / 2, R = size / 2 - 6, r0 = R * .62;
    var data = spec.series[0].data.map(function (v) { return Math.max(0, v || 0); }), tot = data.reduce(function (a, b) { return a + b; }, 0);
    var svg = el('svg', { viewBox: '0 0 ' + W + ' ' + H, width: W, height: H });
    if (!tot) { var t0 = el('text', { x: cx, y: cy, 'text-anchor': 'middle', class: 'axis-txt' }, svg); t0.textContent = 'Aucune donnée positive'; return svg; }
    var a = -Math.PI / 2;
    data.forEach(function (v, i) {
      if (!v) return; var a2 = a + v / tot * Math.PI * 2, large = a2 - a > Math.PI ? 1 : 0;
      if (v === tot) a2 = a + Math.PI * 2 - 1e-4;
      var p = function (ang, rad) { return (cx + Math.cos(ang) * rad).toFixed(2) + ' ' + (cy + Math.sin(ang) * rad).toFixed(2); };
      var path = el('path', { d: 'M' + p(a, R) + 'A' + R + ' ' + R + ' 0 ' + large + ' 1 ' + p(a2, R) + 'L' + p(a2, r0) + 'A' + r0 + ' ' + r0 + ' 0 ' + large + ' 0 ' + p(a, r0) + 'Z', class: 'f-s' + (i % 8 + 1) + ' slice' }, svg);
      var lbl = spec.labels[i] + ' : ' + fmtVal(spec.series[0].data[i], spec.unit) + ' (' + Math.round(v / tot * 1000) / 10 + ' %)';
      path.addEventListener('pointermove', function (ev) { var r = svg.getBoundingClientRect(); tip.textContent = lbl; tip.style.left = (ev.clientX - r.left) + 'px'; tip.style.top = (ev.clientY - r.top) + 'px'; tip.classList.add('show'); });
      path.addEventListener('pointerleave', function () { tip.classList.remove('show'); });
      a = a2;
    });
    var t1 = el('text', { x: cx, y: cy - 2, 'text-anchor': 'middle', class: 'donut-total' }, svg); t1.textContent = fmtVal(tot, spec.unit);
    var t2 = el('text', { x: cx, y: cy + 18, 'text-anchor': 'middle', class: 'donut-sub' }, svg); t2.textContent = 'Total';
    return svg;
  }

  G.KALIX_CHART = { render: render, fmtVal: fmtVal };
})(window);

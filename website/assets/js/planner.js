/* KALIX — Planificateur : 3 scénarios comparés. Calcul 100 % local, hypothèses visibles. Textes lus dans #pl-i18n (7 langues). */
(function () {
  'use strict';
  var T = window.KALIX, CH = window.KALIX_CHART, d = document;
  if (!T || !CH) return;
  var $ = function (id) { return d.getElementById(id); };
  var I = {}; try { I = JSON.parse($('pl-i18n').textContent); } catch (e) { return; }
  var cur = new Intl.NumberFormat(I.loc, { style: 'currency', currency: 'EUR' }), pct = new Intl.NumberFormat(I.loc, { maximumFractionDigits: 1 });
  function money(c) { return isFinite(c) ? cur.format(c / 100) : '—'; }
  function dur(m) { m = Math.round(m); var y = Math.floor(m / 12), r = m % 12, f = I.fm, o = [];
    if (y) o.push(y + ' ' + f.y[y > 1 ? 1 : 0]); if (r || !y) o.push(r + ' ' + f.m[r > 1 ? 1 : 0]); return o.join(' ' + f.and + ' '); }
  var F = ['rev', 'dep', 'depart', 'objectif', 'taux', 'infl', 'annees', 'ecart'];
  var DEF = { rev: 2400, dep: 1750, depart: 1000, objectif: 10000, taux: 3, infl: 2, annees: 15, ecart: 1.5 };
  var store = { get: function () { try { return JSON.parse(localStorage.getItem('kalix_planner')) || null; } catch (e) { return null; } }, set: function (v) { try { localStorage.setItem('kalix_planner', JSON.stringify(v)); return true; } catch (e) { return false; } } };
  function num(id) { var v = parseFloat(String($(id).value).replace(',', '.')); return isFinite(v) ? v : 0; }
  function read() { var p = {}; F.forEach(function (k) { p[k] = num(k); }); p.annees = Math.min(40, Math.max(1, Math.round(p.annees))); p.taux = Math.min(20, Math.max(0, p.taux)); p.infl = Math.min(20, Math.max(0, p.infl)); p.ecart = Math.min(5, Math.max(0, p.ecart)); return p; }
  function write(p) { F.forEach(function (k) { $(k).value = p[k]; }); }
  var last = null;
  function compute(p) {
    var cap = T.C(p.rev) - T.C(p.dep), months = p.annees * 12, start = T.C(p.depart), goal = T.C(p.objectif), dep = T.C(p.dep), e = String(p.ecart);
    var sc = I.scen, defs = [
      { name: sc[0][0], note: sc[0][1].replace('{e}', e), save: Math.max(0, Math.round(cap * 0.7)), rate: Math.max(0, p.taux - p.ecart) },
      { name: sc[1][0], note: sc[1][1], save: Math.max(0, cap), rate: p.taux },
      { name: sc[2][0], note: sc[2][1].replace('{e}', e), save: Math.max(0, cap + Math.round(dep * 0.1)), rate: p.taux + p.ecart }];
    defs.forEach(function (s) {
      var g = T.grow({ startC: start, monthlyC: s.save, annualPct: s.rate, months: months, inflationPct: p.infl });
      s.g = g; s.toGoal = T.monthsToTarget(start, s.save, s.rate, goal, 1200); s.final = g.final; s.real = g.rows.length ? g.rows[g.rows.length - 1].real : start;
    });
    return { cap: cap, months: months, start: start, goal: goal, scen: defs };
  }
  function kpi(label, val, tone) { return '<div class="kpi' + (tone ? ' ' + tone : '') + '"><span class="kpi-label">' + label + '</span><strong class="kpi-value">' + val + '</strong></div>'; }
  function render() {
    var p = read(), r = compute(p); last = { p: p, r: r }; var warn = [];
    if (r.cap <= 0) warn.push(I.w1); if (p.objectif <= p.depart) warn.push(I.w2);
    $('pl-warn').innerHTML = warn.map(function (w) { return '<div class="callout callout-warn"><p>' + w + '</p></div>'; }).join('');
    var k = I.kpi; $('pl-kpis').innerHTML = kpi(k[0], money(r.cap), r.cap > 0 ? 'main' : '') + kpi(k[1], p.rev > 0 ? pct.format(r.cap / T.C(p.rev) * 100) + ' %' : '—') + kpi(k[2], money(r.goal)) + kpi(k[3], p.annees + ' ' + I.y[p.annees > 1 ? 1 : 0]);
    var labels = r.scen[1].g.rows.map(function (x) { return x.m % 12 === 0 ? (x.m / 12) + ' ' + I.y[0].charAt(0) : 'M' + x.m; });
    CH.render($('pl-chart'), { type: 'line', title: I.chart, labels: labels, unit: 'money',
      series: r.scen.map(function (s, i) { return { name: s.name, data: s.g.rows.map(function (x) { return x.balance; }), dashed: i !== 1 }; }).concat([{ name: I.goal, data: labels.map(function () { return r.goal; }), dashed: true }]) });
    $('pl-tbody').innerHTML = r.scen.map(function (s) {
      return '<tr><th scope="row">' + s.name + '<br><small class="muted">' + s.note + '</small></th><td>' + money(s.save) + '</td><td>' + (s.toGoal === 0 ? I.done : s.toGoal == null ? '—' : dur(s.toGoal)) + '</td><td>' + money(s.final) + '</td><td>' + money(s.g.contributions) + '</td><td>' + money(s.g.interest) + '</td><td>' + money(s.real) + '</td></tr>';
    }).join('');
    var c = r.scen[1], when = c.toGoal === 0 ? I.now : c.toGoal == null ? I.never : I.inD.replace('{d}', dur(c.toGoal));
    $('pl-summary').textContent = I.sum.replace('{save}', money(c.save)).replace('{goal}', money(r.goal)).replace('{when}', when);
  }
  function csv() {
    if (!last) return; var r = last.r, rows = [I.csv];
    r.scen.forEach(function (s) { rows.push([s.name, s.save / 100, s.toGoal == null ? I.notReached : s.toGoal, s.final / 100, s.g.contributions / 100, s.g.interest / 100, s.real / 100]); });
    var txt = '﻿' + rows.map(function (x) { return x.map(function (v) { return '"' + String(v).replace(/"/g, '""').replace('.', ',') + '"'; }).join(';'); }).join('\r\n');
    var a = d.createElement('a'); a.href = URL.createObjectURL(new Blob([txt], { type: 'text/csv;charset=utf-8' })); a.download = 'kalix-planner.csv'; d.body.appendChild(a); a.click(); a.remove();
  }
  function toast(m) { if (window.KALIX_SITE) window.KALIX_SITE.toast(m, 'ok'); }
  var saved = store.get(), h = location.hash.match(/^#p=([A-Za-z0-9_-]+)$/), init = DEF;
  try { if (h) init = Object.assign({}, DEF, JSON.parse(atob(h[1].replace(/-/g, '+').replace(/_/g, '/')))); else if (saved) init = Object.assign({}, DEF, saved); } catch (e) { init = DEF; }
  write(init); render();
  F.forEach(function (k) { $(k).addEventListener('input', render); });
  $('pl-csv').addEventListener('click', csv);
  $('pl-print').addEventListener('click', function () { window.print(); });
  $('pl-save').addEventListener('click', function () { toast(store.set(read()) ? I.ok.saved : I.ok.fail); });
  $('pl-share').addEventListener('click', function () {
    var b = btoa(JSON.stringify(read())).replace(/\+/g, '-').replace(/\//g, '_'), url = location.origin + location.pathname + '#p=' + b;
    if (navigator.clipboard) navigator.clipboard.writeText(url).then(function () { toast(I.ok.copied); }, function () { prompt(I.ok.copy, url); }); else prompt(I.ok.copy, url);
  });
  $('pl-reset').addEventListener('click', function () { write(DEF); render(); });
})();

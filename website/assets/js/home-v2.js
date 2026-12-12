/* KALIX — accueil : gemme 3D (canvas) qui suit le curseur, compteurs. Respecte prefers-reduced-motion. */
(function () {
  'use strict';
  var d = document, w = window;
  var reduce = w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches || d.body.classList.contains('motion-off');
  var host = d.querySelector('.prism-bg');
  if (host && w.HTMLCanvasElement) {
    var cv = d.createElement('canvas'); cv.setAttribute('aria-hidden', 'true'); host.innerHTML = ''; host.appendChild(cv);
    host.className = 'prism-bg prism-gem'; host.style.animation = 'none';
    var ctx = cv.getContext('2d'), S = 0, dpr = Math.min(2, w.devicePixelRatio || 1);
    var V = [[1, 0, 0], [-1, 0, 0], [0, 1.25, 0], [0, -1.25, 0], [0, 0, 1], [0, 0, -1]];
    var Fc = [[0, 2, 4], [4, 2, 1], [1, 2, 5], [5, 2, 0], [4, 3, 0], [1, 3, 4], [5, 3, 1], [0, 3, 5]];
    var ry = .6, rx = .35, ty = .6, tx = .35, t0 = 0;
    function size() { S = Math.max(120, host.clientWidth); cv.width = S * dpr; cv.height = S * dpr; cv.style.width = S + 'px'; cv.style.height = S + 'px'; }
    function draw(t) {
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0); ctx.clearRect(0, 0, S, S);
      var cy = Math.cos(ry), sy = Math.sin(ry), cx = Math.cos(rx), sx = Math.sin(rx);
      var P = V.map(function (v) { var x = v[0] * cy + v[2] * sy, z = -v[0] * sy + v[2] * cy, y = v[1] * cx - z * sx; z = v[1] * sx + z * cx; var k = 3.2 / (3.2 - z); return [S / 2 + x * k * S * .28, S / 2 - y * k * S * .28, z, x, y, z]; });
      var faces = Fc.map(function (f) {
        var a = P[f[0]], b = P[f[1]], c = P[f[2]], ux = b[3] - a[3], uy = b[4] - a[4], uz = b[5] - a[5], vx = c[3] - a[3], vy = c[4] - a[4], vz = c[5] - a[5];
        var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx, l = Math.sqrt(nx * nx + ny * ny + nz * nz) || 1;
        return { f: f, z: (a[2] + b[2] + c[2]) / 3, lit: Math.max(0, (nx * -.4 + ny * .7 + nz * .6) / l) , vis: nz / l };
      }).sort(function (p, q) { return p.z - q.z; });
      faces.forEach(function (o) {
        var a = P[o.f[0]], b = P[o.f[1]], c = P[o.f[2]], L = .18 + .72 * o.lit;
        ctx.beginPath(); ctx.moveTo(a[0], a[1]); ctx.lineTo(b[0], b[1]); ctx.lineTo(c[0], c[1]); ctx.closePath();
        ctx.fillStyle = 'hsl(' + (38 + o.lit * 6) + ',' + (30 + o.lit * 35) + '%,' + (10 + L * 62) + '%)'; ctx.fill();
        ctx.strokeStyle = 'rgba(245,225,170,' + (.12 + o.lit * .35) + ')'; ctx.lineWidth = 1; ctx.stroke();
      });
    }
    function frame(t) { ry += (ty + w.scrollY * .0035 - ry) * .06 + (reduce ? 0 : .004); rx += (tx - rx) * .06; draw(t); if (!reduce) w.requestAnimationFrame(frame); }
    size(); w.addEventListener('resize', function () { size(); draw(0); });
    if (!reduce) {
      w.addEventListener('pointermove', function (e) { if (e.pointerType !== 'mouse') return; ty = (e.clientX / w.innerWidth - .5) * 2.4 + .6; tx = (e.clientY / w.innerHeight - .5) * 1.2; }, { passive: true });
      w.requestAnimationFrame(frame);
    } else draw(0);
  }
  var nf = new Intl.NumberFormat(d.documentElement.lang || 'fr');
  d.querySelectorAll('[data-fact]').forEach(function (el) {
    var end = parseInt(el.getAttribute('data-fact'), 10); if (reduce || !('IntersectionObserver' in w)) { el.textContent = nf.format(end); return; }
    var io = new IntersectionObserver(function (es) { es.forEach(function (e) { if (!e.isIntersecting) return; io.disconnect(); var t0 = performance.now(); (function s(t) { var k = Math.min(1, (t - t0) / 1200); el.textContent = nf.format(Math.round(end * (1 - Math.pow(1 - k, 3)))); if (k < 1) w.requestAnimationFrame(s); })(t0); }); }, { threshold: .5 });
    io.observe(el);
  });
})();

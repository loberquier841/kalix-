/* KALIX v2 — thème, recherche globale, progression de lecture. Local uniquement : aucune requête hors du site. */
(function () {
  'use strict';
  var d = document, w = window, root = d.documentElement;
  var lang = (root.lang || 'fr').slice(0, 2);
  var base = d.body.getAttribute('data-root') || '';
  var L = {
    fr: ['Rechercher', 'Thème clair / sombre', 'Rechercher une page, un simulateur, une question…', 'Aucun résultat. Essayez un autre mot.', 'Tapez pour chercher · ↑ ↓ pour naviguer · Entrée pour ouvrir · Échap pour fermer', 'Fermer'],
    en: ['Search', 'Light / dark theme', 'Search a page, a simulator, a question…', 'No result. Try another word.', 'Type to search · ↑ ↓ to move · Enter to open · Esc to close', 'Close'],
    de: ['Suchen', 'Helles / dunkles Design', 'Seite, Simulator oder Frage suchen…', 'Kein Ergebnis. Versuchen Sie ein anderes Wort.', 'Tippen zum Suchen · ↑ ↓ zum Navigieren · Enter zum Öffnen · Esc zum Schließen', 'Schließen'],
    nl: ['Zoeken', 'Licht / donker thema', 'Zoek een pagina, simulator of vraag…', 'Geen resultaat. Probeer een ander woord.', 'Typ om te zoeken · ↑ ↓ om te navigeren · Enter om te openen · Esc om te sluiten', 'Sluiten'],
    es: ['Buscar', 'Tema claro / oscuro', 'Busca una página, un simulador, una pregunta…', 'Sin resultados. Prueba otra palabra.', 'Escribe para buscar · ↑ ↓ para moverte · Intro para abrir · Esc para cerrar', 'Cerrar'],
    pt: ['Pesquisar', 'Tema claro / escuro', 'Pesquise uma página, um simulador, uma pergunta…', 'Sem resultados. Tente outra palavra.', 'Escreva para pesquisar · ↑ ↓ para navegar · Enter para abrir · Esc para fechar', 'Fechar'],
    it: ['Cerca', 'Tema chiaro / scuro', 'Cerca una pagina, un simulatore, una domanda…', 'Nessun risultato. Prova un’altra parola.', 'Scrivi per cercare · ↑ ↓ per spostarti · Invio per aprire · Esc per chiudere', 'Chiudi']
  };
  var T = L[lang] || L.fr;
  var ICON_S = '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><circle cx="11" cy="11" r="7"/><path d="m20.5 20.5-4-4"/></svg>';
  var ICON_T = '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M20 14.5A8 8 0 0 1 9.5 4a8 8 0 1 0 10.5 10.5z"/></svg>';

  /* ---------- Thème */
  function setTheme(t) { root.setAttribute('data-theme', t); try { localStorage.setItem('kalix_theme', JSON.stringify(t)); } catch (e) {} var m = d.querySelector('meta[name="theme-color"]'); if (m) m.setAttribute('content', t === 'dark' ? '#0B0C0F' : '#F7F9FC'); }
  setTheme(root.getAttribute('data-theme') || 'dark');

  /* ---------- Boutons d'en-tête */
  var actions = d.querySelector('.nav-actions');
  if (actions) {
    var bs = d.createElement('button'); bs.type = 'button'; bs.className = 'icon-btn'; bs.setAttribute('aria-label', T[0]); bs.setAttribute('aria-haspopup', 'dialog'); bs.innerHTML = ICON_S;
    var bt = d.createElement('button'); bt.type = 'button'; bt.className = 'icon-btn'; bt.setAttribute('aria-label', T[1]); bt.innerHTML = ICON_T;
    actions.insertBefore(bt, actions.firstChild); actions.insertBefore(bs, actions.firstChild);
    bt.addEventListener('click', function () { setTheme(root.getAttribute('data-theme') === 'dark' ? 'light' : 'dark'); });
    bs.addEventListener('click', openSearch);
  }

  /* ---------- Progression de lecture */
  var bar = d.createElement('div'); bar.className = 'read-progress'; bar.setAttribute('aria-hidden', 'true'); d.body.appendChild(bar);
  var tick = false;
  function prog() { tick = false; var h = root.scrollHeight - w.innerHeight; bar.style.transform = 'scaleX(' + (h > 0 ? Math.min(1, w.scrollY / h) : 0) + ')'; }
  w.addEventListener('scroll', function () { if (!tick) { tick = true; requestAnimationFrame(prog); } }, { passive: true });

  /* ---------- Recherche globale */
  var overlay, input, list, index = null, active = -1, lastFocus;
  function norm(s) { return String(s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''); }
  function lev(a, b, max) { /* distance d'édition bornée */
    if (Math.abs(a.length - b.length) > max) return max + 1;
    var prev = [], cur, i, j; for (j = 0; j <= b.length; j++) prev[j] = j;
    for (i = 1; i <= a.length; i++) { cur = [i]; var rowMin = i; for (j = 1; j <= b.length; j++) { cur[j] = Math.min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1)); if (cur[j] < rowMin) rowMin = cur[j]; } if (rowMin > max) return max + 1; prev = cur; }
    return prev[b.length];
  }
  function fuzzy(q, word) { var max = q.length >= 7 ? 2 : 1; return lev(q, word, max) <= max || (word.length > q.length && lev(q, word.slice(0, q.length), max) <= max); }
  function score(it, toks) {
    var s = 0, t = norm(it.t), k = norm(it.k), dd = norm(it.d);
    for (var n = 0; n < toks.length; n++) {
      var q = toks[n], hit = 0;
      if (t.indexOf(q) === 0) hit = 12; else if (t.indexOf(q) > -1) hit = 9; else if (k.indexOf(q) > -1) hit = 6; else if (dd.indexOf(q) > -1) hit = 3;
      else if (q.length >= 4) { var tw = t.split(/[^a-z0-9]+/), kw = k.split(/[^a-z0-9]+/), m;
        for (m = 0; m < tw.length && !hit; m++) { if (tw[m].length >= 4 && fuzzy(q, tw[m])) hit = 8; }
        for (m = 0; m < kw.length && !hit; m++) { if (kw[m].length >= 4 && fuzzy(q, kw[m])) hit = 2; } }
      if (!hit) return 0; s += hit;
    }
    return s;
  }
  function build() {
    overlay = d.createElement('div'); overlay.className = 'gs-overlay'; overlay.hidden = true;
    overlay.innerHTML = '<div class="gs-box" role="dialog" aria-modal="true" aria-label="' + T[0] + '"><div class="gs-input-row">' + ICON_S + '<input class="gs-input" type="search" autocomplete="off" spellcheck="false" aria-label="' + T[0] + '" placeholder="' + T[2] + '"><button type="button" class="icon-btn" data-gs-close aria-label="' + T[5] + '"><svg viewBox="0 0 24 24" aria-hidden="true"><path d="M6 6l12 12M18 6 6 18"/></svg></button></div><ul class="gs-results" role="listbox"></ul><p class="gs-hint">' + T[4] + '</p></div>';
    d.body.appendChild(overlay);
    input = overlay.querySelector('.gs-input'); list = overlay.querySelector('.gs-results');
    overlay.addEventListener('click', function (e) { if (e.target === overlay || e.target.closest('[data-gs-close]')) closeSearch(); });
    input.addEventListener('input', run);
    overlay.addEventListener('keydown', function (e) {
      var items = list.querySelectorAll('.gs-item');
      if (e.key === 'Escape') { closeSearch(); }
      else if (e.key === 'ArrowDown') { e.preventDefault(); mark(Math.min(items.length - 1, active + 1)); }
      else if (e.key === 'ArrowUp') { e.preventDefault(); mark(Math.max(0, active - 1)); }
      else if (e.key === 'Enter' && items[active]) { items[active].querySelector('a').click(); }
      else if (e.key === 'Tab') { var f = overlay.querySelectorAll('input,button,a'); if (!f.length) return; var first = f[0], last = f[f.length - 1]; if (e.shiftKey && d.activeElement === first) { e.preventDefault(); last.focus(); } else if (!e.shiftKey && d.activeElement === last) { e.preventDefault(); first.focus(); } }
    });
  }
  function mark(i) { var items = list.querySelectorAll('.gs-item'); items.forEach(function (x, n) { x.classList.toggle('is-active', n === i); x.setAttribute('aria-selected', String(n === i)); }); active = i; if (items[i]) items[i].scrollIntoView({ block: 'nearest' }); }
  function render(res) {
    list.innerHTML = '';
    if (!res.length) { var li = d.createElement('li'); li.className = 'gs-empty'; li.textContent = input.value.trim() ? T[3] : ''; list.appendChild(li); active = -1; return; }
    res.forEach(function (it) { var li = d.createElement('li'); li.className = 'gs-item'; li.setAttribute('role', 'option'); var a = d.createElement('a'); a.href = base + it.u; var st = d.createElement('strong'); st.textContent = it.t; var sp = d.createElement('span'); sp.textContent = it.d; a.appendChild(st); a.appendChild(sp); li.appendChild(a); list.appendChild(li); });
    mark(0);
  }
  function run() {
    var q = norm(input.value).trim(); if (!q) { render(index ? index.slice(0, 8) : []); return; }
    var toks = q.split(/\s+/); var res = [];
    (index || []).forEach(function (it) { var s = score(it, toks); if (s) res.push({ s: s, it: it }); });
    res.sort(function (a, b) { return b.s - a.s; }); render(res.slice(0, 10).map(function (r) { return r.it; }));
  }
  function load(cb) {
    if (index) return cb();
    fetch(base + 'assets/search-index.json', { credentials: 'omit' }).then(function (r) { return r.json(); }).then(function (all) { index = all.filter(function (x) { return x.l === lang; }); cb(); }).catch(function () { index = []; cb(); });
  }
  function openSearch() { if (!overlay) build(); lastFocus = d.activeElement; overlay.hidden = false; d.body.style.overflow = 'hidden'; load(function () { run(); input.focus(); }); }
  function closeSearch() { if (!overlay) return; overlay.hidden = true; d.body.style.overflow = ''; if (lastFocus && lastFocus.focus) lastFocus.focus(); }
  d.addEventListener('keydown', function (e) {
    var tag = (d.activeElement && d.activeElement.tagName) || '';
    if ((e.key === 'k' && (e.metaKey || e.ctrlKey)) || (e.key === '/' && !/INPUT|TEXTAREA|SELECT/.test(tag))) { e.preventDefault(); openSearch(); }
  });
})();

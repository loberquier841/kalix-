/* KALIX — Interface du laboratoire de simulations.
   Catalogue (recherche, catégories, favoris, récents), formulaire généré depuis la définition,
   résultats instantanés, scénarios (duplication, comparaison), sensibilité, exports, partage. */
(function () {
  'use strict';
  var T = window.KALIX, CH = window.KALIX_CHART, SITE = window.KALIX_SITE, d = document;
  if (!T || !CH || !SITE) return;
  var esc = SITE.esc, store = SITE.store, toast = SITE.toast;
  var catName = {}; T.CATEGORIES.forEach(function (c) { catName[c[0]] = c[1]; });

  /* ------------------------------------------------ Mémoire locale (opt-in) */
  var mem = { on: store.get('kalix_lab_memory', false), favs: [], recent: [], scen: {} };
  if (mem.on) { mem.favs = store.get('kalix_lab_favs', []); mem.recent = store.get('kalix_lab_recent', []); }
  function persist() { if (!mem.on) return; store.set('kalix_lab_favs', mem.favs); store.set('kalix_lab_recent', mem.recent); Object.keys(mem.scen).forEach(function (id) { store.set('kalix_lab_scen_' + id, mem.scen[id]); }); }
  function getScen(id) {
    if (!mem.scen[id]) { var saved = mem.on ? store.get('kalix_lab_scen_' + id, null) : null; mem.scen[id] = saved && saved.list && saved.list.length ? saved : { list: [{ name: 'Référence', params: T.defaults(T.get(id)) }], active: 0 }; }
    return mem.scen[id];
  }

  /* ------------------------------------------------ Catalogue */
  var grid = d.getElementById('lab-grid'), search = d.getElementById('lab-search'), catSel = d.getElementById('lab-cat'), count = d.getElementById('lab-count'), memBox = d.getElementById('lab-memory');
  var catalog = d.getElementById('lab-catalog'), simView = d.getElementById('lab-sim'), filter = 'all';
  T.CATEGORIES.forEach(function (c) { var n = T.list.filter(function (s) { return s.cat.indexOf(c[0]) >= 0; }).length; var o = d.createElement('option'); o.value = c[0]; o.textContent = c[1] + ' (' + n + ')'; catSel.appendChild(o); });
  d.getElementById('lab-total').textContent = T.list.length;
  memBox.checked = mem.on;
  memBox.addEventListener('change', function () {
    mem.on = memBox.checked; store.set('kalix_lab_memory', mem.on);
    if (mem.on) { persist(); toast('Vos favoris, récents et scénarios seront conservés dans ce navigateur.', 'ok'); }
    else { store.keys('kalix_lab_').forEach(function (k) { if (k !== 'kalix_lab_memory') store.del(k); }); toast('Mémoire locale désactivée : les données du laboratoire ont été effacées de ce navigateur.'); }
  });
  function norm(s) { return String(s).toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''); }
  function renderCatalog() {
    var q = norm(search.value.trim()), cat = catSel.value, list = T.list.filter(function (s) {
      if (cat !== 'all' && s.cat.indexOf(cat) < 0) return false;
      if (filter === 'popular' && !s.popular) return false;
      if (filter === 'favs' && mem.favs.indexOf(s.id) < 0) return false;
      if (filter === 'recent' && mem.recent.indexOf(s.id) < 0) return false;
      if (q && norm(s.name + ' ' + s.short + ' ' + s.cat.map(function (c) { return catName[c]; }).join(' ')).indexOf(q) < 0) return false;
      return true;
    });
    if (filter === 'recent') list.sort(function (a, b) { return mem.recent.indexOf(a.id) - mem.recent.indexOf(b.id); });
    count.textContent = list.length + (list.length > 1 ? ' simulateurs' : ' simulateur');
    if (!list.length) { grid.innerHTML = '<div class="empty" style="grid-column:1/-1">' + (filter === 'favs' ? 'Aucun favori pour l’instant. Cliquez sur ☆ pour en ajouter.' : filter === 'recent' ? 'Aucun simulateur récemment ouvert.' : 'Aucun simulateur ne correspond à cette recherche.') + '</div>'; return; }
    grid.innerHTML = list.map(function (s) {
      var fav = mem.favs.indexOf(s.id) >= 0;
      return '<article class="card sim-card"><h3><a href="#/' + s.id + '">' + esc(s.name) + '</a></h3><p>' + esc(s.short) + '</p><div class="cats">' + s.cat.slice(0, 3).map(function (c) { return '<span class="tag">' + esc(catName[c]) + '</span>'; }).join('') + (s.popular ? '<span class="tag">Populaire</span>' : '') + '</div>' +
        '<button type="button" class="fav-btn" data-fav="' + s.id + '" aria-pressed="' + fav + '" aria-label="' + (fav ? 'Retirer des favoris : ' : 'Ajouter aux favoris : ') + esc(s.name) + '">' + (fav ? '★' : '☆') + '</button></article>';
    }).join('');
  }
  function toggleFav(id) {
    var i = mem.favs.indexOf(id); if (i >= 0) mem.favs.splice(i, 1); else mem.favs.push(id);
    persist(); if (!mem.on) toast('Favori enregistré pour cette visite. Activez « Mémoriser sur cet appareil » pour le conserver.');
  }
  grid.addEventListener('click', function (e) { var b = e.target.closest('[data-fav]'); if (!b) return; e.preventDefault(); toggleFav(b.getAttribute('data-fav')); renderCatalog(); var nb = grid.querySelector('[data-fav="' + b.getAttribute('data-fav') + '"]'); if (nb) nb.focus(); });
  search.addEventListener('input', renderCatalog); catSel.addEventListener('change', renderCatalog);
  d.querySelectorAll('[data-lab-filter]').forEach(function (c) { c.addEventListener('click', function () { filter = c.getAttribute('data-lab-filter'); d.querySelectorAll('[data-lab-filter]').forEach(function (x) { x.setAttribute('aria-pressed', String(x === c)); }); renderCatalog(); }); });

  /* ------------------------------------------------ Formatage */
  function fmtK(k) { var v = k.value; switch (k.type) { case 'money': return T.fmt(v); case 'pct': return T.fmtPct(v, k.digits == null ? 1 : k.digits); case 'num': return T.fmtNum(v); case 'months': return T.fmtMonths(v); default: return v == null ? '—' : String(v); } }
  function fmtCell(v, type) { if (v == null) return '—'; if (type === 'money') return T.fmt(v); if (type === 'pct') return T.fmtPct(v); if (type === 'num') return T.fmtNum(v); return esc(v); }
  function b64e(o) { var s = unescape(encodeURIComponent(JSON.stringify(o))); return btoa(s).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, ''); }
  function b64d(s) { s = s.replace(/-/g, '+').replace(/_/g, '/'); while (s.length % 4) s += '='; return JSON.parse(decodeURIComponent(escape(atob(s)))); }
  function download(name, mime, text) { var blob = new Blob([text], { type: mime + ';charset=utf-8' }), a = d.createElement('a'); a.href = URL.createObjectURL(blob); a.download = name; d.body.appendChild(a); a.click(); setTimeout(function () { URL.revokeObjectURL(a.href); a.remove(); }, 500); }
  function csvCell(v) { var s = String(v == null ? '' : v); return /[";\n]/.test(s) ? '"' + s.replace(/"/g, '""') + '"' : s; }
  function centsCsv(v) { return (v / 100).toFixed(2).replace('.', ','); }

  /* ------------------------------------------------ Champs */
  function sliderRange(f, v) {
    var min = f.min != null ? f.min : 0, max = f.max != null ? f.max : 100, dv = Math.abs(Number(f.default) || 0);
    if (f.type === 'money') { max = Math.min(max, Math.max(dv * 4, 1000)); if (min < 0) min = -max; }
    else if (f.type === 'percent') { max = Math.min(max, Math.max(dv * 3, 10)); if (min < 0) min = Math.max(min, -max); }
    else if (max > 600) max = Math.max(dv * 4, 10);
    if (v > max) max = v; if (v < min) min = v;
    return [min, max];
  }
  function fieldHTML(f, v) {
    var id = 'f_' + f.key, help = f.help ? '<p class="help" id="' + id + '-help">' + esc(f.help) + '</p>' : '', err = '<p class="error" id="' + id + '-err" hidden></p>', desc = 'aria-describedby="' + (f.help ? id + '-help ' : '') + id + '-err"';
    if (f.type === 'select') return '<div class="field"><label for="' + id + '">' + esc(f.label) + '</label><select class="input" id="' + id + '" name="' + f.key + '" ' + desc + '>' + f.options.map(function (o) { return '<option value="' + esc(o[0]) + '"' + (String(o[0]) === String(v) ? ' selected' : '') + '>' + esc(o[1]) + '</option>'; }).join('') + '</select>' + help + err + '</div>';
    if (f.type === 'bool') return '<div class="field"><label class="check"><input type="checkbox" id="' + id + '" name="' + f.key + '"' + (v ? ' checked' : '') + ' ' + desc + '> ' + esc(f.label) + '</label>' + help + err + '</div>';
    if (f.type === 'date') return '<div class="field"><label for="' + id + '">' + esc(f.label) + '</label><input class="input" type="date" id="' + id + '" name="' + f.key + '" value="' + esc(v) + '" ' + desc + '>' + help + err + '</div>';
    if (f.type === 'text') return '<div class="field"><label for="' + id + '">' + esc(f.label) + '</label><input class="input" type="text" maxlength="80" id="' + id + '" name="' + f.key + '" value="' + esc(v) + '" ' + desc + '>' + help + err + '</div>';
    if (f.type === 'rows') return rowsHTML(f, v || []);
    var r = sliderRange(f, Number(v)), step = f.step || 1;
    return '<div class="field"><label for="' + id + '">' + esc(f.label) + '</label><div class="input-wrap"><input class="input" type="text" inputmode="decimal" autocomplete="off" data-num id="' + id + '" name="' + f.key + '" value="' + esc(String(v).replace('.', ',')) + '" ' + desc + '><span class="unit" aria-hidden="true">' + esc(f.unit || '') + '</span></div>' +
      '<input type="range" data-range-for="' + id + '" min="' + r[0] + '" max="' + r[1] + '" step="' + step + '" value="' + esc(v) + '" aria-label="' + esc(f.label) + ' (curseur)" tabindex="-1">' + help + err + '</div>';
  }
  function cellHTML(f, c, ri, val) {
    var id = 'r_' + f.key + '_' + ri + '_' + c.key, lab = '<label for="' + id + '">' + esc(c.label) + '</label>', wide = c.type === 'text' ? ' wide' : '';
    if (c.type === 'select') return '<div class="cell"><label for="' + id + '">' + esc(c.label) + '</label><select class="input" id="' + id + '" data-row="' + ri + '" data-col="' + c.key + '">' + c.options.map(function (o) { return '<option value="' + esc(o[0]) + '"' + (String(o[0]) === String(val) ? ' selected' : '') + '>' + esc(o[1]) + '</option>'; }).join('') + '</select></div>';
    if (c.type === 'bool') return '<div class="cell"><span class="label small">' + esc(c.label) + '</span><label class="check"><input type="checkbox" id="' + id + '" data-row="' + ri + '" data-col="' + c.key + '"' + (val ? ' checked' : '') + '> Oui</label></div>';
    if (c.type === 'text') return '<div class="cell' + wide + '">' + lab + '<input class="input" type="text" maxlength="80" id="' + id + '" data-row="' + ri + '" data-col="' + c.key + '" value="' + esc(val) + '"></div>';
    return '<div class="cell">' + lab + '<input class="input" type="text" inputmode="decimal" autocomplete="off" id="' + id + '" data-row="' + ri + '" data-col="' + c.key + '" value="' + esc(String(val).replace('.', ',')) + '"></div>';
  }
  function rowsHTML(f, rows) {
    return '<fieldset class="rows-edit" data-rows="' + f.key + '"><legend>' + esc(f.label) + '</legend>' + rows.map(function (r, ri) {
      return '<div class="row-edit" role="group" aria-label="Ligne ' + (ri + 1) + '">' + f.columns.map(function (c) { return cellHTML(f, c, ri, r[c.key]); }).join('') + '<button type="button" class="btn btn-sm btn-ghost btn-danger row-del" data-del-row="' + ri + '" aria-label="Supprimer la ligne ' + (ri + 1) + '">Supprimer</button></div>';
    }).join('') + '<button type="button" class="btn btn-sm" data-add-row>+ Ajouter une ligne</button><p class="error" id="f_' + f.key + '-err" hidden></p></fieldset>';
  }
  function readForm(form, def) {
    var p = {};
    def.inputs.forEach(function (f) {
      if (f.type === 'rows') {
        var fs = form.querySelector('[data-rows="' + f.key + '"]'), rows = [];
        fs.querySelectorAll('.row-edit').forEach(function (re, ri) { var o = {}; f.columns.forEach(function (c) { var inp = re.querySelector('[data-col="' + c.key + '"]'); o[c.key] = c.type === 'bool' ? inp.checked : (c.type === 'text' || c.type === 'select' ? inp.value : inp.value); }); rows.push(o); });
        p[f.key] = rows; return;
      }
      var inp = form.querySelector('[name="' + f.key + '"]'); if (!inp) return;
      p[f.key] = f.type === 'bool' ? inp.checked : inp.value;
    });
    return p;
  }

  /* ------------------------------------------------ Vue simulateur */
  var cur = null; // { def, sc, res, timer }
  function open(id, sharedParams) {
    var def = T.get(id);
    if (!def) { showCatalog(); toast('Ce simulateur n’existe pas.', 'err'); return; }
    var sc = getScen(id);
    if (sharedParams) { var v = T.validate(def, sharedParams); sc.list.push({ name: 'Lien partagé', params: v.params }); sc.active = sc.list.length - 1; }
    mem.recent = [id].concat(mem.recent.filter(function (x) { return x !== id; })).slice(0, 12); persist();
    cur = { def: def, sc: sc };
    catalog.hidden = true; simView.hidden = false;
    renderSim(); window.scrollTo(0, Math.max(0, simView.getBoundingClientRect().top + window.scrollY - 90));
    d.title = def.name + ' — Laboratoire de simulations — KALIX';
    var h = simView.querySelector('h2'); if (h) { h.tabIndex = -1; h.focus({ preventScroll: true }); }
  }
  function showCatalog() { cur = null; simView.hidden = true; catalog.hidden = false; simView.innerHTML = ''; d.title = 'Laboratoire de simulations financières — KALIX'; renderCatalog(); }

  function renderSim() {
    var def = cur.def, sc = cur.sc, params = sc.list[sc.active].params, fav = mem.favs.indexOf(def.id) >= 0;
    var simple = def.inputs.filter(function (f) { return f.type !== 'rows'; }), rowsF = def.inputs.filter(function (f) { return f.type === 'rows'; });
    var first = simple.slice(0, 8), more = simple.slice(8);
    simView.innerHTML =
      '<div class="lab-head"><div><a href="#/" class="btn btn-ghost btn-sm no-print">← Tous les simulateurs</a><h2>' + esc(def.name) + '</h2><p class="muted" style="max-width:720px;margin:0">' + esc(def.goal) + '</p>' +
      '<div class="row" style="margin-top:10px">' + def.cat.map(function (c) { return '<span class="badge badge-na">' + esc(catName[c]) + '</span>'; }).join('') + '<span class="badge badge-fict">Données fictives</span></div></div>' +
      '<div class="row no-print"><button type="button" class="btn btn-sm" id="sim-fav" aria-pressed="' + fav + '">' + (fav ? '★ Favori' : '☆ Ajouter aux favoris') + '</button><button type="button" class="btn btn-sm" id="sim-reset">Réinitialiser</button></div></div>' +
      '<div class="print-only"><p><strong>KALIX — Laboratoire de simulations</strong> · Rapport généré le ' + T.fmtDate(T.parseISO(T.todayISO())) + ' · Scénario : ' + esc(sc.list[sc.active].name) + '</p></div>' +
      '<div class="scen-bar no-print" role="toolbar" aria-label="Scénarios"><span class="label">Scénarios</span>' + sc.list.map(function (s, i) { return '<button type="button" class="chip" data-scen="' + i + '" aria-pressed="' + (i === sc.active) + '">' + esc(s.name) + '</button>'; }).join('') +
      '<button type="button" class="btn btn-sm" id="scen-dup">Dupliquer</button><button type="button" class="btn btn-sm" id="scen-ren">Renommer</button>' + (sc.list.length > 1 ? '<button type="button" class="btn btn-sm btn-danger" id="scen-del">Supprimer</button>' : '') + '</div>' +
      '<div class="lab-layout"><form class="card lab-form" id="sim-form" novalidate aria-label="Paramètres du simulateur"><h3 style="margin:0;font-size:1.05rem">Paramètres <span class="muted small">— ' + esc(sc.list[sc.active].name) + '</span></h3>' +
      first.map(function (f) { return fieldHTML(f, params[f.key]); }).join('') +
      (more.length ? '<details class="more"><summary>Paramètres avancés (' + more.length + ')</summary><div class="stack">' + more.map(function (f) { return fieldHTML(f, params[f.key]); }).join('') + '</div></details>' : '') +
      rowsF.map(function (f) { return fieldHTML(f, params[f.key]); }).join('') +
      '<p class="small muted" style="margin:0">Les résultats se mettent à jour à chaque modification. Aucune donnée n’est envoyée.</p></form>' +
      '<div class="lab-results"><div id="sim-alerts" aria-live="polite"></div><p class="lab-summary" id="sim-summary" aria-live="polite"></p><div class="kpi-grid" id="sim-kpis"></div><div class="chart-grid" id="sim-charts"></div>' +
      '<div data-tabs><div class="tabs" role="tablist" aria-label="Détails du résultat">' +
      ['Tableau', 'Explications', 'Comparer les scénarios', 'Sensibilité', 'Exporter'].map(function (t, i) { return '<button type="button" class="tab" role="tab" id="tab-' + i + '" aria-controls="panel-' + i + '" aria-selected="' + (i === 0) + '" tabindex="' + (i === 0 ? 0 : -1) + '">' + t + '</button>'; }).join('') + '</div>' +
      '<div class="tabpanel print-keep" role="tabpanel" id="panel-0" aria-labelledby="tab-0"></div><div class="tabpanel print-keep" role="tabpanel" id="panel-1" aria-labelledby="tab-1" hidden></div><div class="tabpanel" role="tabpanel" id="panel-2" aria-labelledby="tab-2" hidden></div><div class="tabpanel" role="tabpanel" id="panel-3" aria-labelledby="tab-3" hidden></div><div class="tabpanel" role="tabpanel" id="panel-4" aria-labelledby="tab-4" hidden></div></div>' +
      '<p class="lab-disclaimer">Simulation pédagogique à partir de données fictives et d’hypothèses que vous choisissez. Elle ne constitue ni un conseil financier personnalisé, ni une offre, ni une garantie de résultat. Aucun compte bancaire n’est consulté.</p></div></div>';
    SITE.initTabs(simView.querySelector('[data-tabs]'));
    wireForm(); renderExplain(); renderExport(); compute();
    simView.querySelector('#tab-2').addEventListener('click', renderCompare);
    simView.querySelector('#tab-3').addEventListener('click', renderSensitivity);
  }

  function wireForm() {
    var form = simView.querySelector('#sim-form');
    form.addEventListener('submit', function (e) { e.preventDefault(); });
    form.addEventListener('input', function (e) {
      var t = e.target;
      if (t.matches('[data-range-for]')) { var n = form.querySelector('#' + t.getAttribute('data-range-for')); n.value = String(t.value).replace('.', ','); }
      else if (t.hasAttribute('data-num')) { var r = form.querySelector('[data-range-for="' + t.id + '"]'), v = parseFloat(String(t.value).replace(/\s/g, '').replace(',', '.')); if (r && isFinite(v)) { if (v > parseFloat(r.max)) r.max = v; if (v < parseFloat(r.min)) r.min = v; r.value = v; } }
      schedule();
    });
    form.addEventListener('change', schedule);
    form.addEventListener('click', function (e) {
      var add = e.target.closest('[data-add-row]'), del = e.target.closest('[data-del-row]');
      if (!add && !del) return;
      var fs = e.target.closest('[data-rows]'), key = fs.getAttribute('data-rows'), f = cur.def.inputs.filter(function (x) { return x.key === key; })[0];
      var p = readForm(form, cur.def);
      if (add) { var o = {}; f.columns.forEach(function (c) { o[c.key] = c.default; }); if (p[key].length >= (f.maxRows || 40)) { toast('Nombre maximal de lignes atteint.', 'err'); return; } p[key].push(o); }
      else p[key].splice(Number(del.getAttribute('data-del-row')), 1);
      var wrap = d.createElement('div'); wrap.innerHTML = rowsHTML(f, p[key]); fs.replaceWith(wrap.firstChild);
      var nfs = form.querySelector('[data-rows="' + key + '"]'), focusEl = add ? nfs.querySelectorAll('.row-edit')[p[key].length - 1] : null;
      if (focusEl) focusEl.querySelector('input,select').focus(); else nfs.querySelector('[data-add-row]').focus();
      schedule(0);
    });
    simView.querySelector('#sim-fav').addEventListener('click', function () { toggleFav(cur.def.id); var on = mem.favs.indexOf(cur.def.id) >= 0; this.setAttribute('aria-pressed', on); this.textContent = on ? '★ Favori' : '☆ Ajouter aux favoris'; });
    simView.querySelector('#sim-reset').addEventListener('click', function () { cur.sc.list[cur.sc.active].params = T.defaults(cur.def); persist(); renderSim(); toast('Paramètres réinitialisés pour « ' + cur.sc.list[cur.sc.active].name + ' ».'); });
    simView.querySelectorAll('[data-scen]').forEach(function (b) { b.addEventListener('click', function () { saveParams(); cur.sc.active = Number(b.getAttribute('data-scen')); persist(); renderSim(); }); });
    simView.querySelector('#scen-dup').addEventListener('click', function () { saveParams(); var s = cur.sc.list[cur.sc.active]; if (cur.sc.list.length >= 6) { toast('6 scénarios maximum par simulateur.', 'err'); return; } cur.sc.list.push({ name: 'Variante ' + cur.sc.list.length, params: JSON.parse(JSON.stringify(s.params)) }); cur.sc.active = cur.sc.list.length - 1; persist(); renderSim(); toast('Scénario dupliqué : modifiez la copie puis comparez.', 'ok'); });
    simView.querySelector('#scen-ren').addEventListener('click', function () { renameDialog(); });
    var del = simView.querySelector('#scen-del'); if (del) del.addEventListener('click', function () { var s = cur.sc.list[cur.sc.active]; cur.sc.list.splice(cur.sc.active, 1); cur.sc.active = 0; persist(); renderSim(); toast('Scénario « ' + s.name + ' » supprimé.'); });
  }
  function renameDialog() {
    var dlg = d.createElement('dialog'); dlg.className = 'modal';
    dlg.innerHTML = '<form method="dialog"><div class="modal-head"><h2>Renommer le scénario</h2></div><div class="modal-body"><div class="field"><label for="ren-input">Nom</label><input class="input" id="ren-input" maxlength="40" value="' + esc(cur.sc.list[cur.sc.active].name) + '"></div></div><div class="modal-foot"><button class="btn" value="cancel">Annuler</button><button class="btn btn-primary" value="ok">Enregistrer</button></div></form>';
    d.body.appendChild(dlg); dlg.showModal(); dlg.querySelector('input').select();
    dlg.addEventListener('close', function () { if (dlg.returnValue === 'ok') { var v = dlg.querySelector('input').value.trim().slice(0, 40); if (v) { saveParams(); cur.sc.list[cur.sc.active].name = v; persist(); renderSim(); } } dlg.remove(); });
  }
  function saveParams() { if (!cur) return; var form = simView.querySelector('#sim-form'); if (form) { cur.sc.list[cur.sc.active].params = T.validate(cur.def, readForm(form, cur.def)).params; } }
  function schedule(ms) { clearTimeout(cur.timer); cur.timer = setTimeout(compute, ms == null ? 140 : ms); }

  function compute() {
    var form = simView.querySelector('#sim-form'), raw = readForm(form, cur.def), res = T.run(cur.def.id, raw);
    cur.res = res;
    if (res.params) { cur.sc.list[cur.sc.active].params = res.params; persist(); }
    // erreurs de champs
    form.querySelectorAll('.error').forEach(function (e) { e.hidden = true; e.textContent = ''; });
    form.querySelectorAll('[aria-invalid]').forEach(function (e) { e.removeAttribute('aria-invalid'); });
    Object.keys(res.errors || {}).forEach(function (k) { var e = form.querySelector('#f_' + k + '-err'), inp = form.querySelector('#f_' + k); if (e) { e.textContent = res.errors[k]; e.hidden = false; } if (inp) inp.setAttribute('aria-invalid', 'true'); });
    var al = simView.querySelector('#sim-alerts'), ws = (res.warnings || []).slice();
    if (Object.keys(res.errors || {}).length) ws.unshift('Certaines valeurs ont été corrigées pour rester dans les limites autorisées (voir les champs signalés).');
    al.innerHTML = (res.error ? '<div class="callout callout-danger" role="alert"><p><strong>Calcul impossible.</strong> ' + esc(res.error) + '</p></div>' : '') + ws.map(function (w) { return '<div class="callout callout-warn" style="margin-bottom:10px"><p>' + esc(w) + '</p></div>'; }).join('');
    var sum = simView.querySelector('#sim-summary'), kp = simView.querySelector('#sim-kpis'), chs = simView.querySelector('#sim-charts');
    if (res.error) { sum.textContent = ''; kp.innerHTML = ''; chs.innerHTML = ''; simView.querySelector('#panel-0').innerHTML = ''; return; }
    sum.textContent = res.summary || '';
    kp.innerHTML = (res.kpis || []).map(function (k) { return '<div class="kpi ' + (k.tone || '') + '"><div class="kpi-label">' + esc(k.label) + '</div><div class="kpi-value">' + esc(fmtK(k)) + '</div>' + (k.hint ? '<div class="kpi-hint">' + esc(k.hint) + '</div>' : '') + '</div>'; }).join('');
    chs.innerHTML = '';
    (res.charts || []).forEach(function (c) { var box = d.createElement('div'); box.className = 'card card-flat chart-card'; chs.appendChild(box); CH.render(box, c); });
    renderTable(res);
    var steps = simView.querySelector('#sim-steps'); if (steps) steps.innerHTML = (res.steps && res.steps.length ? res.steps.map(function (s) { return '<li>' + esc(s) + '</li>'; }).join('') : '<li>Les étapes détaillées sont visibles dans le tableau de résultats.</li>');
    if (!simView.querySelector('#panel-2').hidden) renderCompare();
  }

  function renderTable(res) {
    var p = simView.querySelector('#panel-0'), t = res.table;
    if (!t) { p.innerHTML = '<p class="muted">Ce simulateur n’a pas de tableau détaillé : les indicateurs ci-dessus résument le résultat.</p>'; return; }
    var limit = 120, rows = t.rows, cut = rows.length > limit;
    function build(n) {
      return '<div class="table-wrap"><table class="table table-stack"><caption>' + esc(t.title || 'Détail') + ' — ' + rows.length + ' ligne(s)</caption><thead><tr>' + t.columns.map(function (c) { return '<th scope="col"' + (c.type !== 'text' ? ' class="n"' : '') + '>' + esc(c.label) + '</th>'; }).join('') + '</tr></thead><tbody>' +
        rows.slice(0, n).map(function (r) { return '<tr>' + t.columns.map(function (c) { var v = r[c.key], cls = c.type !== 'text' ? 'n' : ''; if (c.type === 'money' && v < 0) cls += ' neg'; return '<td class="' + cls + '" data-label="' + esc(c.label) + '">' + fmtCell(v, c.type) + '</td>'; }).join('') + '</tr>'; }).join('') + '</tbody></table></div>';
    }
    p.innerHTML = build(cut ? limit : rows.length) + (cut ? '<p><button type="button" class="btn btn-sm" id="tbl-all">Afficher les ' + rows.length + ' lignes</button></p>' : '');
    var b = p.querySelector('#tbl-all'); if (b) b.addEventListener('click', function () { p.innerHTML = build(rows.length); });
  }

  function renderExplain() {
    var def = cur.def, li = function (a) { return a && a.length ? '<ul>' + a.map(function (x) { return '<li>' + esc(x) + '</li>'; }).join('') + '</ul>' : '<p class="muted">—</p>'; };
    simView.querySelector('#panel-1').innerHTML = '<div class="prose"><h3>Objectif</h3><p>' + esc(def.goal) + '</p><h3>Paramètres et unités</h3><ul>' + def.inputs.map(function (f) { return '<li><strong>' + esc(f.label) + '</strong>' + (f.unit ? ' (' + esc(f.unit) + ')' : '') + (f.type === 'rows' ? ' — colonnes : ' + f.columns.map(function (c) { return esc(c.label); }).join(', ') : '') + (f.min != null && f.type !== 'rows' && f.type !== 'select' ? ' — de ' + T.fmtNum(f.min) + ' à ' + T.fmtNum(f.max) : '') + '</li>'; }).join('') + '</ul>' +
      '<h3>Hypothèses</h3>' + li(def.hypotheses) + '<h3>Formules principales</h3>' + (def.formulas && def.formulas.length ? '<ul>' + def.formulas.map(function (x) { return '<li><code>' + esc(x) + '</code></li>'; }).join('') + '</ul>' : '') +
      '<h3>Journal de calcul (scénario actif)</h3><ol id="sim-steps"></ol><h3>Règles d’arrondi</h3><p>Les montants sont calculés en centimes entiers. Chaque montant intermédiaire (intérêt d’une période, part d’un total…) est arrondi au centime le plus proche ; les répartitions utilisent la méthode du plus fort reste pour ne perdre aucun centime.</p>' +
      '<h3>Limites</h3>' + li(def.limits) + '<h3>Exemple</h3><p>' + esc(def.example || '—') + '</p></div>';
  }

  function renderCompare() {
    var p = simView.querySelector('#panel-2'), sc = cur.sc;
    if (sc.list.length < 2) { p.innerHTML = '<div class="empty"><p>Un seul scénario pour l’instant.</p><p><button type="button" class="btn btn-primary btn-sm" id="cmp-dup">Dupliquer le scénario actif</button></p><p class="small">Modifiez ensuite la copie : les différences s’afficheront ici.</p></div>'; p.querySelector('#cmp-dup').addEventListener('click', function () { simView.querySelector('#scen-dup').click(); setTimeout(function () { var t = simView.querySelector('#tab-2'); if (t) t.click(); }, 50); }); return; }
    saveParams();
    var runs = sc.list.map(function (s) { return { name: s.name, params: s.params, res: T.run(cur.def.id, s.params) }; }), base = runs[0].res;
    var kRows = (base.kpis || []).map(function (k, i) {
      return '<tr><th scope="row">' + esc(k.label) + '</th>' + runs.map(function (r, j) { var kk = (r.res.kpis || [])[i]; if (!kk) return '<td class="n">—</td>'; var delta = ''; if (j > 0 && typeof kk.value === 'number' && typeof k.value === 'number' && isFinite(kk.value) && isFinite(k.value) && kk.type !== 'text') { var dv = kk.value - k.value; if (dv !== 0) delta = '<br><span class="small ' + (dv > 0 ? 'pos' : 'neg') + '">' + (dv > 0 ? '+' : '−') + esc(fmtK({ type: kk.type, value: Math.abs(dv), digits: kk.digits })) + '</span>'; } return '<td class="n" data-label="' + esc(r.name) + '">' + esc(fmtK(kk)) + delta + '</td>'; }).join('') + '</tr>';
    }).join('');
    var diffs = []; cur.def.inputs.forEach(function (f) { var vals = runs.map(function (r) { return JSON.stringify(r.params[f.key]); }); if (vals.some(function (v) { return v !== vals[0]; })) diffs.push('<li><strong>' + esc(f.label) + '</strong> : ' + runs.map(function (r) { var v = r.params[f.key]; return esc(r.name) + ' = ' + (f.type === 'rows' ? v.length + ' ligne(s) (contenu différent)' : f.type === 'money' ? T.fmt(T.C(v)) : f.type === 'percent' ? T.fmtPct(v, 2) : f.type === 'select' ? esc((f.options.filter(function (o) { return String(o[0]) === String(v); })[0] || [v, v])[1]) : esc(v)); }).join(' · ') + '</li>'); });
    p.innerHTML = '<div class="table-wrap"><table class="table"><caption>Indicateurs par scénario (écart par rapport à « ' + esc(runs[0].name) + ' »)</caption><thead><tr><th scope="col">Indicateur</th>' + runs.map(function (r) { return '<th scope="col" class="n">' + esc(r.name) + '</th>'; }).join('') + '</tr></thead><tbody>' + kRows + '</tbody></table></div>' +
      '<h3 style="margin-top:20px;font-size:1.05rem">Paramètres modifiés</h3>' + (diffs.length ? '<ul>' + diffs.join('') + '</ul>' : '<p class="muted">Les scénarios ont exactement les mêmes paramètres : modifiez une variante pour voir les différences.</p>') + '<div id="cmp-chart" class="card card-flat chart-card" style="margin-top:16px"></div>';
    var c0 = (base.charts || []).filter(function (c) { return c.type === 'line' || c.type === 'bar' || c.type === 'stacked'; })[0];
    var box = p.querySelector('#cmp-chart');
    if (c0) { var idx = base.charts.indexOf(c0); var labels = c0.labels; CH.render(box, { type: 'line', title: 'Comparaison : ' + c0.title + ' (' + c0.series[0].name + ')', labels: labels, unit: c0.unit, series: runs.map(function (r, j) { var cc = (r.res.charts || [])[idx]; return { name: r.name, data: cc ? labels.map(function (l, i) { return cc.series[0].data[i]; }) : [], dashed: j > 0 && j % 2 === 0 }; }) }); }
    else box.remove();
  }

  function renderSensitivity() {
    var p = simView.querySelector('#panel-3'), def = cur.def, nums = def.inputs.filter(function (f) { return ['money', 'percent', 'int', 'number'].indexOf(f.type) >= 0; }), kpis = (cur.res && cur.res.kpis || []).map(function (k, i) { return [i, k]; }).filter(function (x) { return ['money', 'pct', 'num', 'months'].indexOf(x[1].type) >= 0; });
    if (!nums.length || !kpis.length) { p.innerHTML = '<p class="muted">Ce simulateur ne se prête pas à une analyse de sensibilité (pas de paramètre numérique simple).</p>'; return; }
    var opt = function (f) { return '<option value="' + f.key + '">' + esc(f.label) + '</option>'; };
    p.innerHTML = '<p>Faites varier un paramètre sur une plage et observez l’effet sur un résultat. Ajoutez un second paramètre pour obtenir une carte de résultats (calcul par lots).</p>' +
      '<div class="grid grid-3" style="align-items:end"><div class="field"><label for="sv-p">Paramètre à faire varier</label><select class="input" id="sv-p">' + nums.map(opt).join('') + '</select></div><div class="field"><label for="sv-min">De</label><input class="input" type="number" step="any" id="sv-min"></div><div class="field"><label for="sv-max">À</label><input class="input" type="number" step="any" id="sv-max"></div>' +
      '<div class="field"><label for="sv-k">Résultat observé</label><select class="input" id="sv-k">' + kpis.map(function (x) { return '<option value="' + x[0] + '">' + esc(x[1].label) + '</option>'; }).join('') + '</select></div><div class="field"><label for="sv-p2">Second paramètre (carte, facultatif)</label><select class="input" id="sv-p2"><option value="">— Aucun —</option>' + nums.map(opt).join('') + '</select></div><div><button type="button" class="btn btn-primary" id="sv-run">Lancer l’analyse</button></div></div><div id="sv-out" style="margin-top:18px" aria-live="polite"></div>';
    var ps = p.querySelector('#sv-p'), mn = p.querySelector('#sv-min'), mx = p.querySelector('#sv-max');
    function setRange() { var f = def.inputs.filter(function (x) { return x.key === ps.value; })[0], v = Number(cur.sc.list[cur.sc.active].params[f.key]) || 0, lo = v * 0.5, hi = v * 1.5; if (v === 0) { lo = f.min || 0; hi = Math.min(f.max, (f.min || 0) + 10); } if (f.min != null) lo = Math.max(f.min, lo); if (f.max != null) hi = Math.min(f.max, hi); if (f.type === 'int') { lo = Math.round(lo); hi = Math.round(hi); if (hi === lo) hi = lo + 1; } mn.value = Math.round(lo * 100) / 100; mx.value = Math.round(hi * 100) / 100; }
    ps.addEventListener('change', setRange); setRange();
    p.querySelector('#sv-run').addEventListener('click', function () {
      saveParams();
      var key = ps.value, f = def.inputs.filter(function (x) { return x.key === key; })[0], ki = Number(p.querySelector('#sv-k').value), lo = parseFloat(mn.value), hi = parseFloat(mx.value), out = p.querySelector('#sv-out'), key2 = p.querySelector('#sv-p2').value;
      if (!isFinite(lo) || !isFinite(hi) || lo >= hi) { out.innerHTML = '<div class="callout callout-danger" role="alert"><p>La plage est invalide : « De » doit être inférieur à « À ».</p></div>'; return; }
      var base = cur.sc.list[cur.sc.active].params, steps = 9, xs = [], ys = [], kl = cur.res.kpis[ki];
      for (var i = 0; i < steps; i++) { var v = lo + (hi - lo) * i / (steps - 1); if (f.type === 'int') v = Math.round(v); xs.push(v); var pp = JSON.parse(JSON.stringify(base)); pp[key] = v; var r = T.run(def.id, pp); ys.push(r.kpis && r.kpis[ki] ? r.kpis[ki].value : null); }
      var lab = xs.map(function (x) { return f.type === 'money' ? T.fmt0(T.C(x)) : f.type === 'percent' ? T.fmtPct(x, 2) : T.fmtNum(x); });
      var unit = kl.type === 'money' ? 'money' : kl.type === 'pct' ? 'pct' : 'num';
      out.innerHTML = '<div class="card card-flat chart-card" id="sv-chart"></div>';
      CH.render(out.querySelector('#sv-chart'), { type: 'line', title: kl.label + ' selon « ' + f.label + ' »', labels: lab, unit: unit, series: [{ name: kl.label, data: ys }] });
      if (key2 && key2 !== key) {
        var f2 = def.inputs.filter(function (x) { return x.key === key2; })[0], v2 = Number(base[key2]) || 0, lo2 = v2 === 0 ? (f2.min || 0) : Math.max(f2.min == null ? -Infinity : f2.min, v2 * .5), hi2 = v2 === 0 ? Math.min(f2.max, (f2.min || 0) + 10) : Math.min(f2.max == null ? Infinity : f2.max, v2 * 1.5), xs1 = [], xs2 = [], grid = [], all = [];
        for (var a = 0; a < 5; a++) { var va = lo + (hi - lo) * a / 4; if (f.type === 'int') va = Math.round(va); xs1.push(va); }
        for (var b = 0; b < 5; b++) { var vb = lo2 + (hi2 - lo2) * b / 4; if (f2.type === 'int') vb = Math.round(vb); xs2.push(vb); }
        xs2.forEach(function (vb) { var row = []; xs1.forEach(function (va) { var pp = JSON.parse(JSON.stringify(base)); pp[key] = va; pp[key2] = vb; var r = T.run(def.id, pp), val = r.kpis && r.kpis[ki] ? r.kpis[ki].value : null; row.push(val); if (typeof val === 'number' && isFinite(val)) all.push(val); }); grid.push(row); });
        var mnv = Math.min.apply(null, all), mxv = Math.max.apply(null, all), fl = function (ff, x) { return ff.type === 'money' ? T.fmt0(T.C(x)) : ff.type === 'percent' ? T.fmtPct(x, 2) : T.fmtNum(x); };
        out.insertAdjacentHTML('beforeend', '<div class="table-wrap" style="margin-top:16px"><table class="heat table"><caption>Carte de résultats : ' + esc(kl.label) + ' (lignes : ' + esc(f2.label) + ', colonnes : ' + esc(f.label) + ')</caption><thead><tr><th scope="col">' + esc(f2.label) + ' \\ ' + esc(f.label) + '</th>' + xs1.map(function (x) { return '<th scope="col">' + fl(f, x) + '</th>'; }).join('') + '</tr></thead><tbody>' +
          grid.map(function (row, i) { return '<tr><th scope="row">' + fl(f2, xs2[i]) + '</th>' + row.map(function (v) { var k = typeof v === 'number' && isFinite(v) && mxv > mnv ? Math.min(4, Math.floor((v - mnv) / (mxv - mnv) * 4.999)) : 2; return '<td class="h' + k + '">' + esc(fmtK({ type: kl.type, value: v, digits: kl.digits })) + '</td>'; }).join('') + '</tr>'; }).join('') + '</tbody></table></div><p class="small muted">Couleurs : du plus bas (rouge pâle) au plus haut (vert). Les valeurs sont écrites dans chaque case.</p>');
      }
    });
  }

  function renderExport() {
    var p = simView.querySelector('#panel-4');
    p.innerHTML = '<p>Les fichiers sont créés <strong>dans votre navigateur</strong> : rien n’est envoyé sur un serveur.</p><div class="row">' +
      '<button type="button" class="btn btn-sm" id="ex-csv">Tableau (CSV)</button><button type="button" class="btn btn-sm" id="ex-kcsv">Indicateurs (CSV)</button><button type="button" class="btn btn-sm" id="ex-json">Scénarios et résultats (JSON)</button><button type="button" class="btn btn-sm" id="ex-print">Imprimer ou enregistrer en PDF</button><button type="button" class="btn btn-sm" id="ex-link">Copier un lien de partage</button></div>' +
      '<div class="field" style="margin-top:16px;max-width:420px"><label for="ex-import">Importer des scénarios (fichier JSON exporté depuis ce laboratoire)</label><input class="input" type="file" id="ex-import" accept="application/json,.json"></div>' +
      '<p class="small muted">Le PDF passe par la fenêtre d’impression de votre navigateur (choisissez « Enregistrer au format PDF »). Le lien de partage contient uniquement les paramètres du scénario actif, dans l’adresse : partagez-le seulement s’il ne contient pas d’informations personnelles.</p>';
    var stamp = function () { return T.todayISO(); }, name = function (ext) { return 'kalix-' + cur.def.id + '-' + stamp() + '.' + ext; };
    p.querySelector('#ex-csv').addEventListener('click', function () { var t = cur.res && cur.res.table; if (!t) { toast('Pas de tableau pour ce simulateur.', 'err'); return; } var lines = ['# ' + cur.def.name + ' — scénario « ' + cur.sc.list[cur.sc.active].name + ' » — ' + stamp() + ' — simulation pédagogique, données fictives', t.columns.map(function (c) { return csvCell(c.label); }).join(';')]; t.rows.forEach(function (r) { lines.push(t.columns.map(function (c) { var v = r[c.key]; return csvCell(c.type === 'money' ? centsCsv(v) : c.type === 'pct' || c.type === 'num' ? String(Math.round(v * 100) / 100).replace('.', ',') : v); }).join(';')); }); download(name('csv'), 'text/csv', '﻿' + lines.join('\r\n')); toast('Fichier CSV créé.', 'ok'); });
    p.querySelector('#ex-kcsv').addEventListener('click', function () { var lines = ['Indicateur;Valeur;Unité']; (cur.res.kpis || []).forEach(function (k) { lines.push(csvCell(k.label) + ';' + csvCell(k.type === 'money' ? centsCsv(k.value) : k.type === 'text' ? k.value : fmtK(k)) + ';' + (k.type === 'money' ? 'EUR' : '')); }); download(name('csv'), 'text/csv', '﻿' + lines.join('\r\n')); toast('Fichier CSV créé.', 'ok'); });
    p.querySelector('#ex-json').addEventListener('click', function () { saveParams(); var data = { format: 'kalix-lab-v1', simulateur: cur.def.id, nom: cur.def.name, genere: new Date().toISOString(), avertissement: 'Simulation pédagogique à partir de données fictives. Montants des résultats en centimes.', hypotheses: cur.def.hypotheses, scenarios: cur.sc.list.map(function (s) { var r = T.run(cur.def.id, s.params); return { nom: s.name, parametres: s.params, resultats: (r.kpis || []).map(function (k) { return { indicateur: k.label, valeur: k.value, type: k.type }; }) }; }) }; download(name('json'), 'application/json', JSON.stringify(data, null, 2)); toast('Fichier JSON créé.', 'ok'); });
    p.querySelector('#ex-print').addEventListener('click', function () { window.print(); });
    p.querySelector('#ex-link').addEventListener('click', function () { saveParams(); var url = location.href.split('#')[0] + '#/' + cur.def.id + '?p=' + b64e(cur.sc.list[cur.sc.active].params); var done = function () { toast('Lien copié dans le presse-papiers.', 'ok'); }; if (navigator.clipboard && navigator.clipboard.writeText) navigator.clipboard.writeText(url).then(done, function () { prompt('Copiez ce lien :', url); }); else prompt('Copiez ce lien :', url); });
    p.querySelector('#ex-import').addEventListener('change', function (e) {
      var file = e.target.files[0]; if (!file) return; if (file.size > 500000) { toast('Fichier trop volumineux.', 'err'); return; }
      var rd = new FileReader(); rd.onload = function () { try { var data = JSON.parse(rd.result); if (data.format !== 'kalix-lab-v1' || data.simulateur !== cur.def.id || !Array.isArray(data.scenarios)) throw new Error('format'); var added = 0; data.scenarios.slice(0, 6).forEach(function (s) { if (cur.sc.list.length >= 6) return; cur.sc.list.push({ name: String(s.nom || 'Importé').slice(0, 40), params: T.validate(cur.def, s.parametres || {}).params }); added++; }); persist(); renderSim(); toast(added + ' scénario(s) importé(s).', 'ok'); } catch (err) { toast('Fichier non reconnu : il doit provenir de l’export JSON de ce même simulateur.', 'err'); } };
      rd.readAsText(file);
    });
  }

  /* ------------------------------------------------ Routage par ancre (#/id) */
  function route() {
    var h = location.hash || '';
    var m = h.match(/^#\/([a-z0-9-]+)(?:\?p=([A-Za-z0-9_-]+))?$/);
    if (m && m[1]) { var shared = null; if (m[2]) { try { shared = b64d(m[2]); } catch (e) { toast('Le lien de partage est illisible : paramètres par défaut utilisés.', 'err'); } history.replaceState(null, '', '#/' + m[1]); } open(m[1], shared); }
    else showCatalog();
  }
  window.addEventListener('hashchange', function () { saveParams(); route(); });
  var qs = new URLSearchParams(location.search); if (qs.get('cat')) { catSel.value = qs.get('cat'); }
  route();
  window.KALIX_LAB = { open: open, route: route };
})();

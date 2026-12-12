/* Raccourcis de déclaration des champs des simulateurs (partagés par les catalogues). */
(function (G) {
  'use strict';
  var T = G.KALIX;
  function base(type, key, label, def, o) { var f = { type: type, key: key, label: label, default: def }; o = o || {}; for (var k in o) f[k] = o[k]; return f; }
  T.h = {
    /** Montant en euros (stocké en euros dans les paramètres, converti en centimes dans les calculs). */
    M: function (key, label, def, o) { return base('money', key, label, def, Object.assign({ unit: '€', min: 0, max: 100000000, step: 10 }, o)); },
    /** Montant pouvant être négatif. */
    MS: function (key, label, def, o) { return base('money', key, label, def, Object.assign({ unit: '€', min: -100000000, max: 100000000, step: 10 }, o)); },
    P: function (key, label, def, o) { return base('percent', key, label, def, Object.assign({ unit: '%', min: 0, max: 100, step: 0.1 }, o)); },
    PS: function (key, label, def, o) { return base('percent', key, label, def, Object.assign({ unit: '%', min: -50, max: 100, step: 0.1 }, o)); },
    I: function (key, label, def, unit, min, max, o) { return base('int', key, label, def, Object.assign({ unit: unit || '', min: min == null ? 0 : min, max: max == null ? 1000 : max, step: 1 }, o)); },
    N: function (key, label, def, unit, min, max, step, o) { return base('number', key, label, def, Object.assign({ unit: unit || '', min: min == null ? 0 : min, max: max == null ? 1e9 : max, step: step || 1 }, o)); },
    S: function (key, label, options, def, o) { return base('select', key, label, def, Object.assign({ options: options }, o)); },
    B: function (key, label, def, o) { return base('bool', key, label, !!def, o); },
    D: function (key, label, def, o) { return base('date', key, label, def || 'today', o); },
    R: function (key, label, columns, def, o) { return base('rows', key, label, def, Object.assign({ columns: columns, maxRows: 40 }, o)); },
    /* Colonnes de lignes */
    ct: function (key, label, def) { return { key: key, label: label, type: 'text', default: def || '' }; },
    cm: function (key, label, def, o) { return Object.assign({ key: key, label: label, type: 'money', default: def || 0, min: 0, max: 100000000 }, o || {}); },
    cms: function (key, label, def) { return { key: key, label: label, type: 'money', default: def || 0, min: -100000000, max: 100000000 }; },
    cp: function (key, label, def, o) { return Object.assign({ key: key, label: label, type: 'percent', default: def || 0, min: -50, max: 100 }, o || {}); },
    cn: function (key, label, def, min, max) { return { key: key, label: label, type: 'number', default: def || 0, min: min == null ? 0 : min, max: max == null ? 1e9 : max }; },
    cs: function (key, label, options, def) { return { key: key, label: label, type: 'select', options: options, default: def }; },
    cb: function (key, label, def) { return { key: key, label: label, type: 'bool', default: !!def }; },
    /* Indicateurs */
    km: function (label, cents, o) { return Object.assign({ label: label, value: cents, type: 'money' }, o || {}); },
    kp: function (label, pct, o) { return Object.assign({ label: label, value: pct, type: 'pct' }, o || {}); },
    kn: function (label, n, o) { return Object.assign({ label: label, value: n, type: 'num' }, o || {}); },
    kt: function (label, text, o) { return Object.assign({ label: label, value: text, type: 'text' }, o || {}); },
    kmo: function (label, months, o) { return Object.assign({ label: label, value: months, type: 'months' }, o || {}); },
    tone: function (c) { return c > 0 ? 'pos' : (c < 0 ? 'neg' : ''); },
    /* Colonnes de tableau */
    col: function (key, label, type) { return { key: key, label: label, type: type || 'text' }; }
  };
})(typeof window !== 'undefined' ? window : globalThis);

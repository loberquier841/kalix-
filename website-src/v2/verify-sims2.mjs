import vm from 'node:vm'; import fs from 'node:fs'; import path from 'node:path';
const D = path.join(process.env.SITE_DIR ? path.resolve(process.env.SITE_DIR) : path.resolve(path.dirname(new URL(import.meta.url).pathname), '../../website'), 'assets/js/sim');
const ctx = vm.createContext({ console, Intl, Math, Date, Object, Array, JSON, Number, String, isFinite, parseFloat, parseInt, Error }); ctx.globalThis = ctx;
for (const f of ['engine','helpers','cat-budget','cat-epargne-credit','cat-vie','cat-avance','cat-pro']) vm.runInContext(fs.readFileSync(path.join(D, f + '.js'), 'utf8'), ctx);
const T = ctx.KALIX;
const show = (id, over = {}) => { const s = T.get(id); const r = T.run(id, Object.assign(T.defaults(s), over)); console.log('\n## ' + id, JSON.stringify(over)); (r.kpis || []).forEach(k => console.log('  ', k.label, '=', k.type === 'money' ? (k.value / 100).toFixed(2) : k.value)); if (r.error) console.log('  ERREUR', r.error); return r; };
show('credit'); show('interets-composes'); show('objectif-epargne'); show('versement-unique'); show('inflation'); show('impot-progressif'); show('fonds-urgence'); show('budget-mensuel'); show('reste-a-vivre'); show('remboursement-dettes');
show('credit-immo-complet'); show('monte-carlo-objectif'); show('monte-carlo-objectif', { anChoc: 5 });
show('retraite-capital'); show('independance-financiere'); show('retraite-capital', { ageRetraite: 30 }); show('independance-financiere', { versement: 0 });

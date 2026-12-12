// KALIX — vérification automatique des simulateurs : exécution par défaut, valeurs limites, recoupement des formules clés.
import vm from 'node:vm'; import fs from 'node:fs'; import path from 'node:path';
const D = path.join(process.env.SITE_DIR ? path.resolve(process.env.SITE_DIR) : path.resolve(path.dirname(new URL(import.meta.url).pathname), '../../website'), 'assets/js/sim');
const ctx = vm.createContext({ console, Intl, Math, Date, Object, Array, JSON, Number, String, isFinite, parseFloat, parseInt, Error });
ctx.globalThis = ctx; ctx.window = undefined;
for (const f of ['engine','helpers','cat-budget','cat-epargne-credit','cat-vie','cat-avance','cat-pro']) vm.runInContext(fs.readFileSync(path.join(D, f + '.js'), 'utf8'), ctx, { filename: f });
const T = ctx.KALIX; const sims = T.list; const issues = [];
const bad = (id, msg) => issues.push(id + ' : ' + msg);
function scan(id, ctxName, r) {
  if (r.error) return bad(id, `[${ctxName}] ${r.error}`);
  const nf = T.checkFinite(r); if (nf.length) bad(id, `[${ctxName}] non fini : ${nf.slice(0,3).join(', ')}`);
  if (!r.kpis || !r.kpis.length) bad(id, `[${ctxName}] aucun indicateur`);
}
let runs = 0;
for (const s of sims) {
  const base = T.defaults(s);
  scan(s.id, 'défaut', T.run(s.id, base)); runs++;
  if (!s.formulas || !s.formulas.length) bad(s.id, 'formules non documentées');
  if (!s.hypotheses || !s.hypotheses.length) bad(s.id, 'hypothèses non documentées');
  for (const f of s.inputs) {
    if (!['money','percent','int','number'].includes(f.type)) continue;
    for (const [lbl, v] of [['min', f.min], ['max', f.max], ['zéro', 0]]) {
      if (v == null || (lbl === 'zéro' && (f.min > 0 || f.max < 0))) continue;
      const p = Object.assign({}, base, { [f.key]: v }); const r = T.run(s.id, p); runs++;
      if (r.error) bad(s.id, `${f.key}=${lbl}(${v}) → ${r.error}`);
      else if (r.warnings && r.warnings.some(w => /pas calculables/.test(w))) bad(s.id, `${f.key}=${lbl}(${v}) → valeurs non calculables`);
    }
  }
}
console.log(`${sims.length} simulateurs, ${runs} exécutions.`);
// ---- Recoupement indépendant des formules du moteur
const close = (a, b, tol, label) => { if (Math.abs(a - b) > tol) bad('MOTEUR', `${label} : obtenu ${a}, attendu ${b}`); };
function chk(name, fn) { try { fn(); } catch (e) { bad('MOTEUR', name + ' : exception ' + e.message); } }
chk('payment', () => { const P = 200000, r = 0.04/12, n = 240; const exp = P*r/(1-Math.pow(1+r,-n)); const got = T.payment(T.C(P), r, n); close(got/100, exp, 0.01, 'mensualité 200 000 € 4 % 20 ans'); });
console.log(issues.length ? 'PROBLÈMES (' + issues.length + ') :\n' + issues.slice(0, 60).join('\n') : 'Aucun problème détecté.');

/* ============================================================================
   KALIX — traduction par segments, appliquée au HTML final.

   Principe : le site est généré en français, puis chaque segment de texte
   (un paragraphe, un titre, un libellé…) est remplacé par sa traduction si le
   dictionnaire de la langue la connaît ; sinon le français est conservé.

   • Un segment = texte contigu, balises « en ligne » comprises (a, strong, em,
     code…). Les balises en ligne qui portent des attributs sont remplacées par
     des repères numérotés <a1>…</a1> : la traduction les reprend dans le
     même format, les attributs d'origine (href, class…) sont remis ensuite.
   • Les attributs alt, aria-label, title, placeholder, data-label et les
     méta description / og:* sont traduits de la même manière.
   • La date de mise à jour est remplacée par {date} dans les clés.
   ========================================================================== */

const INLINE = new Set(['a', 'strong', 'em', 'b', 'i', 'code', 'kbd', 'abbr', 'mark', 'sup', 'sub', 'br', 'small', 'u', 'q', 'cite']);
const TOKEN = /<!--[\s\S]*?-->|<![dD][oO][cC][tT][yY][pP][eE][^>]*>|<(script|style)\b[\s\S]*?<\/\1\s*>|<svg\b[\s\S]*?<\/svg\s*>|<\/?[a-zA-Z][^>]*>|[^<]+|</g;
const ATTR = /(\s(?:alt|aria-label|title|placeholder|data-label)=")([^"]*)(")/g;
const HAS_TEXT = /\p{L}/u;

const tagName = (raw) => (raw.match(/^<\/?([a-zA-Z][a-zA-Z0-9-]*)/) || [])[1]?.toLowerCase();

function tokenize(html) {
  const out = [];
  for (const m of html.matchAll(TOKEN)) {
    const raw = m[0];
    let t;
    if (raw.startsWith('<!') || /^<(script|style|svg)\b/i.test(raw)) t = { k: 'other', raw };
    else if (raw.startsWith('</')) t = { k: 'close', raw, name: tagName(raw) };
    else if (raw.startsWith('<') && raw.length > 1 && /^<[a-zA-Z]/.test(raw)) t = { k: /\/>$/.test(raw) || tagName(raw) === 'br' ? 'void' : 'open', raw, name: tagName(raw) };
    else t = { k: 'text', raw };
    if ((t.k === 'open' || t.k === 'close' || t.k === 'void') && !INLINE.has(t.name)) t.k = 'other';
    out.push(t);
  }
  return out;
}

/** Associe ouvrantes/fermantes en ligne ; celles qui traversent une frontière deviennent frontières. */
function pair(tokens) {
  const stack = [];
  const invalidate = (idx) => { tokens[idx].k = 'other'; };
  tokens.forEach((t, i) => {
    if (t.k === 'open') stack.push(i);
    else if (t.k === 'close') {
      const top = stack[stack.length - 1];
      if (top !== undefined && tokens[top].name === t.name) { stack.pop(); tokens[top].match = i; t.match = top; }
      else invalidate(i);
    } else if (t.k === 'other') { stack.splice(0).forEach(invalidate); }
  });
  stack.splice(0).forEach(invalidate);
}

export function translateAttrs(raw, lookup) {
  let r = raw.replace(ATTR, (m, a, v, c) => {
    if (!HAS_TEXT.test(v)) return m;
    const tr = lookup(v.replace(/\s+/g, ' ').trim());
    return tr == null ? m : a + tr + c;
  });
  if (/^<meta\b/i.test(r) && /(name="description"|property="og:(title|description|image:alt)")/.test(r)) {
    r = r.replace(/(\scontent=")([^"]*)(")/, (m, a, v, c) => { const tr = lookup(v.replace(/\s+/g, ' ').trim()); return tr == null ? m : a + tr + c; });
  }
  return r;
}

/**
 * @param {string} html
 * @param {(key:string)=>string|null|undefined} lookup  renvoie la traduction (ou null)
 * @param {{date?:string, onKey?:(k:string)=>void}} opts
 */
export function translateHtml(html, lookup, opts = {}) {
  const tokens = tokenize(html);
  pair(tokens);
  const L = (key) => { opts.onKey?.(key); return lookup(key); };
  const dateKey = (s) => (opts.date ? s.split(opts.date).join('{date}') : s);
  const dateBack = (s) => (opts.date ? s.split('{date}').join(opts.date) : s);

  const emitRun = (run) => {
    // 1) retirer les enveloppes complètes (un seul <a>…</a> qui entoure tout)
    let pre = '';
    let post = '';
    let r = run.slice();
    while (r.length && r[0].k === 'text' && !r[0].raw.trim()) pre += r.shift().raw;
    while (r.length && r[r.length - 1].k === 'text' && !r[r.length - 1].raw.trim()) post = r.pop().raw + post;
    // 0) plusieurs éléments voisins sans texte entre eux (ex. deux boutons) : un segment chacun
    {
      const groups = [];
      let loose = false;
      for (let n = 0; n < r.length; n++) {
        const t = r[n];
        if (t.k === 'open') { const e = r.findIndex((x) => x.idx === t.match); if (e < 0) { loose = true; break; } groups.push([n, e]); n = e; }
        else if (t.k === 'text' && !t.raw.trim()) continue;
        else { loose = true; break; }
      }
      if (!loose && groups.length > 1) {
        let res = pre;
        let last = 0;
        for (const [a, b] of groups) { res += r.slice(last, a).map((x) => x.raw).join('') + emitRun(r.slice(a, b + 1)); last = b + 1; }
        return res + r.slice(last).map((x) => x.raw).join('') + post;
      }
    }

    while (r.length >= 2 && r[0].k === 'open' && r[0].match === r[r.length - 1].idx) {
      pre += translateAttrs(r[0].raw, (k) => L(k));
      post = r[r.length - 1].raw + post;
      r = r.slice(1, -1);
      while (r.length && r[0].k === 'text' && !r[0].raw.trim()) pre += r.shift().raw;
      while (r.length && r[r.length - 1].k === 'text' && !r[r.length - 1].raw.trim()) post = r.pop().raw + post;
    }
    const text = r.filter((t) => t.k === 'text').map((t) => t.raw).join('');
    if (!HAS_TEXT.test(text.replace(/&[#a-zA-Z0-9]+;/g, ''))) return pre + r.map((t) => t.raw).join('') + post;

    // 2) clé normalisée avec repères pour les balises à attributs
    const idxOf = new Map();
    const counters = {};
    const originals = {};
    let key = '';
    r.forEach((t, n) => {
      if (t.k === 'text') key += t.raw;
      else if (t.k === 'open' || t.k === 'void') {
        if (/^<[a-zA-Z0-9]+\s/.test(t.raw) && t.k === 'open') {
          counters[t.name] = (counters[t.name] || 0) + 1;
          const id = `${t.name}${counters[t.name]}`;
          idxOf.set(t.idx, id); originals[id] = t.raw;
          key += `<${id}>`;
        } else key += t.name === 'br' ? '<br>' : t.raw.toLowerCase().replace(/\s+/g, ' ');
      } else if (t.k === 'close') {
        const id = idxOf.get(t.match);
        key += id ? `</${id}>` : t.raw.toLowerCase();
      }
    });
    const lead = key.match(/^\s*/)[0];
    const trail = key.match(/\s*$/)[0];
    const core = dateKey(key.trim().replace(/\s+/g, ' '));
    const tr = L(core);
    if (tr == null) return pre + r.map((t) => t.raw).join('') + post;
    let res = dateBack(tr);
    res = res.replace(/<\/?([a-z]+[0-9]+)>/g, (m, id) => {
      if (m.startsWith('</')) return `</${id.replace(/[0-9]+$/, '')}>`;
      return translateAttrs(originals[id] ?? m, (k) => L(k));
    });
    return pre + (lead ? ' ' : '') + res + (trail ? ' ' : '') + post;
  };

  tokens.forEach((t, i) => { t.idx = i; });
  let out = '';
  let run = [];
  const flush = () => { if (run.length) { out += emitRun(run); run = []; } };
  for (const t of tokens) {
    if (t.k === 'text' || t.k === 'open' || t.k === 'close' || t.k === 'void') run.push(t);
    else { flush(); out += t.k === 'other' && /^<[a-zA-Z]/.test(t.raw) && !/^<(script|style|svg)\b/i.test(t.raw) ? translateAttrs(t.raw, (k) => L(k)) : t.raw; }
  }
  flush();
  return out;
}

/** Contrôle qu'une traduction reprend les mêmes repères que la clé française. */
export function placeholdersOf(s) {
  return (s.match(/<\/?[a-z]+[0-9]*>|\{date\}/g) || []).map((x) => x.toLowerCase()).sort().join('|');
}

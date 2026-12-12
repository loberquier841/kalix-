// KALIX — chaîne complète : générateur (build.mjs → dist) puis surcouche v2 → ../website (dossier à publier sur Cloudflare Pages).
// Usage : node build-all.mjs        (SITE_URL=https://… node build-all.mjs pour canonical + sitemap)
import { execFileSync } from 'node:child_process'; import fs from 'node:fs'; import path from 'node:path';
const here = path.dirname(new URL(import.meta.url).pathname), out = path.resolve(here, '../website');
const run = (f, env = {}) => execFileSync('node', [f], { cwd: here, stdio: 'inherit', env: { ...process.env, ...env } });
run('build.mjs');
fs.cpSync(path.join(here, 'dist'), out, { recursive: true });            // copie sans rien supprimer
fs.cpSync(path.join(here, 'v2/assets'), path.join(out, 'assets'), { recursive: true });
fs.copyFileSync(path.join(here, 'v2/favicon.svg'), path.join(out, 'favicon.svg'));
run('v2/build-v2.mjs', { SITE_DIR: out });
run('v2/verify-sims.mjs', { SITE_DIR: out });
console.log('✔ Site prêt dans', out);

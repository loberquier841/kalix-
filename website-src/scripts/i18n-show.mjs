// Affiche les segments du catalogue : node scripts/i18n-show.mjs <début> <fin>
import { readFileSync } from 'node:fs';
const c = JSON.parse(readFileSync(new URL('../src/i18n/catalog.json', import.meta.url), 'utf8'));
const [a, b] = [Number(process.argv[2] || 0), Number(process.argv[3] || 50)];
for (let i = a; i < Math.min(b, c.length); i++) console.log(`${i}|${c[i].fr}`);

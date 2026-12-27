/* KALIX Web — Worker : sert l'application (ressources statiques), pose les entêtes de sécurité et expose /api/* (comptes + synchro chiffrée de bout en bout,
   voir api.js). Le serveur ne voit que des blobs chiffrés côté client. Sans base D1 liée, /api répond 503 : l'app reste utilisable en mode local. */
import { cleanup } from './cleanup.js';
import { handleApi } from './api.js';
const CSP = [
  "default-src 'self'",
  "script-src 'self' 'wasm-unsafe-eval'",
  "style-src 'self' 'unsafe-inline'",
  "img-src 'self' data: blob:",
  "font-src 'self' data:",
  "connect-src 'self' data: blob: https://search.openfoodfacts.org https://prices.openfoodfacts.org https://api.frankfurter.dev https://api.coingecko.com https://data.geopf.fr",
  "worker-src 'self' blob:",
  "manifest-src 'self'",
  "object-src 'none'",
  "base-uri 'self'",
  "form-action 'none'",
  "frame-ancestors 'none'"
].join('; ');

export default {
  async scheduled(event, env, ctx) { ctx.waitUntil(cleanup(env)); },
  async fetch(request, env) {
    const p0 = new URL(request.url).pathname;
    if (p0.startsWith('/api/')) { const r = await handleApi(request, env); const h = new Headers(r.headers); h.set('X-Content-Type-Options', 'nosniff'); h.set('Referrer-Policy', 'no-referrer'); return new Response(r.body, { status: r.status, headers: h }); }
    if (request.method !== 'GET' && request.method !== 'HEAD') return new Response('Méthode non autorisée', { status: 405 });
    const res = await env.ASSETS.fetch(request);
    const h = new Headers(res.headers);
    h.set('Content-Security-Policy', CSP);
    h.set('X-Content-Type-Options', 'nosniff');
    h.set('X-Frame-Options', 'DENY');
    h.set('Referrer-Policy', 'no-referrer');
    h.set('Permissions-Policy', 'camera=(), microphone=(), geolocation=(), payment=()');
    h.set('Cross-Origin-Opener-Policy', 'same-origin');
    const path = new URL(request.url).pathname;
    h.set('Cache-Control', path.startsWith('/canvaskit/') ? 'public, max-age=86400' : 'public, max-age=0, must-revalidate');
    return new Response(res.body, { status: res.status, statusText: res.statusText, headers: h });
  }
};

/* KALIX — application installable : service worker (hors ligne) + bouton « Installer » quand le navigateur le permet. */
(function () {
  'use strict';
  var d = document, w = window, lang = (d.documentElement.lang || 'fr').slice(0, 2);
  var root = (d.querySelector('link[rel="manifest"]') || {}).href ? new URL('.', d.querySelector('link[rel="manifest"]').href).pathname : '/';
  if ('serviceWorker' in navigator && (location.protocol === 'https:' || location.hostname === 'localhost')) {
    w.addEventListener('load', function () { navigator.serviceWorker.register(root + 'sw.js', { scope: root }).catch(function () {}); });
  }
  var T = { fr: 'Installer l’application', en: 'Install the app', de: 'App installieren', nl: 'App installeren', es: 'Instalar la aplicación', pt: 'Instalar a aplicação', it: 'Installa l’app' }[lang] || 'Install';
  var ev = null;
  w.addEventListener('beforeinstallprompt', function (e) {
    e.preventDefault(); ev = e;
    var host = d.querySelector('.header-actions, .site-header .container, header'); if (!host || d.getElementById('pwa-install')) return;
    var b = d.createElement('button'); b.type = 'button'; b.id = 'pwa-install'; b.className = 'icon-btn pwa-install'; b.setAttribute('aria-label', T); b.title = T;
    b.innerHTML = '<svg viewBox="0 0 24 24" width="20" height="20" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true"><path d="M12 3v12M7 10l5 5 5-5M5 21h14"/></svg>';
    var th = d.querySelector('[data-theme-toggle], .theme-toggle, button[aria-label*="hème"], button[aria-label*="esign"]');
    if (th && th.parentNode) th.parentNode.insertBefore(b, th); else host.appendChild(b);
    b.addEventListener('click', function () { if (!ev) return; ev.prompt(); ev.userChoice.finally(function () { ev = null; b.remove(); }); });
  });
  w.addEventListener('appinstalled', function () { var b = d.getElementById('pwa-install'); if (b) b.remove(); });
})();

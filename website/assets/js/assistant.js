/* KALIX — assistant FAQ : bulle flottante (ou widget intégré à la page FAQ) qui répond en cherchant
   localement dans tout le contenu du site (FAQ + sections des pages Découvrir, Fonctionnalités, IA KALIX,
   Banque KALIX, Confidentialité et sécurité, Compatibilité, Aide, Tutoriels, Téléchargements).
   Ce n'est PAS une IA : une recherche par mots-clés dans assets/faq-index.json, généré depuis les
   pages déjà traduites. Aucune requête réseau externe, aucun tracker, rien n'est envoyé nulle part. */
(function () {
  'use strict';
  var d = document, w = window, root = d.documentElement;
  var lang = (root.lang || 'fr').slice(0, 2);
  var base = d.body.getAttribute('data-root') || '';
  var reduce = (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches) || d.body.classList.contains('motion-off');

  var L = {
    fr: ['Assistant KALIX', 'Recherche locale dans tout le site — pas d’IA, rien n’est envoyé.', 'Posez une question sur KALIX…', 'Bonjour ! Posez une question, je cherche la réponse sur le site.', 'Voir sur la page', 'Je n’ai pas trouvé de réponse proche. Essayez d’autres mots, ou consultez le ', 'centre d’aide', 'Envoyer', 'Fermer', 'Pas sûr, mais voici ce qui s’en rapproche le plus :'],
    en: ['KALIX assistant', 'Local search across the whole site — no AI, nothing is sent anywhere.', 'Ask a question about KALIX…', 'Hi! Ask a question and I’ll look for the answer on the site.', 'See on the page', 'No close match found. Try other words, or check the ', 'help centre', 'Send', 'Close', 'Not sure, but here’s the closest match:'],
    de: ['KALIX-Assistent', 'Lokale Suche auf der ganzen Website — keine KI, nichts wird gesendet.', 'Stellen Sie eine Frage zu KALIX…', 'Hallo! Stellen Sie eine Frage, ich suche die Antwort auf der Website.', 'Auf der Seite ansehen', 'Keine passende Antwort gefunden. Versuchen Sie andere Wörter oder besuchen Sie das ', 'Hilfezentrum', 'Senden', 'Schließen', 'Nicht sicher, aber das kommt am nächsten:'],
    nl: ['KALIX-assistent', 'Lokaal zoeken op de hele site — geen AI, er wordt niets verzonden.', 'Stel een vraag over KALIX…', 'Hallo! Stel een vraag, ik zoek het antwoord op de site.', 'Bekijk op de pagina', 'Geen goede match gevonden. Probeer andere woorden, of bezoek het ', 'helpcentrum', 'Verzenden', 'Sluiten', 'Niet zeker, maar dit komt het dichtst in de buurt:'],
    es: ['Asistente KALIX', 'Búsqueda local en todo el sitio — sin IA, no se envía nada.', 'Haz una pregunta sobre KALIX…', '¡Hola! Haz una pregunta y busco la respuesta en el sitio.', 'Ver en la página', 'No encontré una respuesta parecida. Prueba otras palabras, o visita el ', 'centro de ayuda', 'Enviar', 'Cerrar', 'No estoy seguro, pero esto es lo más parecido:'],
    pt: ['Assistente KALIX', 'Pesquisa local em todo o site — sem IA, nada é enviado.', 'Faça uma pergunta sobre o KALIX…', 'Olá! Faça uma pergunta e procuro a resposta no site.', 'Ver na página', 'Não encontrei uma resposta próxima. Tente outras palavras, ou visite a ', 'central de ajuda', 'Enviar', 'Fechar', 'Não tenho a certeza, mas é o que mais se aproxima:'],
    it: ['Assistente KALIX', 'Ricerca locale in tutto il sito — niente IA, nulla viene inviato.', 'Fai una domanda su KALIX…', 'Ciao! Fai una domanda, cerco la risposta nel sito.', 'Vedi nella pagina', 'Nessuna risposta simile trovata. Prova altre parole, oppure visita il ', 'centro assistenza', 'Invia', 'Chiudi', 'Non sono sicuro, ma questo è ciò che si avvicina di più:'],
    pl: ['Asystent KALIX', 'Lokalne wyszukiwanie w całej witrynie — bez SI, nic nie jest wysyłane.', 'Zadaj pytanie o KALIX…', 'Cześć! Zadaj pytanie, szukam odpowiedzi na stronie.', 'Zobacz na stronie', 'Nie znalazłem bliskiej odpowiedzi. Spróbuj innych słów lub odwiedź ', 'centrum pomocy', 'Wyślij', 'Zamknij', 'Niepewne, ale oto najbliższe dopasowanie:'],
    ru: ['Помощник KALIX', 'Локальный поиск по всему сайту — без ИИ, ничего не отправляется.', 'Задайте вопрос о KALIX…', 'Здравствуйте! Задайте вопрос, я поищу ответ на сайте.', 'Посмотреть на странице', 'Точного ответа не найдено. Попробуйте другие слова или посетите ', 'центр помощи', 'Отправить', 'Закрыть', 'Не уверен, но вот что ближе всего:']
  };
  var T = L[lang] || L.fr;
  var ICON = '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M4 5h16v11H7l-3 3V5z"/><circle cx="9" cy="10.2" r="1" fill="currentColor" stroke="none"/><circle cx="12" cy="10.2" r="1" fill="currentColor" stroke="none"/><circle cx="15" cy="10.2" r="1" fill="currentColor" stroke="none"/></svg>';
  var ICON_X = '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M6 6l12 12M18 6 6 18"/></svg>';

  var inlineHost = d.querySelector('[data-kx-ask-inline]');
  var fab;
  if (!inlineHost) {
    fab = d.createElement('button');
    fab.type = 'button'; fab.className = 'kx-ask-fab'; fab.setAttribute('aria-label', T[0]); fab.setAttribute('aria-haspopup', 'dialog'); fab.innerHTML = ICON;
    d.body.appendChild(fab);
  }

  var panel, log, input, lastFocus, faqData = null;
  function norm(s) { return String(s || '').toLowerCase().normalize('NFD').replace(/[̀-ͯ]/g, ''); }
  // Table de synonymes courants (pas une vraie IA : juste des mots que les visiteurs tapent
  // souvent à la place du mot utilisé sur le site). Élargit les mots de la question avant la recherche.
  var SYN = {
    fr: { argent: ['finances', 'budget'], fric: ['argent', 'finances'], payant: ['prix', 'tarif', 'gratuit'], prix: ['tarif', 'payant', 'gratuit'], gratuit: ['prix', 'payant'], coute: ['prix', 'tarif', 'gratuit'], combien: ['prix', 'tarif'], tel: ['telephone', 'mobile', 'smartphone'], portable: ['telephone', 'mobile'], pub: ['publicite'], securise: ['securite', 'confidentialite'], secu: ['securite'], crypte: ['chiffre', 'chiffrement'], crypter: ['chiffrer', 'chiffrement'], pirate: ['securite', 'confidentialite'], vol: ['securite', 'perte'], perdu: ['perte', 'sauvegarde'], marche: ['fonctionne', 'fonctionnement'], bug: ['probleme', 'erreur'], plante: ['probleme', 'erreur'], payer: ['prix', 'tarif'], compatible: ['compatibilite'], banque: ['bancaire', 'bancaires'], identifiant: ['identifiants', 'mot de passe'], motdepasse: ['identifiant', 'mot de passe'], offline: ['hors ligne', 'connexion'], internet: ['connexion', 'hors ligne'], exporter: ['export'], importer: ['import'], telecharger: ['telechargement'], inscription: ['compte', 'creer un compte'], compte: ['comptes'], vieprivee: ['confidentialite', 'donnees'], iphone: ['ios', 'apple'], android: ['telephone', 'mobile'], ordi: ['ordinateur'], ia: ['intelligence artificielle'] },
    en: { money: ['finances', 'budget'], paid: ['price', 'pricing'], price: ['pricing', 'paid', 'free'], phone: ['mobile', 'smartphone'], secure: ['security', 'privacy'], hacked: ['security', 'privacy'], crash: ['problem', 'error'], bug: ['problem', 'error'], bank: ['banking'], login: ['password', 'credentials'], password: ['login', 'credentials'], offline: ['connection'], internet: ['connection', 'offline'], export: ['download'], import: ['upload'], download: ['export'], signup: ['account', 'create account'], account: ['accounts'], privacy: ['data', 'security'], iphone: ['ios', 'apple'], ai: ['artificial intelligence'] },
    de: { geld: ['finanzen', 'budget'], preis: ['kosten', 'bezahlt'], telefon: ['mobil', 'smartphone'], sicher: ['sicherheit', 'datenschutz'], fehler: ['problem'] },
    nl: { geld: ['financien', 'budget'], prijs: ['kosten', 'betaald'], telefoon: ['mobiel', 'smartphone'], veilig: ['beveiliging', 'privacy'], fout: ['probleem'] },
    es: { dinero: ['finanzas', 'presupuesto'], precio: ['coste', 'pagado'], telefono: ['movil', 'smartphone'], seguro: ['seguridad', 'privacidad'], error: ['problema'] },
    pt: { dinheiro: ['financas', 'orcamento'], preco: ['custo', 'pago'], telefone: ['movel', 'smartphone'], seguro: ['seguranca', 'privacidade'], erro: ['problema'] },
    it: { soldi: ['finanze', 'budget'], prezzo: ['costo', 'pagato'], telefono: ['mobile', 'smartphone'], sicuro: ['sicurezza', 'privacy'], errore: ['problema'] },
    pl: { pieniadze: ['finanse', 'budzet'], cena: ['koszt', 'platny'], telefon: ['komorka', 'smartfon'], bezpieczny: ['bezpieczenstwo', 'prywatnosc'], blad: ['problem'] },
    ru: { деньги: ['финансы', 'бюджет'], цена: ['стоимость', 'платно'], телефон: ['мобильный', 'смартфон'], безопасно: ['безопасность', 'конфиденциальность'], ошибка: ['проблема'] }
  };
  function expand(toks) {
    var table = SYN[lang] || {}, out = toks.slice();
    for (var i = 0; i < toks.length; i++) { var alt = table[toks[i]]; if (alt) out = out.concat(alt); }
    return out;
  }
  // Politesse et mots de remplissage : sans contenu propre, ils font parfois « matcher » une
  // page au hasard (un mot comme « beaucoup » apparaît dans des réponses sans rapport).
  // Retirés avant la recherche pour qu'une phrase purement polie reçoive la réponse honnête
  // « pas de réponse trouvée » plutôt qu'un résultat confiant mais faux.
  var STOP = {
    fr: ['bonjour', 'bonsoir', 'salut', 'merci', 'beaucoup', 'svp', 'stp', 'please', 'voila', 'voilà', 'bien', 'cava', 'ca va', 'ça va', 'ok', 'okay', 'coucou', 'hello', 'hey',
      'est', 'ce', 'ces', 'ceci', 'cela', 'que', 'qui', 'quoi', 'quel', 'quelle', 'quels', 'quelles', 'quelque', 'quelques', 'mes', 'mon', 'ma', 'ton', 'ta', 'tes', 'son', 'sa', 'ses', 'son', 'leur', 'leurs', 'notre', 'nos', 'votre', 'vos',
      'sont', 'suis', 'es', 'sommes', 'etes', 'ete', 'etre', 'avoir', 'ont', 'ai', 'as', 'avons', 'avez', 'fait', 'faire',
      'dans', 'pour', 'avec', 'sans', 'sur', 'sous', 'vers', 'chez', 'entre', 'par', 'donc', 'alors', 'tout', 'tous', 'toute', 'toutes', 'plus', 'moins', 'part', 'peut', 'peu', 'uns', 'une', 'des', 'les', 'aux'],
    en: ['hello', 'hi', 'hey', 'thanks', 'thank', 'please', 'ok', 'okay', 'bye',
      'the', 'and', 'for', 'are', 'you', 'your', 'with', 'this', 'that', 'these', 'those', 'does', 'did', 'has', 'have', 'been', 'what', 'who', 'which', 'some', 'any', 'can', 'will', 'from', 'into', 'about'],
    de: ['hallo', 'guten', 'tag', 'morgen', 'abend', 'danke', 'bitte', 'tschuss', 'ok', 'okay', 'servus', 'moin',
      'ist', 'sind', 'bin', 'bist', 'seid', 'sein', 'war', 'waren', 'haben', 'hat', 'habe', 'hast', 'habt',
      'der', 'die', 'das', 'den', 'dem', 'des', 'ein', 'eine', 'einen', 'einem', 'einer', 'und', 'oder', 'aber',
      'fur', 'mit', 'von', 'zu', 'auf', 'aus', 'bei', 'nach', 'uber', 'unter', 'vor', 'wie', 'was', 'wer', 'wo', 'wann', 'warum',
      'welche', 'welcher', 'welches', 'mein', 'meine', 'dein', 'deine', 'sein', 'seine', 'ihr', 'ihre', 'unser', 'unsere', 'euer', 'eure'],
    nl: ['hallo', 'hoi', 'goedemorgen', 'goedemiddag', 'goedenavond', 'dank', 'dankje', 'dankjewel', 'alsjeblieft', 'oke', 'ok',
      'de', 'het', 'een', 'en', 'of', 'maar', 'voor', 'met', 'van', 'naar', 'op', 'uit', 'bij', 'over', 'onder', 'is', 'zijn', 'ben', 'bent', 'was', 'waren',
      'wat', 'wie', 'welke', 'waarom', 'wanneer', 'waar', 'mijn', 'jouw', 'haar', 'ons', 'onze', 'jullie', 'hun'],
    es: ['hola', 'buenos', 'buenas', 'dias', 'tardes', 'noches', 'gracias', 'por', 'favor', 'vale', 'ok', 'okay',
      'el', 'la', 'los', 'las', 'un', 'una', 'unos', 'unas', 'y', 'o', 'pero', 'para', 'con', 'sin', 'sobre', 'bajo',
      'es', 'son', 'soy', 'eres', 'estoy', 'esta', 'estan', 'que', 'quien', 'cual', 'donde', 'cuando', 'porque',
      'mi', 'tu', 'su', 'nuestro', 'nuestra', 'vuestro', 'vuestra'],
    pt: ['ola', 'oi', 'bom', 'boa', 'dia', 'tarde', 'noite', 'obrigado', 'obrigada', 'por', 'favor', 'ok', 'okay',
      'o', 'a', 'os', 'as', 'um', 'uma', 'uns', 'umas', 'e', 'ou', 'mas', 'para', 'com', 'sem', 'sobre', 'sob',
      'sao', 'sou', 'es', 'estou', 'esta', 'estao', 'que', 'quem', 'qual', 'onde', 'quando', 'porque',
      'meu', 'minha', 'teu', 'tua', 'seu', 'sua', 'nosso', 'nossa', 'vosso', 'vossa'],
    it: ['ciao', 'buongiorno', 'buonasera', 'buonanotte', 'grazie', 'per', 'favore', 'ok', 'okay', 'bene',
      'il', 'lo', 'la', 'i', 'gli', 'le', 'un', 'uno', 'una', 'e', 'o', 'ma', 'con', 'senza', 'su', 'sotto',
      'sono', 'sei', 'siamo', 'siete', 'era', 'erano', 'che', 'chi', 'quale', 'dove', 'quando', 'perche',
      'mio', 'mia', 'tuo', 'tua', 'suo', 'sua', 'nostro', 'nostra', 'vostro', 'vostra'],
    pl: ['czesc', 'dzien', 'dobry', 'wieczor', 'dziekuje', 'bardzo', 'prosze', 'ok', 'okej',
      'i', 'oraz', 'ale', 'w', 'na', 'z', 'do', 'dla', 'o', 'pod', 'nad', 'przez', 'bez', 'jest', 'sa', 'jestem', 'jestes', 'bylo', 'byly',
      'co', 'kto', 'ktory', 'ktora', 'ktore', 'gdzie', 'kiedy', 'dlaczego', 'moj', 'moja', 'twoj', 'twoja', 'jego', 'jej', 'nasz', 'nasza', 'wasz', 'wasza'],
    ru: ['привет', 'здравствуйте', 'добрый', 'день', 'вечер', 'спасибо', 'большое', 'пожалуйста', 'ок', 'окей',
      'и', 'а', 'но', 'или', 'в', 'на', 'с', 'для', 'по', 'от', 'до', 'из', 'это', 'есть', 'быть', 'был', 'была', 'были',
      'что', 'кто', 'который', 'которая', 'которое', 'где', 'когда', 'почему', 'мой', 'моя', 'твой', 'твоя', 'его', 'её', 'наш', 'ваш']
  };
  function dropStop(toks) {
    var sw = STOP[lang] || STOP.fr, out = [];
    for (var i = 0; i < toks.length; i++) { if (sw.indexOf(toks[i]) === -1) out.push(toks[i]); }
    return out;
  }
  // Racine approximative d'un mot (pas de vraie analyse linguistique) : permet de retrouver
  // « sauvegarder » à partir de « sauvegarde », « comptes » à partir de « compte », etc.
  function stem(t) { return t.length >= 6 ? t.slice(0, Math.max(5, t.length - 3)) : t; }
  // Poids inspiré d'IDF : un mot rare dans l'index (ex. « serveur », « chiffrement ») compte plus
  // qu'un mot courant, même s'il n'apparaît que dans la réponse et pas dans la question elle-même.
  function weights(toks) {
    var w = {};
    for (var i = 0; i < toks.length; i++) {
      var t = toks[i]; if (t.length < 3 || w[t] != null) continue;
      var df = 0;
      for (var j = 0; j < faqData.length; j++) { var it = faqData[j]; if (norm(it.q).indexOf(t) > -1 || norm(it.a).indexOf(t) > -1) df++; }
      w[t] = Math.max(0.6, Math.log((faqData.length + 1) / (df + 1)));
    }
    return w;
  }
  function score(item, toks, w) {
    var q = norm(item.q), a = norm(item.a), s = 0;
    for (var i = 0; i < toks.length; i++) {
      var t = toks[i]; if (t.length < 3) continue;
      var wt = w[t] || 1;
      if (q.indexOf(t) > -1) { s += (q.indexOf(t) === 0 ? 10 : 6) * wt; continue; }
      if (a.indexOf(t) > -1) { s += 3 * wt; continue; }
      var st = stem(t);
      if (st !== t) {
        if (q.indexOf(st) > -1) s += 4 * wt;
        else if (a.indexOf(st) > -1) s += 1.5 * wt;
      }
    }
    return s;
  }
  function load(cb) {
    if (faqData) return cb();
    fetch(base + 'assets/faq-index.json', { credentials: 'omit' }).then(function (r) { return r.json(); })
      .then(function (all) { faqData = all.filter(function (x) { return x.l === lang; }); if (!faqData.length) faqData = all.filter(function (x) { return x.l === 'fr'; }); cb(); })
      .catch(function () { faqData = []; cb(); });
  }
  function addMsg(html, who) {
    var li = d.createElement('div'); li.className = 'kx-ask-msg kx-ask-' + who; li.innerHTML = html; log.appendChild(li);
    log.scrollTop = log.scrollHeight; return li;
  }
  function escHtml(s) { return String(s).replace(/&/g,'&amp;').replace(/</g,'&lt;').replace(/>/g,'&gt;'); }
  function ask(qText) {
    addMsg('<p>' + escHtml(qText) + '</p>', 'user');
    load(function () {
      var toks = expand(dropStop(norm(qText).split(/[^\p{L}\p{N}]+/u).filter(Boolean)));
      var w = weights(toks);
      var best = null, bestScore = 0;
      for (var i = 0; i < faqData.length; i++) { var s = score(faqData[i], toks, w); if (s > bestScore) { bestScore = s; best = faqData[i]; } }
      if (best && bestScore >= 6) {
        addMsg('<p><strong>' + escHtml(best.q) + '</strong></p><p>' + escHtml(best.a) + '</p><p><a href="' + base + best.u + '#' + best.id + '">' + T[4] + ' →</a></p>', 'bot');
      } else if (best && bestScore > 0) {
        addMsg('<p class="muted small">' + T[9] + '</p><p><strong>' + escHtml(best.q) + '</strong></p><p>' + escHtml(best.a) + '</p><p><a href="' + base + best.u + '#' + best.id + '">' + T[4] + ' →</a></p>', 'bot');
      } else {
        addMsg('<p>' + T[5] + '<a href="' + base + 'aide.html">' + T[6] + '</a>.</p>', 'bot');
      }
    });
  }
  function wireForm(container) {
    log = container.querySelector('.kx-ask-log'); input = container.querySelector('.kx-ask-input');
    addMsg('<p>' + T[3] + '</p>', 'bot');
    container.querySelector('.kx-ask-form').addEventListener('submit', function (e) { e.preventDefault(); var v = input.value.trim(); if (!v) return; input.value = ''; ask(v); });
  }
  function buildInline() {
    inlineHost.className += ' kx-ask-inline';
    inlineHost.innerHTML = '<div class="kx-ask-head"><div><strong>' + T[0] + '</strong><span class="kx-ask-sub">' + T[1] + '</span></div></div>' +
      '<div class="kx-ask-log" aria-live="polite"></div>' +
      '<form class="kx-ask-form"><input class="kx-ask-input" type="text" autocomplete="off" placeholder="' + T[2] + '" aria-label="' + T[2] + '"><button type="submit" class="btn btn-primary btn-sm">' + T[7] + '</button></form>';
    wireForm(inlineHost);
  }
  function build() {
    panel = d.createElement('div'); panel.className = 'kx-ask-panel'; panel.hidden = true;
    panel.innerHTML = '<div class="kx-ask-box" role="dialog" aria-modal="true" aria-label="' + T[0] + '">' +
      '<div class="kx-ask-head"><div><strong>' + T[0] + '</strong><span class="kx-ask-sub">' + T[1] + '</span></div><button type="button" class="icon-btn" data-ask-close aria-label="' + T[8] + '">' + ICON_X + '</button></div>' +
      '<div class="kx-ask-log" aria-live="polite"></div>' +
      '<form class="kx-ask-form"><input class="kx-ask-input" type="text" autocomplete="off" placeholder="' + T[2] + '" aria-label="' + T[2] + '"><button type="submit" class="btn btn-primary btn-sm">' + T[7] + '</button></form></div>';
    d.body.appendChild(panel);
    wireForm(panel);
    panel.addEventListener('click', function (e) { if (e.target === panel || e.target.closest('[data-ask-close]')) close(); });
    panel.addEventListener('keydown', function (e) {
      if (e.key === 'Escape') close();
      else if (e.key === 'Tab') { var f = panel.querySelectorAll('input,button,a'); if (!f.length) return; var first = f[0], last = f[f.length - 1]; if (e.shiftKey && d.activeElement === first) { e.preventDefault(); last.focus(); } else if (!e.shiftKey && d.activeElement === last) { e.preventDefault(); first.focus(); } }
    });
  }
  function open_() { if (!panel) build(); lastFocus = d.activeElement; panel.hidden = false; fab.classList.add('is-open'); requestAnimationFrame(function () { input.focus(); }); }
  function close() { if (!panel) return; panel.hidden = true; fab.classList.remove('is-open'); if (lastFocus && lastFocus.focus) lastFocus.focus(); }
  if (inlineHost) { buildInline(); } else { fab.addEventListener('click', function () { if (panel && !panel.hidden) close(); else open_(); }); }
})();

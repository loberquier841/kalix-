/* KALIX — assistant FAQ : bulle flottante (ou widget intégré à la page FAQ) qui répond en cherchant
   localement dans tout le contenu du site (FAQ + sections des pages Découvrir, Fonctionnalités, IA KALIX,
   Banque KALIX, Confidentialité et sécurité, Compatibilité, Aide, Tutoriels, Téléchargements).
   Par défaut : une recherche par mots-clés dans assets/faq-index.json (généré depuis les pages déjà
   traduites) — aucune requête réseau externe, aucun tracker, rien n'est envoyé nulle part. Option
   (DEC-038, jamais activée automatiquement) : un petit modèle d'IA (WebLLM) tourne entièrement dans
   le navigateur si le visiteur l'active explicitement ; ses réponses restent ancrées dans ce même
   contenu, jamais inventées. Voir docs/DECISIONS.md (DEC-038). */
(function () {
  'use strict';
  var d = document, w = window, root = d.documentElement;
  var lang = (root.lang || 'fr').slice(0, 2);
  var base = d.body.getAttribute('data-root') || '';
  var reduce = (w.matchMedia && w.matchMedia('(prefers-reduced-motion: reduce)').matches) || d.body.classList.contains('motion-off');

  var L = {
    fr: ['Assistant KALIX', 'Recherche locale dans tout le site. Rien n’est envoyé ; une IA optionnelle peut être activée ci-dessous.', 'Posez une question sur KALIX…', 'Bonjour ! Posez une question, je cherche la réponse sur le site.', 'Voir sur la page', 'Je n’ai pas trouvé de réponse proche. Essayez d’autres mots, ou consultez le ', 'centre d’aide', 'Envoyer', 'Fermer', 'Pas sûr, mais voici ce qui s’en rapproche le plus :', 'Autre possibilité :',
      '✨ Essayer la recherche intelligente (bêta)', 'Télécharge un modèle d’IA plus complet dans votre navigateur (environ 1,9 Go, une seule fois). Rien de ce que vous tapez n’est envoyé à un serveur : tout tourne sur votre appareil.', 'Téléchargement du modèle…', 'Recherche intelligente activée.', 'Le modèle n’a pas pu être chargé (navigateur non compatible ou connexion interrompue) — recherche classique utilisée.', 'IA (bêta) — vérifiez les informations importantes', 'Télécharge un petit modèle d’IA (mode lent : votre navigateur ne supporte pas l’accélération graphique). Une réponse peut prendre jusqu’à une minute et solliciter votre appareil pendant ce temps. Rien de ce que vous tapez n’est envoyé à un serveur.'],
    en: ['KALIX assistant', 'Local search across the whole site. Nothing is sent anywhere; an optional AI can be enabled below.', 'Ask a question about KALIX…', 'Hi! Ask a question and I’ll look for the answer on the site.', 'See on the page', 'No close match found. Try other words, or check the ', 'help centre', 'Send', 'Close', 'Not sure, but here’s the closest match:', 'Another possibility:',
      '✨ Try smart search (beta)', 'Downloads a more capable AI model into your browser (about 1.9 GB, once only). Nothing you type is sent to a server: it all runs on your device.', 'Downloading model…', 'Smart search enabled.', 'The model could not be loaded (unsupported browser or connection interrupted) — classic search used instead.', 'AI (beta) — check important details', 'Downloads a small AI model (slow mode: your browser does not support graphics acceleration). A reply can take up to a minute and will use your device heavily during that time. Nothing you type is sent to a server.'],
    de: ['KALIX-Assistent', 'Lokale Suche auf der ganzen Website. Nichts wird gesendet; eine optionale KI kann unten aktiviert werden.', 'Stellen Sie eine Frage zu KALIX…', 'Hallo! Stellen Sie eine Frage, ich suche die Antwort auf der Website.', 'Auf der Seite ansehen', 'Keine passende Antwort gefunden. Versuchen Sie andere Wörter oder besuchen Sie das ', 'Hilfezentrum', 'Senden', 'Schließen', 'Nicht sicher, aber das kommt am nächsten:', 'Eine andere Möglichkeit:',
      '✨ Intelligente Suche testen (Beta)', 'Lädt ein leistungsfähigeres KI-Modell in Ihren Browser (ca. 1,9 GB, einmalig). Nichts, was Sie eingeben, wird an einen Server gesendet: alles läuft auf Ihrem Gerät.', 'Modell wird heruntergeladen…', 'Intelligente Suche aktiviert.', 'Das Modell konnte nicht geladen werden (Browser nicht unterstützt oder Verbindung unterbrochen) — klassische Suche wird verwendet.', 'KI (Beta) — wichtige Angaben prüfen', 'Lädt ein kleines KI-Modell (langsamer Modus: Ihr Browser unterstützt keine Grafikbeschleunigung). Eine Antwort kann bis zu einer Minute dauern und Ihr Gerät währenddessen stark belasten. Nichts, was Sie eingeben, wird an einen Server gesendet.'],
    nl: ['KALIX-assistent', 'Lokaal zoeken op de hele site. Er wordt niets verzonden; een optionele AI kan hieronder worden ingeschakeld.', 'Stel een vraag over KALIX…', 'Hallo! Stel een vraag, ik zoek het antwoord op de site.', 'Bekijk op de pagina', 'Geen goede match gevonden. Probeer andere woorden, of bezoek het ', 'helpcentrum', 'Verzenden', 'Sluiten', 'Niet zeker, maar dit komt het dichtst in de buurt:', 'Een andere mogelijkheid:',
      '✨ Slim zoeken proberen (bèta)', 'Downloadt een krachtiger AI-model in uw browser (ca. 1,9 GB, eenmalig). Niets van wat u typt wordt naar een server gestuurd: alles draait op uw apparaat.', 'Model wordt gedownload…', 'Slim zoeken ingeschakeld.', 'Het model kon niet worden geladen (browser niet ondersteund of verbinding onderbroken) — klassiek zoeken gebruikt.', 'AI (bèta) — controleer belangrijke informatie', 'Downloadt een klein AI-model (trage modus: uw browser ondersteunt geen grafische versnelling). Een antwoord kan tot een minuut duren en belast uw apparaat zwaar. Niets van wat u typt wordt naar een server gestuurd.'],
    es: ['Asistente KALIX', 'Búsqueda local en todo el sitio. No se envía nada; se puede activar una IA opcional más abajo.', 'Haz una pregunta sobre KALIX…', '¡Hola! Haz una pregunta y busco la respuesta en el sitio.', 'Ver en la página', 'No encontré una respuesta parecida. Prueba otras palabras, o visita el ', 'centro de ayuda', 'Enviar', 'Cerrar', 'No estoy seguro, pero esto es lo más parecido:', 'Otra posibilidad:',
      '✨ Probar búsqueda inteligente (beta)', 'Descarga un modelo de IA más completo en su navegador (unos 1,9 GB, una sola vez). Nada de lo que escriba se envía a un servidor: todo funciona en su dispositivo.', 'Descargando el modelo…', 'Búsqueda inteligente activada.', 'No se pudo cargar el modelo (navegador no compatible o conexión interrumpida) — se usa la búsqueda clásica.', 'IA (beta) — verifique la información importante', 'Descarga un pequeño modelo de IA (modo lento: su navegador no admite la aceleración gráfica). Una respuesta puede tardar hasta un minuto y exigir mucho a su dispositivo. Nada de lo que escriba se envía a un servidor.'],
    pt: ['Assistente KALIX', 'Pesquisa local em todo o site. Nada é enviado; uma IA opcional pode ser ativada abaixo.', 'Faça uma pergunta sobre o KALIX…', 'Olá! Faça uma pergunta e procuro a resposta no site.', 'Ver na página', 'Não encontrei uma resposta próxima. Tente outras palavras, ou visite a ', 'central de ajuda', 'Enviar', 'Fechar', 'Não tenho a certeza, mas é o que mais se aproxima:', 'Outra possibilidade:',
      '✨ Experimentar pesquisa inteligente (beta)', 'Transfere um modelo de IA mais completo para o seu navegador (cerca de 1,9 GB, uma única vez). Nada do que escrever é enviado a um servidor: tudo corre no seu aparelho.', 'A transferir o modelo…', 'Pesquisa inteligente ativada.', 'Não foi possível carregar o modelo (navegador não compatível ou ligação interrompida) — pesquisa clássica utilizada.', 'IA (beta) — verifique as informações importantes', 'Transfere um pequeno modelo de IA (modo lento: o seu navegador não suporta aceleração gráfica). Uma resposta pode demorar até um minuto e sobrecarregar o seu aparelho. Nada do que escrever é enviado a um servidor.'],
    it: ['Assistente KALIX', 'Ricerca locale in tutto il sito. Nulla viene inviato; è possibile attivare un’IA opzionale qui sotto.', 'Fai una domanda su KALIX…', 'Ciao! Fai una domanda, cerco la risposta nel sito.', 'Vedi nella pagina', 'Nessuna risposta simile trovata. Prova altre parole, oppure visita il ', 'centro assistenza', 'Invia', 'Chiudi', 'Non sono sicuro, ma questo è ciò che si avvicina di più:', 'Un’altra possibilità:',
      '✨ Prova la ricerca intelligente (beta)', 'Scarica un modello di IA più completo nel tuo browser (circa 1,9 GB, una sola volta). Nulla di ciò che scrivi viene inviato a un server: funziona tutto sul tuo dispositivo.', 'Download del modello…', 'Ricerca intelligente attivata.', 'Il modello non è stato caricato (browser non supportato o connessione interrotta) — ricerca classica utilizzata.', 'IA (beta) — verifica le informazioni importanti', 'Scarica un piccolo modello di IA (modalità lenta: il tuo browser non supporta l’accelerazione grafica). Una risposta può richiedere fino a un minuto e mettere sotto sforzo il tuo dispositivo. Nulla di ciò che scrivi viene inviato a un server.'],
    pl: ['Asystent KALIX', 'Lokalne wyszukiwanie w całej witrynie. Nic nie jest wysyłane; poniżej można włączyć opcjonalną SI.', 'Zadaj pytanie o KALIX…', 'Cześć! Zadaj pytanie, szukam odpowiedzi na stronie.', 'Zobacz na stronie', 'Nie znalazłem bliskiej odpowiedzi. Spróbuj innych słów lub odwiedź ', 'centrum pomocy', 'Wyślij', 'Zamknij', 'Niepewne, ale oto najbliższe dopasowanie:', 'Inna możliwość:',
      '✨ Wypróbuj inteligentne wyszukiwanie (beta)', 'Pobiera bardziej zaawansowany model SI do przeglądarki (ok. 1,9 GB, jednorazowo). Nic, co wpiszesz, nie jest wysyłane na serwer: wszystko działa na Twoim urządzeniu.', 'Pobieranie modelu…', 'Inteligentne wyszukiwanie włączone.', 'Nie udało się wczytać modelu (przeglądarka nieobsługiwana lub przerwane połączenie) — użyto klasycznego wyszukiwania.', 'SI (beta) — sprawdź ważne informacje', 'Pobiera mały model SI (tryb wolny: Twoja przeglądarka nie obsługuje akceleracji graficznej). Odpowiedź może zająć do minuty i mocno obciążyć Twoje urządzenie. Nic, co wpiszesz, nie jest wysyłane na serwer.'],
    ru: ['Помощник KALIX', 'Локальный поиск по всему сайту. Ничего не отправляется; ниже можно включить дополнительный ИИ.', 'Задайте вопрос о KALIX…', 'Здравствуйте! Задайте вопрос, я поищу ответ на сайте.', 'Посмотреть на странице', 'Точного ответа не найдено. Попробуйте другие слова или посетите ', 'центр помощи', 'Отправить', 'Закрыть', 'Не уверен, но вот что ближе всего:', 'Другой вариант:',
      '✨ Попробовать умный поиск (бета)', 'Загружает более мощную модель ИИ в ваш браузер (около 1,9 ГБ, один раз). Ничего из того, что вы вводите, не отправляется на сервер: всё работает на вашем устройстве.', 'Загрузка модели…', 'Умный поиск включён.', 'Не удалось загрузить модель (браузер не поддерживается или соединение прервано) — используется классический поиск.', 'ИИ (бета) — проверяйте важные сведения', 'Загружает небольшую модель ИИ (медленный режим: ваш браузер не поддерживает графическое ускорение). Ответ может занять до минуты и сильно нагрузить устройство. Ничего из того, что вы вводите, не отправляется на сервер.']
  };
  var T = L[lang] || L.fr;
  var ICON = '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M4 5h16v11H7l-3 3V5z"/><circle cx="9" cy="10.2" r="1" fill="currentColor" stroke="none"/><circle cx="12" cy="10.2" r="1" fill="currentColor" stroke="none"/><circle cx="15" cy="10.2" r="1" fill="currentColor" stroke="none"/></svg>';
  var ICON_X = '<svg viewBox="0 0 24 24" aria-hidden="true" focusable="false"><path d="M6 6l12 12M18 6 6 18"/></svg>';

  /* ---------- Recherche intelligente (bêta) : un petit modèle d'IA, optionnel, téléchargé et
     exécuté entièrement dans le navigateur (WebLLM) — jamais chargé automatiquement, seulement si
     le visiteur clique explicitement, et jamais si son navigateur ne supporte pas WebGPU. Ce que le
     modèle lit vient uniquement du contenu déjà public du site (recherche par mots-clés ci-dessus) :
     il n'invente pas de réponse hors de ce contexte, et rien de ce que le visiteur tape n'est envoyé
     à un serveur — seul le fichier du modèle (public, générique) est téléchargé depuis un CDN. */
  // Modèle plus gros choisi avec Loïs le 2026-12-16 (par téléphone) après avoir constaté que
  // SmolLM2-360M répondait parfois en anglais malgré la consigne de langue : Llama-3.2-3B-Instruct
  // suit mieux les consignes et supporte officiellement le français, l'allemand, l'italien,
  // l'espagnol et le portugais. Reste 100 % local/privé, mais le téléchargement est bien plus
  // lourd (≈ 1,9 Go au lieu de 230 Mo) — compromis accepté explicitement.
  var AI_MODEL = 'Llama-3.2-3B-Instruct-q4f16_1-MLC';
  var AI_LIB = 'https://esm.run/@mlc-ai/web-llm@0.2.79';
  // Sans WebGPU (ex. Firefox), un second moteur plus lent (CPU, WebAssembly) est proposé si le visiteur l'accepte
  // explicitement (choix fait avec Loïs le 2026-12-15) : modèle beaucoup plus petit pour limiter la lenteur,
  // mais une réponse peut quand même prendre 30 s à plus d'une minute, et solliciter le processeur pendant ce temps.
  var AI_MODEL_WASM = 'Xenova/LaMini-Flan-T5-77M';
  var AI_LIB_WASM = 'https://esm.run/@huggingface/transformers@3';
  var LANGNAME = { fr: 'français', en: 'English', de: 'Deutsch', nl: 'Nederlands', es: 'español', pt: 'português', it: 'italiano', pl: 'polski', ru: 'русский' };
  var hasGPU = !!(w.navigator && w.navigator.gpu);
  // Le modèle CPU de secours (Xenova/LaMini-Flan-T5-77M) ignore mal les consignes de langue : testé en direct,
  // il répond en anglais même sur une question en français. Donc : mode lent proposé seulement en anglais ;
  // les autres langues sans carte graphique compatible gardent la recherche par mots-clés, sans IA.
  var aiMode = hasGPU ? 'webgpu' : (lang === 'en' ? 'wasm' : 'none');
  var aiState = 'off'; // off | loading | on | error
  var aiEngine = null;
  var aiWanted = false; try { aiWanted = w.localStorage.getItem('kalix_ai') === '1'; } catch (e) {}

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
  function answerBlock(item) {
    return '<p><strong>' + escHtml(item.q) + '</strong></p><p>' + escHtml(item.a) + '</p><p><a href="' + base + item.u + '#' + item.id + '">' + T[4] + ' →</a></p>';
  }
  function keywordHtml(best, bestScore, second, secondScore) {
    if (best && bestScore >= 6) {
      var html = answerBlock(best);
      if (second && secondScore >= bestScore * 0.75 && secondScore >= 4) {
        html += '<div class="kx-ask-alt"><p class="kx-ask-alt-label">' + T[10] + '</p><p><a href="' + base + second.u + '#' + second.id + '">' + escHtml(second.q) + ' →</a></p></div>';
      }
      return html;
    }
    if (best && bestScore > 0) return '<p class="muted small">' + T[9] + '</p>' + answerBlock(best);
    return '<p>' + T[5] + '<a href="' + base + 'aide.html">' + T[6] + '</a>.</p>';
  }
  function aiStatus(container, html) {
    var head = container.querySelector('.kx-ask-head'); if (!head) return;
    var el = head.querySelector('.kx-ai-status');
    if (!el) { el = d.createElement('div'); el.className = 'kx-ai-status small muted'; head.appendChild(el); }
    el.innerHTML = html;
    return el;
  }
  function startAI(container) {
    if (aiState === 'loading' || aiState === 'on') return;
    aiState = 'loading'; aiStatus(container, T[13]);
    if (aiMode === 'wasm') {
      import(/* webpackIgnore: true */ AI_LIB_WASM).then(function (tf) {
        return tf.pipeline('text2text-generation', AI_MODEL_WASM, {
          progress_callback: function (p) { if (p && p.status === 'progress') aiStatus(container, T[13] + ' ' + Math.round(p.progress || 0) + '%'); }
        });
      }).then(function (pipe) {
        aiEngine = pipe; aiState = 'on';
        try { w.localStorage.setItem('kalix_ai', '1'); } catch (e) {}
        var el = aiStatus(container, T[14]); if (el) setTimeout(function () { el.remove(); }, 2500);
      }).catch(function () {
        aiState = 'error'; aiEngine = null;
        try { w.localStorage.removeItem('kalix_ai'); } catch (e) {}
        var el = aiStatus(container, T[15]); if (el) setTimeout(function () { el.remove(); }, 4500);
      });
      return;
    }
    import(/* webpackIgnore: true */ AI_LIB).then(function (webllm) {
      return webllm.CreateMLCEngine(AI_MODEL, {
        initProgressCallback: function (p) { aiStatus(container, T[13] + ' ' + Math.round((p && p.progress || 0) * 100) + '%'); }
      });
    }).then(function (engine) {
      aiEngine = engine; aiState = 'on';
      try { w.localStorage.setItem('kalix_ai', '1'); } catch (e) {}
      var el = aiStatus(container, T[14]); if (el) setTimeout(function () { el.remove(); }, 2500);
    }).catch(function () {
      aiState = 'error'; aiEngine = null;
      try { w.localStorage.removeItem('kalix_ai'); } catch (e) {}
      var el = aiStatus(container, T[15]); if (el) setTimeout(function () { el.remove(); }, 4500);
    });
  }
  function maybeOfferAI(container) {
    if (aiMode === 'none' || aiState !== 'off') return;
    if (aiWanted) { startAI(container); return; }
    var head = container.querySelector('.kx-ask-head'); if (!head || head.querySelector('.kx-ai-toggle')) return;
    var btn = d.createElement('button'); btn.type = 'button'; btn.className = 'kx-ai-toggle small'; btn.textContent = T[11]; btn.title = aiMode === 'wasm' ? T[17] : T[12];
    btn.addEventListener('click', function () { btn.remove(); startAI(container); });
    head.appendChild(btn);
  }
  function aiAnswer(container, qText, best, second, typing) {
    var ctx = '';
    if (best) ctx += best.q + '\n' + best.a + '\n\n';
    if (second) ctx += second.q + '\n' + second.a + '\n\n';
    var timedOut = false;
    var timer = setTimeout(function () { timedOut = true; fallback(); }, aiMode === 'wasm' ? 45000 : 20000);
    function fallback() {
      if (timer) { clearTimeout(timer); timer = null; }
      setTimeout(function () { typing.remove(); addMsg(keywordHtml(best, best ? 6 : 0, second, 0), 'bot'); }, 0);
    }
    // Petit modèle (360M/77M) : il arrive qu'il ignore la consigne de langue et réponde en anglais
    // (constaté en direct le 2026-12-16). Mieux vaut basculer sur la recherche classique, fiable,
    // qu'afficher une réponse dans la mauvaise langue.
    function looksWrongLanguage(text) {
      if (lang === 'en' || text.length < 40) return false;
      if (lang === 'ru') return !/[А-Яа-яЁё]/.test(text);
      return !/[àâäéèêëîïôöùûüçñãõáíóúßąćęłńśźż]/i.test(text);
    }
    function onText(text) {
      if (timedOut) return;
      clearTimeout(timer); timer = null;
      text = text && text.trim();
      if (!text || looksWrongLanguage(text)) { fallback(); return; }
      var html = '<p class="kx-ai-badge small muted" title="' + T[16] + '">' + T[16] + '</p><p>' + escHtml(text.trim()) + '</p>';
      if (best) html += '<p class="small"><a href="' + base + best.u + '#' + best.id + '">' + T[4] + ' →</a></p>';
      setTimeout(function () { typing.remove(); addMsg(html, 'bot'); }, reduce ? 0 : 150);
    }
    function onFail() { if (timedOut) return; aiState = 'error'; fallback(); }
    if (aiMode === 'wasm') {
      var prompt = 'Context:' + (ctx ? '\n' + ctx : ' (none found)') + '\nAnswer the question in ' + (LANGNAME[lang] || 'français') + ', only using the context above. If the context does not answer it, say honestly you do not know. Keep it under 50 words.\nQuestion: ' + qText;
      aiEngine(prompt, { max_new_tokens: 120 }).then(function (out) {
        onText(out && out[0] && out[0].generated_text);
      }).catch(onFail);
      return;
    }
    var sys = 'You are a concise assistant embedded on the KALIX personal finance app’s website. Answer ONLY using the context below, in ' + (LANGNAME[lang] || 'français') + '. If the answer is not in the context, say honestly that you do not have that information on the site — never invent a KALIX feature that is not in the context. Keep the answer under 60 words.' + (ctx ? ('\n\nContext:\n' + ctx) : '\n\n(No relevant context found: say so.)');
    aiEngine.chat.completions.create({ messages: [{ role: 'system', content: sys }, { role: 'user', content: qText }], temperature: 0.3 }).then(function (reply) {
      onText(reply && reply.choices && reply.choices[0] && reply.choices[0].message && reply.choices[0].message.content);
    }).catch(onFail);
  }
  function ask(qText, container) {
    addMsg('<p>' + escHtml(qText) + '</p>', 'user');
    var typing = addMsg('<span class="kx-ask-dots" aria-hidden="true"><i></i><i></i><i></i></span>', 'bot typing');
    load(function () {
      var toks = expand(dropStop(norm(qText).split(/[^\p{L}\p{N}]+/u).filter(Boolean)));
      var w = weights(toks);
      var best = null, bestScore = 0, second = null, secondScore = 0;
      for (var i = 0; i < faqData.length; i++) {
        var s = score(faqData[i], toks, w);
        if (s > bestScore) { second = best; secondScore = bestScore; best = faqData[i]; bestScore = s; }
        else if (s > secondScore && faqData[i] !== best) { second = faqData[i]; secondScore = s; }
      }
      if (aiState === 'on' && aiEngine) { aiAnswer(container, qText, best, second, typing); return; }
      var html = keywordHtml(best, bestScore, second, secondScore);
      setTimeout(function () { typing.remove(); addMsg(html, 'bot'); }, reduce ? 0 : 320 + Math.random() * 260);
    });
  }
  function wireForm(container) {
    log = container.querySelector('.kx-ask-log'); input = container.querySelector('.kx-ask-input');
    addMsg('<p>' + T[3] + '</p>', 'bot');
    container.querySelector('.kx-ask-form').addEventListener('submit', function (e) { e.preventDefault(); var v = input.value.trim(); if (!v) return; input.value = ''; ask(v, container); });
    maybeOfferAI(container);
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

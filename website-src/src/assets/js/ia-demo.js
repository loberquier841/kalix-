/* KALIX — illustration de l'IA KALIX (page « IA KALIX »).
   Réponses ÉCRITES À L'AVANCE, données fictives : aucun modèle n'est exécuté,
   aucune requête réseau n'est émise. */
(function () {
  'use strict';
  var root = document.querySelector('[data-ia-demo]');
  if (!root) return;
  var KT = (window.KALIX_SITE && window.KALIX_SITE.t) || function (s) { return s; };
  var ANSWERS = [
    { q: KT('Résumer mes dépenses de novembre'),
      a: KT('<p>En novembre (données fictives), vos dépenses totalisent <strong>1 712,40 €</strong>. Le logement représente 780 €, l’alimentation 312 € et les loisirs 168 €.</p><p class="small muted">Chiffres issus du calcul de l’application ; l’explication est rédigée par l’IA et doit être relue.</p>') },
    { q: KT('Pourquoi mon reste a-t-il baissé ?'),
      a: KT('<p>Dans cet exemple fictif, le reste passe de 905 € à 737,60 € (− 167,40 €). L’écart s’explique principalement par une facture annuelle de 120 € et par un dépassement de 18 € sur le budget Loisirs.</p><p class="small muted">Exemple inventé : une explication réelle devra toujours pouvoir être vérifiée dans les opérations.</p>') },
    { q: KT('Où en est mon budget Loisirs ?'),
      a: KT('<p>Budget Loisirs (fictif) : 168 € dépensés pour 150 € prévus, soit un <strong>dépassement de 18 €</strong>. Il reste plusieurs jours dans le mois : les prochaines dépenses de cette catégorie augmenteraient l’écart.</p><p class="small muted">Illustration : aucun conseil financier.</p>') }
  ];
  var btns = root.querySelectorAll('[data-ia-q]');
  var qEl = root.querySelector('[data-ia-question]');
  var aEl = root.querySelector('[data-ia-answer]');
  btns.forEach(function (b) {
    b.addEventListener('click', function () {
      var i = parseInt(b.getAttribute('data-ia-q'), 10), item = ANSWERS[i];
      if (!item) return;
      btns.forEach(function (x) { x.setAttribute('aria-pressed', String(x === b)); });
      qEl.textContent = item.q;
      aEl.innerHTML = item.a; /* contenu statique défini ci-dessus, sans donnée saisie */
    });
  });
})();

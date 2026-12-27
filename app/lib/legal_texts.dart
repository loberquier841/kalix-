// Généré avec les pages web/*.html : garder les deux textes identiques.
const legalDocuments = <({String slug, String title, List<(String, String)> parts})>[
  (
    slug: 'conditions',
    title: 'Conditions d’utilisation',
    parts: [
      ('Ce qu’est KALIX', 'KALIX aide à suivre un budget. Ce n’est ni une banque, ni un conseiller financier, ni un logiciel de comptabilité certifié. Les prévisions et les notes sont des estimations.'),
      ('Âge', 'KALIX est réservé aux 16 ans et plus. L’application le demande à la première ouverture et à la création d’un compte. C’est une déclaration : l’âge réel n’est pas vérifié.'),
      ('Ton compte', 'Le compte est facultatif. Garde ton mot de passe et ta clé de secours : sans eux, une sauvegarde en ligne peut devenir impossible à ouvrir.'),
      ('Tes données', 'Elles restent les tiennes. Vérifie et sauvegarde ce qui compte : KALIX est fourni tel quel, sans garantie.'),
    ]
  ),
  (
    slug: 'confidentialite',
    title: 'Confidentialité',
    parts: [
      ('Sur ton appareil', 'Tes opérations, budgets et justificatifs sont enregistrés sur ton appareil, avec les montants et les libellés chiffrés. KALIX fonctionne sans compte et sans connexion. Aucune publicité, aucun traçage. Les statistiques d’usage (nom des écrans ouverts et leur nombre, sans identifiant) ne sont envoyées que si tu l’actives.'),
      ('Si tu crées un compte', 'Le serveur garde ton adresse e-mail, des éléments de vérification du mot de passe (jamais le mot de passe), la liste de tes appareils connectés et, si tu l’envoies, une sauvegarde chiffrée sur ton appareil avant de partir.'),
      ('Qui peut lire ta sauvegarde', 'Par défaut, toi seul : le serveur n’a pas la clé. Exception : si tu actives toi-même « Mot de passe oublié par e-mail », une copie protégée de la clé est confiée au serveur, et l’administrateur du serveur pourrait techniquement ouvrir ta sauvegarde. Cette option est désactivée par défaut.'),
      ('E-mails', 'Seulement pour vérifier ton adresse, changer le mot de passe et te prévenir si plus aucun appareil n’est connecté. Ils passent par le service d’envoi Resend.'),
      ('Autres services, seulement si tu les actives', 'La connexion bancaire passe par un prestataire agréé (Bridge) ; le serveur KALIX la relaie sans conserver les opérations. Le comparateur envoie le produit cherché à Open Food Facts et Open Prices, et, si tu demandes le tri par distance, l’adresse saisie au géocodeur public français (IGN). Une devise étrangère envoie son code au service Frankfurter (taux de la Banque centrale européenne). Le suivi crypto demande à CoinGecko les cours des monnaies listées, sans les quantités. L’application demande aussi à GitHub s’il existe une version plus récente. L’assistant Gemini, si tu saisis une clé, envoie tes questions à Google. Le serveur de comptes est hébergé chez Cloudflare.'),
      ('Tes droits', 'Tu peux exporter tes données et supprimer ton compte depuis l’application. La suppression du compte efface l’adresse et la sauvegarde en ligne.'),
    ]
  ),
  (
    slug: 'mentions',
    title: 'Mentions légales',
    parts: [
      ('Éditeur', 'À compléter avant publication (nom et moyen de contact de l’éditeur).'),
      ('Hébergement', 'Serveur de comptes prévu chez Cloudflare. Il n’est pas encore en ligne.'),
      ('Code source', 'Le code de KALIX est public sur GitHub.'),
    ]
  ),
];

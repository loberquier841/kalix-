/* ============================================================================
   FAQ — source unique (page FAQ + extrait de l'accueil).
   Les liens s'écrivent {{href:clé-de-page}} (voir site.mjs). Les réponses
   reflètent l'état réel du produit ; les affirmations sur l'application sont
   formulées comme des objectifs tant que rien n'est publié.
   ========================================================================== */

export const faqCategories = [
  { id: 'general', label: 'Général' },
  { id: 'disponibilite', label: 'Disponibilité' },
  { id: 'ia-banque', label: 'IA et banque' },
  { id: 'confidentialite', label: 'Données et confidentialité' },
  { id: 'simulateur', label: 'Simulateur et laboratoire' },
  { id: 'depannage', label: 'Problèmes' },
];

export const faq = [
  // ---- Général
  { id: 'quoi', cat: 'general', home: false, q: 'Qu’est-ce que KALIX ?',
    a: '<p>KALIX est une application de gestion financière personnelle pensée pour être privée, locale et lisible : organiser ses comptes, suivre ses dépenses, construire des budgets et comprendre sa situation. <strong>L’application est en développement</strong> ; ce site la présente et propose déjà un simulateur et un laboratoire utilisables dans le navigateur.</p>' },
  { id: 'public', cat: 'general', home: false, q: 'À qui s’adresse KALIX ?',
    a: '<p>À toute personne qui veut y voir clair dans son argent sans confier ses accès bancaires à un tiers : étudiants, jeunes actifs, personnes seules, familles, utilisateurs expérimentés.</p>' },
  { id: 'site', cat: 'general', home: false, q: 'À quoi sert ce site ?',
    a: '<p>À présenter le projet, à indiquer honnêtement son avancement et à proposer dès maintenant deux outils sans installation : le <a href="{{href:simulateur}}">simulateur interactif</a> (données fictives) et le <a href="{{href:laboratoire}}">laboratoire de simulations</a>.</p>' },
  { id: 'compte', cat: 'general', home: false, q: 'Faut-il créer un compte ?',
    a: '<p>Non. Le site ne propose aucun compte utilisateur et ne demande aucune inscription.</p>' },
  { id: 'prix', cat: 'general', home: false, q: 'L’application sera-t-elle payante ?',
    a: '<p>Aucune information tarifaire n’est publiée à ce stade. Le site et ses outils sont gratuits et sans publicité.</p>' },

  // ---- Disponibilité
  { id: 'dispo', cat: 'disponibilite', home: true, q: 'L’application est-elle disponible ?',
    a: '<p>Non, pas encore. Elle est en développement et aucune version n’est publiée ni aucune date annoncée. La page <a href="{{href:telechargement}}">Téléchargements</a> affichera le fichier, sa taille, sa date et son empreinte dès qu’une version sera réellement disponible.</p>' },
  { id: 'appareils', cat: 'disponibilite', home: false, q: 'Quels appareils sont compatibles ?',
    a: '<p>Sept catégories sont suivies : PC Windows, Mac, téléphone Android, ordinateur Linux, iPhone, tablette Android et iPad. Chacune a un statut réel, détaillé sur la page <a href="{{href:compatibilite}}">Compatibilité</a>. Toutes n’auront pas les mêmes fonctions.</p>' },
  { id: 'telecharger', cat: 'disponibilite', home: false, q: 'Comment télécharger une version ?',
    a: '<p>Aucune version n’est disponible aujourd’hui. Lorsqu’un fichier sera publié, il apparaîtra uniquement sur la page <a href="{{href:telechargement}}">Téléchargements</a>, avec une empreinte SHA-256 permettant de le vérifier. Méfiez-vous de tout fichier « KALIX » proposé ailleurs.</p>' },
  { id: 'hors-ligne', cat: 'disponibilite', home: false, q: 'Fonctionne-t-il sans Internet ?',
    a: '<p>Le projet vise un fonctionnement principalement hors ligne, avec des données conservées sur l’appareil. Les fonctions qui exigeraient une connexion (par exemple une éventuelle connexion bancaire ou l’IA) seront identifiées clairement avant toute publication. Ce site, lui, nécessite une connexion pour être chargé.</p>' },

  // ---- IA et banque
  { id: 'ia', cat: 'ia-banque', home: true, q: 'Comment fonctionne l’IA KALIX ?',
    a: '<p>L’IA KALIX est une orientation du projet et <strong>n’est pas disponible</strong>. Son fonctionnement (traitement local ou non, modèle nécessaire, données utilisées) sera documenté avant toute mise à disposition. Les calculs financiers restent déterministes ; l’IA ne servirait qu’à expliquer. Voir la page <a href="{{href:ia}}">IA KALIX</a>.</p>' },
  { id: 'banque', cat: 'ia-banque', home: true, q: 'Peut-on connecter une banque ?',
    a: '<p>Aucune connexion bancaire n’est disponible ni annoncée, et aucune banque compatible n’est listée. Le principe du projet est de ne jamais imposer une connexion bancaire : saisie manuelle et import de fichiers sont les pistes privilégiées. Le site ne vous demandera jamais d’identifiants bancaires. Voir <a href="{{href:banque}}">Banque KALIX</a>.</p>' },
  { id: 'importer', cat: 'ia-banque', home: false, q: 'Comment importer des données ?',
    a: '<p>L’import de relevés est prévu (formats à confirmer) et n’est pas encore disponible. Il se fera à partir de fichiers que vous fournissez, sans identifiant bancaire.</p>' },

  // ---- Données et confidentialité
  { id: 'stockage', cat: 'confidentialite', home: true, q: 'Où sont stockées les données ?',
    a: '<p>Le principe directeur de KALIX est le stockage local : sur votre appareil. Sur ce site, rien de ce que vous saisissez n’est envoyé à un serveur. Détail et statuts sur <a href="{{href:securite}}">Confidentialité et sécurité</a>.</p>' },
  { id: 'sauvegarde', cat: 'confidentialite', home: false, q: 'Comment sauvegarder ses données ?',
    a: '<p>Les sauvegardes sont développées pour rester sous votre contrôle : copie de vos données là où vous le décidez. Le format, le chiffrement et la procédure seront documentés à la publication de l’application.</p>' },
  { id: 'restauration', cat: 'confidentialite', home: false, q: 'Comment restaurer une sauvegarde ?',
    a: '<p>La restauration est en cours de développement. La procédure pas à pas sera publiée dans le <a href="{{href:aide}}">Centre d’aide</a> avec l’application. Une restauration ne devra jamais écraser des données sans confirmation.</p>' },
  { id: 'confidentialite', cat: 'confidentialite', home: false, q: 'Ce site collecte-t-il des données ?',
    a: '<p>Le site ne dépose pas de cookie, n’utilise ni publicité ni mesure d’audience et ne transmet aucune saisie. L’hébergeur traite des données techniques de connexion nécessaires au fonctionnement et à la sécurité. Voir la <a href="{{href:confidentialite}}">politique de confidentialité</a>.</p>' },
  { id: 'effacer', cat: 'confidentialite', home: false, q: 'Comment effacer ce que le site a gardé dans mon navigateur ?',
    a: '<p>Sur la page <a href="{{href:securite}}">Confidentialité et sécurité</a>, bouton « Effacer les données KALIX de ce navigateur ». Dans le simulateur, « Réinitialiser la démo ». Dans le laboratoire, décochez « Mémoriser sur cet appareil ».</p>' },

  // ---- Simulateur et laboratoire
  { id: 'demo-reelle', cat: 'simulateur', home: false, q: 'Les données du simulateur sont-elles réelles ?',
    a: '<p>Non, elles sont entièrement fictives. Le simulateur illustre l’interface visée ; ce n’est pas l’application et il ne se connecte à aucune banque. N’y saisissez pas vos vraies données.</p>' },
  { id: 'labo', cat: 'simulateur', home: false, q: 'Qu’est-ce que le laboratoire de simulations ?',
    a: '<p>Un ensemble de 80 outils de calcul pédagogiques (budget, épargne, crédit, logement, énergie, inflation, imprévus…). Vous modifiez des paramètres et voyez immédiatement résultats, graphiques, formules et limites. <a href="{{href:laboratoire}}">Ouvrir le laboratoire</a>.</p>' },
  { id: 'conseil', cat: 'simulateur', home: true, q: 'Les résultats sont-ils des conseils financiers ?',
    a: '<p>Non. Ce sont des simulations pédagogiques fondées sur les hypothèses que vous choisissez. Elles ne remplacent ni un conseil personnalisé ni une offre bancaire, et ne garantissent aucun résultat futur.</p>' },
  { id: 'calculs', cat: 'simulateur', home: false, q: 'Comment les calculs sont-ils faits ?',
    a: '<p>En centimes entiers, avec un arrondi au centime à chaque étape, pour éviter les écarts des nombres flottants. Les formules sont publiées sur la page <a href="{{href:formules}}">Formules</a> et dans l’onglet « Explications » de chaque simulateur.</p>' },
  { id: 'partager', cat: 'simulateur', home: false, q: 'Puis-je enregistrer ou partager une simulation ?',
    a: '<p>Oui : exports CSV, JSON et PDF (via l’impression du navigateur), import d’un JSON exporté et lien de partage contenant uniquement les paramètres du scénario. Rien n’est envoyé à un serveur.</p>' },

  // ---- Problèmes
  { id: 'signaler', cat: 'depannage', home: false, q: 'Comment signaler un problème ?',
    a: '<p>Utilisez l’adresse de contact indiquée dans les <a href="{{href:mentions}}">mentions légales</a>, en précisant la page, le navigateur et, pour un simulateur, l’export JSON du scénario (il ne contient que des paramètres).</p>' },
  { id: 'calcul-impossible', cat: 'depannage', home: false, q: 'Un simulateur affiche « Calcul impossible » : que faire ?',
    a: '<p>Certains paramètres rendent le calcul impossible (par exemple une marge unitaire nulle pour un seuil de rentabilité). Le message indique la cause ; corrigez la valeur signalée ou cliquez sur « Réinitialiser ».</p>' },
  { id: 'affichage', cat: 'depannage', home: false, q: 'Le simulateur ou le laboratoire ne s’affiche pas.',
    a: '<p>Vérifiez que JavaScript est activé et qu’une extension ne bloque pas les scripts du site, et utilisez un navigateur récent. En navigation privée, la mémoire locale peut être indisponible : les outils fonctionnent, mais rien n’est conservé.</p>' },
];

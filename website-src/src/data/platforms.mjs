/* ============================================================================
   Les sept catégories d'appareils (cahier des charges §36) — source unique.
   Le statut ci-dessous alimente la page Compatibilité, la page Téléchargements,
   l'accueil et la FAQ. Le changer ici le change partout.

   ⚠ À VALIDER PAR L'ÉDITEUR : ces statuts reprennent l'état affiché sur l'ancien
   site (macOS, Windows, Linux « en développement » ; mobiles « non disponibles »),
   ajusté pour Android car la compatibilité Android/macOS est une priorité du projet.
   Aucune version n'est publiée : `download` reste donc vide pour toutes.
   Pour publier un fichier : le placer dans src/downloads/ puis renseigner
   `download: { url, version, size, date, sha256 }` (voir README.md).
   ========================================================================== */

export const platforms = [
  {
    id: 'windows',
    name: 'PC Windows',
    icon: 'monitor',
    kind: 'Ordinateur',
    status: 'dev',
    summary: 'Application de bureau pour PC sous Windows.',
    detail:
      'Interface de bureau visée : grand écran, clavier et souris.',
    requirements: 'Version minimale de Windows et architecture : non confirmées, elles seront publiées avec le premier fichier.',
    particularities: [
      'Les données restent sur l’ordinateur.',
      'Notifications et sécurité matérielle peuvent différer d’une plateforme à l’autre : le détail pour Windows sera documenté lors de la publication.',
    ],
  },
  {
    id: 'mac',
    name: 'Mac',
    icon: 'laptop',
    kind: 'Ordinateur',
    status: 'dev',
    summary: 'Application de bureau pour macOS.',
    detail:
      'Plateforme prioritaire du projet. Interface de bureau visée, respectueuse des conventions du Mac.',
    requirements: 'Version minimale de macOS et processeurs pris en charge : non confirmés, ils seront publiés avec le premier fichier.',
    particularities: [
      'Les données restent sur l’ordinateur.',
      'La distribution (signature, notarisation) sera précisée lors de la première publication.',
    ],
  },
  {
    id: 'android-phone',
    name: 'Téléphone Android',
    icon: 'phone',
    kind: 'Mobile',
    status: 'dev',
    summary: 'Application mobile pour smartphones Android.',
    detail:
      'Plateforme prioritaire du projet. Interface tactile visée, pensée pour une utilisation à une main.',
    requirements: 'Version minimale d’Android : non confirmée, elle sera publiée avec le premier fichier.',
    particularities: [
      'Les données restent sur l’appareil.',
      'Rappels, notifications, sauvegarde et verrouillage peuvent différer d’une plateforme à l’autre : le détail pour Android sera documenté lors de la publication.',
    ],
  },
  {
    id: 'linux',
    name: 'Ordinateur Linux',
    icon: 'terminal',
    kind: 'Ordinateur',
    status: 'dev',
    summary: 'Application de bureau pour Linux.',
    detail:
      'Interface de bureau visée, comme sur les autres ordinateurs. Les distributions prises en charge restent à définir.',
    requirements: 'Distributions, architectures et format de paquet : non confirmés, ils seront précisés lors de la première publication.',
    particularities: [
      'Les données restent sur l’ordinateur.',
      'Les différences de stockage sécurisé selon l’environnement de bureau seront documentées lors de la publication.',
    ],
  },
  {
    id: 'iphone',
    name: 'iPhone',
    icon: 'phone',
    kind: 'Mobile',
    status: 'na',
    summary: 'Plateforme visée à plus long terme, sans calendrier.',
    detail:
      'Aucune version iPhone n’est annoncée. Cette fiche ne sera mise à jour que lorsqu’une étape sera réellement confirmée.',
    requirements: 'Aucune exigence publiée.',
    particularities: ['Aucune date n’est annoncée : une date non tenue nuirait à la confiance.'],
  },
  {
    id: 'android-tablet',
    name: 'Tablette Android',
    icon: 'tablet',
    kind: 'Tablette',
    status: 'planned',
    summary: 'Affichage adapté aux tablettes Android.',
    detail:
      'Une disposition adaptée aux tablettes Android est envisagée. Elle n’est pas encore développée et aucun calendrier n’est annoncé.',
    requirements: 'Aucune exigence publiée.',
    particularities: ['Elle ne sera annoncée comme disponible qu’une fois réellement publiée.'],
  },
  {
    id: 'ipad',
    name: 'iPad',
    icon: 'tablet',
    kind: 'Tablette',
    status: 'na',
    summary: 'Plateforme visée à plus long terme, sans calendrier.',
    detail:
      'Aucune version iPad n’est annoncée. Cette fiche ne sera mise à jour que lorsqu’une étape sera réellement confirmée.',
    requirements: 'Aucune exigence publiée.',
    particularities: ['Aucune date n’est annoncée.'],
  },
];

/** Plateformes sur lesquelles le site lui-même (simulateur, laboratoire) fonctionne. */
export const webSupport = {
  name: 'Navigateur web',
  status: 'available',
  note: 'Le simulateur et le laboratoire fonctionnent dans les navigateurs récents, sur ordinateur, tablette et téléphone. Ce ne sont pas l’application.',
};

/* ============================================================================
   KALIX — configuration centrale du site.
   Tout ce qui est « contenu partagé » (statuts, navigation, pages, liens, version)
   est ici. Modifier un statut ou un lien ici le répercute sur toutes les pages
   après `npm run build`.
   ========================================================================== */

export const site = {
  name: 'KALIX',
  tagline: 'Vos finances, plus claires.',
  description:
    'KALIX est une application de gestion financière personnelle pensée pour être privée, locale et lisible. Découvrez le projet, ses fonctionnalités et essayez la démonstration interactive.',
  lang: 'fr',
  /** URL publique du site (https://… sans slash final). Laisser vide tant qu'elle n'est pas connue :
   *  le build omet alors canonical, og:url, og:image et sitemap plutôt que d'inventer une adresse.
   *  Peut aussi être fournie par l'environnement : SITE_URL=https://exemple.pages.dev npm run build */
  url: (process.env.SITE_URL || '').replace(/\/$/, ''),
  /** Date de dernière mise à jour du contenu éditorial. */
  updated: '2026-12-06',
  /** Numéro de version des ressources statiques (cache). */
  assetVersion: '20261206',
  themeColor: '#F7F9FC',
};

/* ---------------------------------------------------------------------------
   Statuts — source unique pour toutes les pages (cahier des charges §32.4).
   --------------------------------------------------------------------------- */
export const STATUS = {
  available: { label: 'Disponible', cls: 'badge-ok', meaning: 'Utilisable aujourd’hui.' },
  dev: { label: 'En développement', cls: 'badge-dev', meaning: 'En cours de réalisation, non publié.' },
  prep: { label: 'En préparation', cls: 'badge-exp', meaning: 'Étape de préparation en cours (par exemple une première publication).' },
  planned: { label: 'Prévu', cls: 'badge-plan', meaning: 'Envisagé, pas encore commencé ou pas encore documenté.' },
  na: { label: 'Non disponible', cls: 'badge-na', meaning: 'Pas disponible aujourd’hui, sans calendrier annoncé.' },
};

/* ---------------------------------------------------------------------------
   Pages du site. `nav` : présent dans l'en-tête ; `footer` : colonne du pied de page.
   --------------------------------------------------------------------------- */
export const pages = {
  index: { file: 'index.html', title: 'KALIX — Vos finances, plus claires', label: 'Accueil' },
  decouvrir: { file: 'decouvrir.html', title: 'Découvrir KALIX', label: 'Découvrir', nav: true },
  fonctionnalites: { file: 'fonctionnalites.html', title: 'Fonctionnalités de KALIX', label: 'Fonctionnalités' },
  ia: { file: 'ia-kalix.html', title: 'IA KALIX', label: 'IA KALIX' },
  banque: { file: 'banque-kalix.html', title: 'Banque KALIX', label: 'Banque KALIX' },
  securite: { file: 'confidentialite-securite.html', title: 'Confidentialité et sécurité', label: 'Confidentialité' },
  compatibilite: { file: 'compatibilite.html', title: 'Compatibilité', label: 'Compatibilité', nav: true },
  simulateur: { file: 'simulateur.html', title: 'Simulateur interactif', label: 'Simulateur', nav: true },
  laboratoire: { file: 'laboratoire.html', title: 'Laboratoire de simulations', label: 'Laboratoire' },
  formules: { file: 'laboratoire-formules.html', title: 'Formules du laboratoire', label: 'Formules' },
  aide: { file: 'aide.html', title: 'Centre d’aide', label: 'Aide' },
  faq: { file: 'faq.html', title: 'Assistant KALIX', label: 'Assistant', nav: true },
  tutoriels: { file: 'tutoriels.html', title: 'Tutoriels', label: 'Tutoriels' },
  telechargement: { file: 'telechargement.html', title: 'Téléchargements', label: 'Téléchargements' },
  journal: { file: 'journal.html', title: 'Journal du projet', label: 'Journal' },
  mentions: { file: 'mentions-legales.html', title: 'Mentions légales', label: 'Mentions légales' },
  confidentialite: { file: 'politique-confidentialite.html', title: 'Politique de confidentialité', label: 'Politique de confidentialité' },
  notfound: { file: '404.html', title: 'Page introuvable', label: 'Page introuvable' },
};

/** Bouton d'action principal de l'en-tête. */
export const headerCta = { page: 'simulateur', label: 'Essayer le simulateur' };

export const footerColumns = [
  { title: 'Découvrir', links: ['decouvrir', 'fonctionnalites', 'ia', 'banque', 'compatibilite'] },
  { title: 'Essayer', links: ['simulateur', 'laboratoire', 'formules', 'telechargement'] },
  { title: 'Aide', links: ['aide', 'faq', 'tutoriels', 'journal'] },
  { title: 'Confiance', links: ['securite', 'confidentialite', 'mentions'] },
];

/** Redirections des anciennes adresses (fichier _redirects Cloudflare Pages). */
export const legacyRedirects = [
  ['/presentation', '/decouvrir'],
  ['/presentation.html', '/decouvrir'],
  ['/applications', '/compatibilite'],
  ['/applications.html', '/compatibilite'],
  ['/securite', '/confidentialite-securite'],
  ['/securite.html', '/confidentialite-securite'],
  ['/demo', '/simulateur'],
  ['/demo.html', '/simulateur'],
  ['/mockups', '/simulateur'],
  ['/mockups.html', '/simulateur'],
  ['/confidentialite', '/politique-confidentialite'],
  ['/confidentialite.html', '/politique-confidentialite'],
  // 2026-12-13 : pages « modules » retirées (doublons avec fonctionnalites.html) — on ne laisse aucun lien mort.
  ['/budgets.html', '/fonctionnalites.html'],
  ['/comptes-transactions.html', '/fonctionnalites.html'],
  ['/epargne.html', '/fonctionnalites.html'],
  ['/statistiques.html', '/fonctionnalites.html'],
  ['/:lang/budgets.html', '/:lang/fonctionnalites.html'],
  ['/:lang/comptes-transactions.html', '/:lang/fonctionnalites.html'],
  ['/:lang/epargne.html', '/:lang/fonctionnalites.html'],
  ['/:lang/statistiques.html', '/:lang/fonctionnalites.html'],
  // 2026-12-13 : page « documentation » retirée (doublon du centre d'aide) — fusionnée dans aide.html.
  ['/documentation.html', '/aide.html'],
  ['/:lang/documentation.html', '/:lang/aide.html'],
];

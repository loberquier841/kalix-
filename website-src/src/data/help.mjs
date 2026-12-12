/* ============================================================================
   Centre d'aide — articles (cahier des charges §50). Source unique.
   `cat` : catégories séparées par des espaces (voir helpCategories).
   Liens : {{href:clé}} ; ancre d'un autre article : #a-<id>.
   ========================================================================== */

export const helpCategories = [
  { id: 'decouverte', label: 'Découverte' },
  { id: 'fonctionnalites', label: 'Fonctionnalités' },
  { id: 'ia', label: 'IA' },
  { id: 'banque', label: 'Banque' },
  { id: 'securite', label: 'Sécurité' },
  { id: 'compatibilite', label: 'Compatibilité' },
  { id: 'installation', label: 'Installation' },
  { id: 'simulateur', label: 'Simulateur et laboratoire' },
  { id: 'depannage', label: 'Dépannage' },
];

export const helpArticles = [
  { id: 'decouvrir', cat: 'decouverte', title: 'Découvrir KALIX en trois minutes',
    summary: 'Ce que propose le site aujourd’hui.',
    body: `<ol class="steps">
<li>Lisez <a href="{{href:decouvrir}}">Découvrir KALIX</a> pour la philosophie du projet.</li>
<li>Consultez les <a href="{{href:fonctionnalites}}">fonctionnalités</a> et leur statut réel.</li>
<li>Ouvrez le <a href="{{href:simulateur}}">simulateur interactif</a> et lancez la visite guidée.</li>
<li>Essayez un outil du <a href="{{href:laboratoire}}">laboratoire</a>, par exemple le budget mensuel.</li></ol>`,
    related: ['statuts', 'dispo'] },
  { id: 'statuts', cat: 'decouverte fonctionnalites', title: 'Que signifient les statuts « Disponible », « En développement » ?',
    summary: 'Les cinq statuts utilisés sur tout le site.',
    body: `<ul>
<li><strong>Disponible</strong> : utilisable aujourd’hui.</li>
<li><strong>En développement</strong> : en cours de réalisation, non publié.</li>
<li><strong>En préparation</strong> : étape de préparation en cours, par exemple une première publication.</li>
<li><strong>Prévu</strong> : envisagé, pas encore commencé ou pas encore documenté.</li>
<li><strong>Non disponible</strong> : pas disponible aujourd’hui, sans calendrier annoncé.</li></ul>
<p>Les statuts ne changent que lorsqu’une étape est confirmée. Chaque changement est consigné dans le <a href="{{href:journal}}">journal</a>.</p>`,
    related: ['dispo'] },
  { id: 'dispo', cat: 'installation compatibilite', title: 'L’application est-elle disponible ?',
    summary: 'Non, pas encore.',
    body: `<p>L’application est en développement et aucune version n’est publiée. Aucune instruction d’installation n’est donc proposée. La page <a href="{{href:telechargement}}">Téléchargements</a> affichera le fichier, sa taille, sa date et son empreinte dès qu’une version sera réellement disponible.</p>
<p><strong>N’installez aucun fichier « KALIX » obtenu ailleurs que sur la page officielle.</strong></p>`,
    related: ['sha', 'lire-compat'] },
  { id: 'sha', cat: 'installation securite', title: 'Vérifier l’intégrité d’un fichier téléchargé',
    summary: 'Comparer l’empreinte SHA-256 publiée à celle calculée sur votre appareil.',
    body: `<ol class="steps">
<li>Téléchargez le fichier depuis la page officielle des téléchargements.</li>
<li>Calculez son empreinte : macOS <code>shasum -a 256 fichier</code>, Windows <code>certutil -hashfile fichier SHA256</code>, Linux <code>sha256sum fichier</code>.</li>
<li>Comparez avec l’empreinte publiée : elles doivent être identiques caractère par caractère.</li></ol>
<p>Cet article s’appliquera dès la première publication d’un fichier.</p>`,
    related: ['dispo'] },
  { id: 'installer', cat: 'installation', title: 'Installer KALIX',
    summary: 'Les étapes d’installation seront publiées avec la première version.',
    body: `<p>Aucune version n’est publiée : il n’y a donc rien à installer aujourd’hui. Les prérequis (système minimal, architecture) et les étapes seront publiés pour chaque plateforme avec le premier fichier, sur la page <a href="{{href:telechargement}}">Téléchargements</a>.</p>`,
    related: ['dispo', 'lire-compat'] },
  { id: 'lire-compat', cat: 'compatibilite', title: 'Comprendre les fiches de compatibilité',
    summary: 'Sept catégories d’appareils, chacune avec un statut réel.',
    body: `<p>La page <a href="{{href:compatibilite}}">Compatibilité</a> présente sept catégories : PC Windows, Mac, téléphone Android, ordinateur Linux, iPhone, tablette Android et iPad. Chaque fiche indique le statut, les exigences connues et les particularités. Toutes les plateformes n’auront pas exactement les mêmes fonctions : les différences réelles (notifications, interface, stockage, sécurité matérielle) sont documentées au fur et à mesure.</p>`,
    related: ['statuts'] },
  { id: 'ia-limites', cat: 'ia', title: 'Ce qu’est (et ce que n’est pas) l’IA KALIX',
    summary: 'Une orientation du projet, aujourd’hui non disponible.',
    body: `<p>IA KALIX n’est pas publiée. Quand elle le sera, elle ne devra être présentée ni comme un conseiller financier ni comme une garantie de résultat : elle peut se tromper. Les calculs financiers restent ceux de l’application ; l’IA aiderait à les expliquer. La page <a href="{{href:ia}}">IA KALIX</a> détaille ce qui sera documenté avant toute mise à disposition.</p>`,
    related: ['demo-ia'] },
  { id: 'demo-ia', cat: 'ia', title: 'La démonstration IA du site est-elle le vrai moteur ?',
    summary: 'Non, c’est une illustration.',
    body: `<p>Non. La démonstration affichée sur la page IA KALIX est illustrative, avec des données fictives. Le véritable moteur n’est pas exécuté sur le site et rien de ce que vous voyez n’est une réponse réelle de l’application.</p>`,
    related: ['ia-limites'] },
  { id: 'banque-ident', cat: 'banque securite', title: 'Le site me demandera-t-il mes identifiants bancaires ?',
    summary: 'Jamais.',
    body: `<p>Le site ne vous demandera jamais d’identifiant ou de mot de passe bancaire, de numéro de carte, de RIB ou de document personnel. Si une page se réclamant de KALIX le fait, ce n’est pas le site officiel. Voir <a href="{{href:banque}}">Banque KALIX</a>.</p>`,
    related: ['effacer'] },
  { id: 'sauvegarde', cat: 'securite fonctionnalites', title: 'Sauvegarder et restaurer ses données',
    summary: 'Le principe : des copies sous votre contrôle.',
    body: `<p>Les sauvegardes et la restauration sont en développement. Le principe : vous créez une copie de vos données et la rangez où vous le souhaitez ; la restauration ne doit jamais écraser des données sans confirmation. La procédure pas à pas sera publiée ici avec l’application.</p>`,
    related: ['effacer'] },
  { id: 'utiliser', cat: 'simulateur', title: 'Utiliser un simulateur du laboratoire',
    summary: 'Modifier un paramètre et voir le résultat changer.',
    body: `<ol class="steps">
<li>Ouvrez le <a href="{{href:laboratoire}}">laboratoire</a>, cherchez un outil par mot-clé ou par catégorie.</li>
<li>Modifiez les champs ou les curseurs : les résultats se mettent à jour instantanément.</li>
<li>Ajoutez ou supprimez des lignes dans les listes (dettes, abonnements, postes…).</li>
<li>Consultez l’onglet « Explications » pour les hypothèses, formules et le journal de calcul.</li></ol>`,
    related: ['scenarios', 'export'] },
  { id: 'scenarios', cat: 'simulateur', title: 'Comparer deux scénarios',
    summary: 'Dupliquer, modifier, comparer.',
    body: `<ol class="steps">
<li>Dans un simulateur, cliquez sur « Dupliquer » : une copie « Variante 1 » est créée.</li>
<li>Modifiez un ou plusieurs paramètres de la copie.</li>
<li>Ouvrez l’onglet « Comparer les scénarios » : indicateurs côte à côte, écarts, paramètres modifiés et graphique superposé.</li>
<li>Vous pouvez renommer, supprimer et basculer entre jusqu’à six scénarios par simulateur.</li></ol>`,
    related: ['sensibilite'] },
  { id: 'sensibilite', cat: 'simulateur', title: 'Analyse de sensibilité et carte de résultats',
    summary: 'Faire varier un paramètre et voir l’effet.',
    body: `<p>L’onglet « Sensibilité » fait varier un paramètre sur une plage (9 valeurs) et trace l’effet sur le résultat choisi. En ajoutant un second paramètre, vous obtenez une carte 5 × 5 où chaque case indique la valeur du résultat (le texte reste lisible sans les couleurs).</p>`,
    related: ['scenarios'] },
  { id: 'export', cat: 'simulateur securite', title: 'Exporter, imprimer ou partager une simulation',
    summary: 'CSV, JSON, PDF et lien de partage — tout est créé sur votre appareil.',
    body: `<p>Onglet « Exporter » : tableau ou indicateurs en CSV (séparateur point-virgule, compatible tableurs français), scénarios en JSON (réimportables), impression et PDF via la fenêtre d’impression du navigateur, lien de partage contenant seulement les paramètres. Tout est créé sur votre appareil.</p>`,
    related: ['csv'] },
  { id: 'memoire', cat: 'simulateur securite', title: 'Garder mes favoris et scénarios entre deux visites',
    summary: 'La mémoire locale est facultative.',
    body: `<p>Cochez « Mémoriser sur cet appareil » dans le laboratoire. Les favoris, simulateurs récents et scénarios sont alors conservés dans ce navigateur uniquement. Décocher la case les efface immédiatement.</p>`,
    related: ['effacer'] },
  { id: 'demo', cat: 'simulateur decouverte', title: 'Prendre en main le simulateur interactif',
    summary: 'Une interface fictive à explorer sans risque.',
    body: `<ol class="steps">
<li>Ouvrez le <a href="{{href:simulateur}}">simulateur</a>, puis cliquez sur « Commencer » et lancez la « Visite guidée » (facultative, quittable à tout moment avec Échap).</li>
<li>Ajoutez une opération : le tableau de bord, les comptes et les budgets se mettent à jour.</li>
<li>Utilisez la recherche en haut pour retrouver n’importe quel élément fictif.</li>
<li>« Réinitialiser la démo » restaure l’exemple d’origine.</li></ol>`,
    related: ['effacer'] },
  { id: 'effacer', cat: 'securite depannage', title: 'Effacer les données du site dans mon navigateur',
    summary: 'Un bouton dédié, ou les réglages du navigateur.',
    body: `<p>Page <a href="{{href:securite}}">Confidentialité et sécurité</a> → « Effacer les données KALIX de ce navigateur ». Vous pouvez aussi vider les données de site depuis les réglages de votre navigateur.</p>`,
    related: ['memoire'] },
  { id: 'js', cat: 'depannage', title: 'Le simulateur ou le laboratoire ne s’affiche pas',
    summary: 'JavaScript, extensions, navigation privée.',
    body: `<ul>
<li>Vérifiez que JavaScript est activé et qu’une extension ne bloque pas les scripts du site.</li>
<li>Utilisez une version récente de votre navigateur.</li>
<li>En navigation privée, la mémoire locale peut être indisponible : les outils fonctionnent, mais rien n’est conservé.</li></ul>`,
    related: ['effacer'] },
  { id: 'csv', cat: 'depannage simulateur', title: 'Mon tableur affiche mal le fichier CSV',
    summary: 'Séparateur point-virgule, encodage UTF-8.',
    body: `<p>Le CSV utilise le point-virgule comme séparateur et la virgule comme séparateur décimal, avec un encodage UTF-8. Dans votre tableur, choisissez « Importer » et précisez ces réglages si l’ouverture directe ne les détecte pas.</p>`,
    related: ['export'] },
  { id: 'animations', cat: 'depannage', title: 'Les animations me gênent',
    summary: 'Le site respecte vos préférences.',
    body: `<p>Le site respecte le réglage « réduire les animations » de votre système. Vous pouvez aussi cliquer sur « Réduire les animations » en bas de chaque page ; ce choix est mémorisé dans votre navigateur.</p>`,
    related: [] },
];

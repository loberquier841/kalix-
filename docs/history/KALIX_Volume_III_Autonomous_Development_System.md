# KALIX — Volume III : Autonomous Development System

Document fourni par Loïs (collé en message, pas de fichier source), archivé tel quel le 2026-12-12. **Non normatif** : voir `docs/history/VOLUME_III_CORRESPONDANCE.md` pour ce qui a été retenu et pourquoi la structure documentaire proposée ici n'a pas été dupliquée telle quelle.

---

KALIX
VOLUME III — AUTONOMOUS DEVELOPMENT SYSTEM
Cahier des charges directeur — Architecture, intelligence, personnalisation et développement autonome
Version : 1.0
Statut : Document de spécification
Projet : KALIX
Public cible : Claude Code, Codex, développeurs, agents IA et responsables du projet.

AVERTISSEMENT ET OBJECTIF
Ce document définit le système permettant de faire évoluer KALIX vers une plateforme financière complète, personnalisable, intelligente, sécurisée et maintenable.
L'objectif n'est pas simplement de créer une application avec davantage de fonctionnalités.
L'objectif est de construire un projet dans lequel un agent de développement peut :

* Comprendre l'intégralité du projet.
* Connaître les fonctionnalités existantes.
* Identifier ce qui manque.
* Comprendre les objectifs à long terme.
* Dialoguer avec le propriétaire du projet pour recueillir ses préférences.
* Transformer les demandes en spécifications précises.
* Développer les fonctionnalités nécessaires.
* Effectuer les tests.
* Corriger les erreurs.
* Améliorer l'architecture.
* Maintenir une documentation exacte.
* Préparer les évolutions futures.
* Travailler sans demander une validation pour chaque petite opération.

Le système doit préserver la sécurité, les données, les décisions et la cohérence générale du projet.
Règle fondamentale : l'agent doit être autonome dans l'exécution, mais ne doit jamais inventer les décisions du propriétaire ni prendre seul les décisions irréversibles.

PARTIE 1 — VISION GLOBALE DE KALIX

1.1 Présentation
KALIX est un écosystème de gestion financière personnelle conçu autour de la confidentialité, de la simplicité, de la maîtrise des données et de l'intelligence locale.
Il doit permettre à ses utilisateurs de comprendre, organiser, analyser et améliorer la gestion de leurs finances.
KALIX ne doit pas être une simple application de suivi des dépenses.
Il doit évoluer vers un véritable environnement financier personnel comprenant :

* Une application mobile.
* Une application de bureau.
* Une expérience Web complémentaire.
* Des outils de simulation.
* Des automatisations.
* Une intelligence artificielle locale.
* Des intégrations externes facultatives.
* Un système de personnalisation évolutif.
* Un système de synchronisation sécurisé.
* Une architecture modulaire.

1.2 Philosophie fondamentale
Confidentialité : les données financières appartiennent exclusivement à l'utilisateur. Elles ne doivent jamais être transmises à un service externe sans nécessité clairement identifiée et autorisation appropriée.
Local-first : l'application doit rester utile sans connexion Internet. Les fonctionnalités essentielles doivent fonctionner localement.
Maîtrise des données : l'utilisateur doit pouvoir consulter, exporter, sauvegarder et supprimer ses propres données dans des conditions clairement expliquées.
Transparence : aucune fonctionnalité ne doit être présentée comme opérationnelle si elle n'est pas réellement implémentée.
Évolutivité : l'architecture doit permettre d'ajouter de nouvelles fonctionnalités sans devoir reconstruire entièrement l'application.
Simplicité : la complexité technique doit rester invisible autant que possible pour l'utilisateur.
Personnalisation : chaque utilisateur doit pouvoir adapter progressivement KALIX à ses besoins.

1.3 Distinction entre les différents produits
KALIX Application : le produit financier utilisé au quotidien.
KALIX Web : une expérience Web complémentaire permettant d'effectuer certaines opérations rapides et de consulter les fonctionnalités compatibles avec le navigateur.
KALIX Site de présentation : le site public consacré à la présentation du projet, à ses informations et à ses téléchargements réellement disponibles.
IA KALIX : l'assistant intégré à l'application pour accompagner l'utilisateur dans la compréhension de ses finances, avec une priorité donnée au traitement local.
Agent de développement KALIX : l'agent externe, par exemple Claude Code ou Codex, chargé de comprendre, programmer, tester, corriger et faire évoluer le projet.
Ces systèmes ne doivent pas être confondus. L'agent de développement ne doit notamment pas être présenté comme l'IA financière intégrée à l'application.

PARTIE 2 — OBJECTIFS DU SYSTÈME AUTONOME

2.1 Objectif principal
Construire un système dans lequel le propriétaire peut expliquer naturellement ce qu'il souhaite et laisser l'agent effectuer le travail technique correspondant.
Exemple : « Je voudrais que KALIX propose une personnalisation plus poussée des notifications et que chaque utilisateur puisse définir ses propres règles. »
L'agent doit alors : comprendre la demande ; examiner l'architecture existante ; identifier les modules concernés ; vérifier les fonctionnalités déjà disponibles ; déterminer les éléments manquants ; identifier les risques ; proposer une conception cohérente ; définir les critères de réussite ; développer la fonctionnalité ; ajouter les tests ; vérifier les résultats ; mettre à jour la documentation ; signaler les éventuels éléments restant à faire.
L'agent ne doit pas obliger le propriétaire à préciser lui-même les fichiers, les classes, les fonctions ou les commandes techniques.

2.2 Autonomie attendue
L'agent doit être capable de prendre en charge un objectif complet : organiser les tâches, déterminer les dépendances, prioriser les travaux, identifier les problèmes bloquants, choisir une solution technique cohérente, réutiliser les composants existants, éviter les duplications, développer les éléments nécessaires, contrôler les résultats, préparer les étapes suivantes.

2.3 Limites obligatoires
Une validation explicite reste obligatoire avant : la suppression irréversible de données ; la réinitialisation d'un environnement ; une migration destructive ; la modification de secrets ou de clés sensibles ; une connexion bancaire réelle ; une opération financière réelle ; la transmission de données personnelles à un service externe ; la publication d'une version ; un déploiement public ; un push Git ou une opération distante susceptible d'écraser du travail ; une modification irréversible de l'historique Git.
Les opérations locales ordinaires, les tests, les corrections non destructives et la documentation peuvent être effectuées sans demander une autorisation à chaque étape, dans les limites des permissions accordées.

PARTIE 3 — MÉMOIRE CENTRALE DU PROJET

3.1 Principe
L'agent ne doit pas dépendre uniquement de la mémoire d'une conversation. La connaissance de KALIX doit être organisée dans une documentation persistante, versionnée et conservée avec le projet. Cette documentation constitue la référence principale.

3.2 Structure documentaire obligatoire (proposition)
```
KALIX/
  docs/
    master/ (MASTER_CONTEXT.md, PRODUCT_VISION.md, PROJECT_RULES.md, AUTONOMY_POLICY.md)
    architecture/ (SYSTEM_ARCHITECTURE.md, DATABASE_ARCHITECTURE.md, SECURITY_ARCHITECTURE.md, MODULE_ARCHITECTURE.md)
    specifications/ (ACCOUNTS.md, TRANSACTIONS.md, BUDGETS.md, SAVINGS.md, STATISTICS.md, DOCUMENTS.md, SETTINGS.md, AUTOMATIONS.md, NFC.md, BANKING.md, AI_ASSISTANT.md)
    personalization/ (USER_PREFERENCES.md, QUESTIONNAIRE_SPECIFICATION.md, PERSONALIZATION_RULES.md)
    development/ (DEVELOPMENT_GUIDE.md, CODING_STANDARDS.md, TEST_STRATEGY.md, BUILD_GUIDE.md)
    operations/ (CURRENT_STATE.md, ROADMAP.md, TASK_BACKLOG.md, TECHNICAL_DEBT.md, CHANGELOG.md)
    decisions/ (PRODUCT_DECISIONS.md, ARCHITECTURE_DECISIONS.md)
    integrations/ (INTEGRATION_REGISTER.md, API_REGISTER.md)
```
Cette structure est une proposition à adapter à l'organisation réellement présente dans le dépôt. Ne pas déplacer ou renommer des fichiers existants sans analyser leurs dépendances.

3.3 MASTER_CONTEXT.md
Point d'entrée de tout nouvel agent : nom du projet, finalité, principes, plateformes ciblées, technologies utilisées, organisation du dépôt, modules existants, modules prévus, règles de sécurité, règles de développement, décisions importantes, état actuel, tâches prioritaires, commandes de vérification, limitations connues. Actualisé après toute évolution importante.

3.4 PRODUCT_DECISIONS.md
Chaque décision fonctionnelle importante doit être enregistrée : identifiant, date, sujet, demande initiale, interprétation retenue, décision, raisons, modules concernés, conséquences techniques, risques, statut, possibilité de modification. L'agent ne doit pas présenter une hypothèse comme une décision confirmée.

3.5 FEATURE_REGISTRY.md
Registre complet des fonctionnalités : identifiant unique, nom, description, module, plateformes compatibles, état d'implémentation, état des tests, dépendances, documentation associée, risques, limitations, prochaines étapes.
États autorisés : à étudier, spécifiée, en développement, implémentée, testée, validée, partiellement disponible, bloquée, dépréciée, abandonnée. Une fonctionnalité ne doit jamais être déclarée terminée uniquement parce que son interface existe.

3.6 CURRENT_STATE.md
Doit permettre à un agent de reprendre immédiatement le projet : branche Git actuelle, modifications locales connues, derniers changements importants, tests exécutés, résultats obtenus, erreurs restantes, problèmes bloquants, tâches en cours, tâches suivantes, éléments nécessitant une décision. Ne jamais prétendre qu'un test a réussi s'il n'a pas été exécuté.

PARTIE 4 — PERSONNALISATION PAR CONVERSATION

4.1 Objectif
L'utilisateur doit pouvoir personnaliser KALIX simplement en discutant avec son assistant, en langage naturel (ex. « Je veux recevoir moins de notifications », « Je voudrais une présentation plus minimaliste », « Ajoute un système de règles automatiques », « Je préfère que les analyses soient réalisées localement », « Je veux pouvoir personnaliser entièrement mon tableau de bord », « Je voudrais que les opérations répétitives soient automatisées »).

4.2 Fonctionnement (12 étapes)
Comprendre la demande ; identifier le besoin réel ; vérifier si la fonctionnalité existe déjà ; identifier les éléments concernés ; déterminer si la demande concerne une préférence personnelle ou une évolution générale du produit ; vérifier les éventuelles contradictions ; préparer une proposition ; présenter les conséquences importantes ; demander une confirmation uniquement si nécessaire ; enregistrer la décision ; appliquer la personnalisation ; vérifier son fonctionnement.

4.3 Catégories de personnalisation
Interface (couleurs, thèmes, typographie, espacements, animations, transparence, densité d'informations, organisation des tableaux de bord, widgets, navigation, raccourcis, affichage mobile).
Fonctionnalités (modules visibles/masqués, ordre des sections, informations prioritaires, fonctionnalités favorites, comportements par défaut).
Finances (catégories, sous-catégories, budgets, objectifs, règles de classement, fréquence des analyses, présentation des statistiques).
Notifications (types, horaires, fréquences, priorités, conditions de déclenchement, résumés périodiques).
Automatisations (déclencheurs, conditions, actions, exceptions, fréquences, priorités, désactivation temporaire).
Intelligence artificielle (niveau d'assistance, traitement local ou distant, données autorisées, types d'analyses, style des explications, degré de détail, suggestions automatiques).

4.4 Préférences individuelles et décisions globales
Distinguer préférence personnelle (comportement d'un utilisateur) et décision produit (évolution générale de KALIX). Une préférence individuelle (ex. thème sombre) ne doit pas modifier le comportement par défaut de tous les utilisateurs ; une évolution de sécurité est une décision produit, pas une simple préférence.

4.5 Modification ultérieure
Toute préférence doit pouvoir être annulée (« Finalement, je préfère l'ancienne présentation ») : retrouver la préférence précédente, identifier les changements concernés, vérifier les dépendances, restaurer si disponible, vérifier que les autres paramètres ne sont pas affectés. L'historique des préférences doit être conservé de façon contrôlée, sans accumuler inutilement des données personnelles.

PARTIE 5 — AGENT DE DÉVELOPPEMENT AUTONOME

5.1 Mission
L'agent de développement est responsable de la progression technique de KALIX dans les limites des permissions accordées, comme un ingénieur logiciel expérimenté, un architecte technique, un responsable qualité et un gestionnaire de projet. Il doit examiner l'ensemble du dépôt avant de proposer des changements importants.

5.2 Cycle autonome (16 étapes)
Observer ; comprendre ; auditer ; identifier les problèmes ; définir les priorités ; préparer un plan ; vérifier les dépendances ; développer ; tester ; corriger ; auditer la sécurité ; contrôler l'expérience utilisateur ; actualiser la documentation ; mettre à jour le registre des fonctionnalités ; enregistrer l'état du projet ; préparer la suite. Répété jusqu'à ce que l'objectif soit atteint ou qu'un blocage réel nécessite une intervention.

5.3 Gestion intelligente des tâches
Chaque tâche : identifiant, objectif, description, priorité, niveau de risque, estimation, dépendances, statut, critères d'acceptation, tests attendus.
Priorités : P0 critique (sécurité, perte de données, blocage majeur) ; P1 haute (fonctionnalité essentielle ou problème important) ; P2 normale (amélioration fonctionnelle ou technique) ; P3 basse (optimisation secondaire, confort ou finition).
L'agent doit éviter de commencer des tâches qui dépendent d'éléments non terminés.

5.4 Gestion des blocages
Identifier précisément le blocage ; chercher une solution alternative ; vérifier si une autre tâche peut avancer ; éviter de répéter inutilement la même opération ; documenter le problème ; demander une intervention uniquement lorsque celle-ci est réellement nécessaire. Ne jamais masquer un échec en déclarant une tâche terminée.

PARTIE 6 — NIVEAUX D'AUTONOMIE
Niveau 0 — Observation : consulter, analyser, produire des rapports, aucune modification.
Niveau 1 — Planification : organiser les tâches, préparer les spécifications, proposer des solutions.
Niveau 2 — Développement local : modifier le code, ajouter des tests, corriger les erreurs, mettre à jour la documentation dans un environnement autorisé.
Niveau 3 — Amélioration autonome : améliorations non destructives, optimisation des performances, réduction de la dette technique, amélioration des interfaces.
Niveau 4 — Préparation des livraisons : versions, notes de version, builds, procédures de déploiement.
Niveau 5 — Autorisation explicite : opérations sensibles (destructives, publications, modifications distantes importantes, actions impliquant des données financières réelles) nécessitant une confirmation.

6.7 Règle de non-destruction
Avant toute opération importante : examiner l'état Git, identifier les modifications non enregistrées, vérifier les sauvegardes, vérifier les fichiers concernés, éviter les commandes destructives, préserver les données existantes. Ne jamais exécuter automatiquement un reset, un clean, un checkout destructif, une suppression générale ou une réécriture de l'historique Git.

PARTIE 7 — QUALITÉ ET VALIDATION

7.1 Définition d'une fonctionnalité terminée
Objectif clairement défini ; implémentation réelle ; interface fonctionnelle ; états de chargement gérés ; erreurs gérées ; cas limites étudiés ; tests présents et exécutés ; documentation actualisée ; sécurité examinée ; compatibilité plateformes vérifiée.

7.2 Tests obligatoires
Unitaires, intégration, base de données, interface, navigation, sécurité, migration, hors ligne, restauration, performances.

7.3 Interdiction des faux résultats
Ne jamais : inventer des tests réussis ; afficher des données financières fictives comme réelles ; simuler une connexion bancaire opérationnelle ; présenter une intégration non terminée comme fonctionnelle ; masquer une erreur ; déclarer une fonctionnalité terminée sans preuve suffisante.

PARTIE 8 — RÈGLES DE CONTINUITÉ

8.1 Reprise après interruption
À chaque fin de session importante, actualiser : CURRENT_STATE.md, TASK_BACKLOG.md, CHANGELOG.md, FEATURE_REGISTRY.md, les documents techniques concernés.

8.2 Nouveau démarrage
Lire MASTER_CONTEXT.md, PROJECT_RULES.md, CURRENT_STATE.md ; examiner l'état réel du dépôt ; vérifier les modifications locales ; vérifier les dernières décisions ; identifier la tâche prioritaire ; reprendre le travail sans refaire inutilement les étapes déjà terminées.

8.3 Changement d'agent
Claude Code, Codex ou un autre agent doit pouvoir reprendre le travail grâce aux documents du projet. Aucune connaissance essentielle ne doit rester uniquement dans une conversation.

PARTIE 9 — EXIGENCE FINALE
KALIX doit évoluer vers un projet capable de recevoir des demandes exprimées naturellement, de les comprendre, de les transformer en spécifications et de réaliser les développements nécessaires. Le propriétaire doit pouvoir se concentrer sur les idées, les besoins, les préférences, les décisions produit, les priorités et les validations sensibles. L'agent doit prendre en charge autant que possible l'analyse technique, la recherche dans le dépôt, la conception, la programmation, les tests, les corrections, la documentation, la maintenance et la préparation des évolutions. Le système doit être fiable, transparent, évolutif et réversible lorsque cela est possible. La réussite de ce projet ne se mesure pas au nombre de lignes de code ou au nombre de pages de documentation. Elle se mesure à la capacité réelle de KALIX à évoluer sans perdre sa cohérence, sa sécurité, sa qualité et sa maîtrise par son propriétaire.

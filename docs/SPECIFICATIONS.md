# Spécifications de l'application KALIX

Source : brief maître du 2026-12-06. Statuts : **Présent** (code et tests au dernier état compilable `b8f688c`, non vérifié sur appareil), **Partiel**, **Absent**, **Cassé** (ne compile pas à HEAD).

| Espace | Exigences | Statut code |
|---|---|---|
| Tableau de bord | Synthèse personnalisable : soldes, dépenses, revenus, budgets, épargne, alertes, activité, raccourcis ; données réelles uniquement | Présent (non personnalisable) |
| Comptes | Création, modification, suppression contrôlée, types, soldes, historique, devise, archivage, recherche | **Cassé** (API Account) |
| Transactions | CRUD, revenus/dépenses/virements, catégories, sous-catégories, pièces jointes, recherche, filtres, récurrences, import CSV, cohérence comptable | Présent (sous-catégories à vérifier) |
| Budgets | Mensuels, personnalisés, limites, cumul, disponible, alertes, historique, comparaison | Présent (comparaison à vérifier) |
| Épargne | Objectifs multiples, cible, progression, dates, contributions | Présent |
| Statistiques | Évolutions, répartition, comparaisons mensuelles/annuelles, tendances, rapports exportables | Présent |
| Documents | Import, classement, association aux transactions, prévisualisation, protection, sauvegarde | Partiel |
| Organisation | Notes, listes, rappels, espaces | Absent |
| Appareils | Liste, autorisations, historique, révocation | Partiel (modèle seul) |
| Synchronisation | Wi-Fi local Mac ↔ Android, appairage temporaire à usage unique, chiffrement, anti-rejeu, conflits, journal | Partiel, sans transport ; **bloqué par D8** |
| IA KALIX (analyse locale) | Analyses à partir des données autorisées ; moteur déterministe source de vérité | Outils déterministes présents ; LLM non intégré |
| Banque KALIX (préparation) | Import manuel CSV/XLSX/OFX/CAMT ; fournisseurs plus tard | Import présent ; fournisseurs cassés |
| Sécurité | PIN, biométrie, chiffrement, sauvegardes | Présent avec faiblesses (SECURITY.md) |
| Modules | Identité, permissions, dépendances, services, événements, paramètres, ressources, état | Noyau présent, non branché ; permissions/événements typés absents |
| Questionnaire | Pseudonyme, région, langue, fuseau, devise, appareils, objectifs, espaces, préférences ; progressif ; centre de configuration ; espaces actifs par défaut | Deux implémentations non reliées |

## Exigences transverses
- Local-first, hors ligne, aucun compte obligatoire.
- Interface Android native mobile (navigation basse, gestes), desktop avec survol et raccourcis.
- Thème : noir profond, anthracite, blanc, gris clair, or discret ; Outfit / Work Sans / Fira Code (polices non encore embarquées).
- Respect de la réduction des animations (déjà relié à `MediaQuery.disableAnimations`), accessibilité, échelle de texte.
- Logo prisme : `assets/kalix_icon.png` 1024×1024 (vérifié).
- Aucun prix, aucune donnée fictive présentée comme réelle.

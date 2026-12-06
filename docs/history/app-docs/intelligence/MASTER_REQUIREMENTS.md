# MASTER_REQUIREMENTS.md

## Fonctionnelles
- Gestion multi‑comptes (courant, épargne, espèces, autres).
- Transactions : création, modification, suppression, recherche, filtres, import CSV.
- Budgets mensuels et par catégorie, avec suivi en temps réel.
- Objectifs d’épargne, alertes de dépassement.
- Tableau de bord personnalisable affichant solde total, revenu/dépense du mois, graphique d’évolution, dernières transactions.
- Transferts entre comptes (historique distinct).
- Sauvegarde/restauration chiffrée des données locales.

## Non‑fonctionnelles
- **Local‑first** : aucune dépendance serveur obligatoire.
- Confidentialité : chiffrement SQLite via SQLCipher.
- Montants stockés en centimes (entiers).
- Interface premium, thème sombre/clair, design system partagé.
- Multi‑plateforme (Android, iOS, macOS, Windows, Linux).
- Accessibilité, performances fluides, faibles consommations CPU/mémoire.

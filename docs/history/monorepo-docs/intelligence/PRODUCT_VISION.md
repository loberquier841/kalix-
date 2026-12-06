# PRODUCT_VISION.md — Vision produit KALIX

## Vision centrale

> **KALIX est un centre de gestion financière personnel, premium, complet, fiable et multiplateforme.**
>
> Ce n'est pas un simple gestionnaire de dépenses. C'est un véritable copilote financier qui aide l'utilisateur à comprendre son argent, planifier son avenir, et prendre de meilleures décisions — le tout en gardant le contrôle total de ses données.

## Identité de marque

| Élément | Définition |
|---------|------------|
| **Nom public** | KALIX |
| **Ancien nom** | TENΛ Budget (ne plus utiliser) |
| **TENΛ AI** | Projet futur indépendant, distinct de KALIX |
| **Palette** | Noir profond (#0A0A0A), Blanc (#FFFFFF), Gris neutres, Or subtil (#C9A84C) |
| **Ton** | Élégant, naturel, confiant, respectueux |
| **Langue** | Français (priorité), anglais (secondaire) |

## Philosophie fondatrice

### Local-first — Vraiment
- **Fonctionnement hors ligne complet** : L'utilisateur gère ses finances sans connexion
- **Pas de compte central obligatoire** : Pas d'inscription forcée pour utiliser l'app
- **Pas de serveur central obligatoire** : Les données vivent sur l'appareil
- **Confidentialité par conception** : Aucune télémétrie, aucun tracking, aucune vente de données

### Honnêteté technique
- **Pas de fausses fonctionnalités** : Si ça n'existe pas, l'interface le dit
- **Pas de fausses statistiques** : Pas de graphiques décoratifs sans données réelles
- **Pas de dépendances payantes inutiles** : Privilégier le code existant, l'open source, le natif
- **Réutilisation intelligente** : Ne pas réinventer, adapter l'existant

### Qualité premium
- **Interface cohérente** sur toutes les plateformes (pas d'étirement mobile→desktop)
- **Animations fluides** (60fps/120fps), micro-interactions soignées
- **Accessibilité** : Contraste, tailles cibles, navigation clavier, lecteurs d'écran
- **Performance** : Démarrage < 1s, navigation instantanée, scroll fluide

## Parcours utilisateur cible (Version personnelle)

```
Accueil → Questionnaire d'accueil → Profil local chiffré
    → Personnalisation Dashboard (états explicites selon données)
    → Comptes (courants, épargne, espèces, autres)
    → Transactions (revenus/dépenses, récurrentes, transferts)
    → Catégories & sous-catégories (hiérarchie flexible)
    → Budgets (mensuels/annuels, par catégorie, par personne)
    → Objectifs d'épargne (projets, délais, versements)
    → Dashboard unifié (solde, prévisions, alertes, graphiques)
    → Import/Export (CSV, Excel, OFX, PDF)
    → Sauvegarde/Restauration (chiffrée, locale, cloud optionnel)
    → Documents justificatifs (photos, PDF, métadonnées)
    → Banque (lecture seule, consentement, déduplication) — FUTUR
    → Simulations (scénarios isolés, jamais données réelles)
    → Rapports (mensuels, annuels, personnalisés)
    → Notifications/Alertes (seuils, échéances, anomalies)
    → TENΛ Assistant (local d'abord, cloud optionnel) — FUTUR
```

## Segmentation produit (Roadmap)

| Phase | Segment | État |
|-------|---------|------|
| **1** | **Personnelle** (Core complet, local-first) | 🔄 En cours |
| **2** | **Offres réelles** (Free, Plus, Pro, Premium, Premium+) | 📋 Planifié |
| **3** | **Commercialisation** (Site .com, stores, téléchargements) | 📋 Planifié |
| **4** | **IA progressive** (Assistant local, Autopilot validé) | 📋 Planifié |
| **5** | **TENΛ AI** (Projet ambitieux distinct) | 📋 Futur |
| **6** | **Famille** (Membres, permissions, dépenses partagées) | 📋 Après v1 |
| **7** | **Entreprise** (Multi-entités, comptabilité, exports) | 📋 Après Famille |

## Principes de décision produit

1. **Utilité > Impression** : Chaque fonctionnalité doit résoudre un vrai problème utilisateur
2. **Faisabilité > Ambition** : Préférer livrer petit et bien que grand et cassé
3. **Confidentialité > Commodité** : Jamais de compromis sur la propriété des données
4. **Cohérence > Vitesse** : Design system unique, pas d'exceptions par plateforme
5. **Honnêteté > Marketing** : Pas de faux dashboards, pas de fausses promesses

## Métriques de succès (Version personnelle v1)

- [ ] App compile et tourne sur **6 plateformes** (Android, iOS, macOS, Windows, Linux, Web)
- [ ] **Zéro donnée de démo** dans les parcours utilisateur réels
- [ ] **Sauvegarde/restauration** testée et fiable (chiffrée, sans écrasement)
- [ ] **Import bancaire** mock → réel (après choix partenaire autorisé)
- [ ] **Performance** : < 100ms filtre 1000 tx, < 200ms recherche 5000 tx
- [ ] **Accessibilité** : Audit WCAG 2.1 AA passé
- [ ] **Tests** : > 80% couverture Core, tests d'intégration critiques passants
- [ ] **Documentation** : Utilisateur + technique à jour
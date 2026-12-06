# MASTER_REQUIREMENTS.md — Exigences maîtresses KALIX

## Exigences fonctionnelles — Gestion financière fondamentale

### Comptes
- [ ] Types : Courant, Épargne, Espèces, Investissement, Crypto, Autre
- [ ] Multi-devises (base + affichage converti)
- [ ] Solde initial, solde courant, dernière sync
- [ ] Archivage (soft delete), restauration
- [ ] Ordre d'affichage personnalisable

### Transactions
- [ ] Revenus / Dépenses / Transferts (entre comptes)
- [ ] Montants en **centimes entiers** (Int64), jamais float
- [ ] Date, libellé, catégorie, sous-catégorie, compte source/cible
- [ ] Pièces jointes (photos, PDF, métadonnées EXIF)
- [ ] Récurrence : Quotidien, Hebdomadaire, Mensuel, Annuel, Personnalisé (RRULE)
- [ ] Transferts : Détection auto (même montant, dates proches, comptes opposés)
- [ ] Recherche full-text (libellé, notes, catégorie)
- [ ] Filtres combinables : période, comptes, catégories, montants min/max, type, personne, tags
- [ ] Tri : date, montant, catégorie, libellé
- [ ] Pagination / défilement infini
- [ ] Soft delete + corbeille (restauration 30j)

### Catégories
- [ ] Hiérarchie 2 niveaux (Catégorie → Sous-catégories)
- [ ] Couleurs, icônes personnalisables
- [ ] Budgets par catégorie
- [ ] Règles d'auto-catégorisation (mots-clés, montants, comptes)
- [ ] Catégories système (non supprimables) + personnalisées

### Historique & Recherche
- [ ] Vue chronologique groupée par jour/semaine/mois
- [ ] Recherche avancée (8+ filtres combinables)
- [ ] Export résultats recherche
- [ ] Statistiques rapides sur sélection

### Import / Export
- [ ] **Import** : CSV (multi-encodage), Excel (.xlsx multi-feuilles), OFX, CAMT.053
- [ ] Pipeline 11 étapes : Sélection → Analyse → Détection → Résumé → Corrections → Doublons → Comparaison → Aperçu → Validation → Import → Rapport
- [ ] Détection doublons : Hash exact (date|montant|libellé) + Probable (fuzzy)
- [ ] **Export** : CSV, Excel (multi-onglets), PDF (rapports formatés)
- [ ] Vérification totaux (somme centimes = total affiché)

### Documents / Justificatifs
- [ ] Stockage **hors base** (fichiers + métadonnées en base)
- [ ] Chemins relatifs, portable (backup/restore)
- [ ] Types : Photo ticket, Facture PDF, Relevé bancaire, Autre
- [ ] OCR local (optionnel, futur) — Tesseract/ML Kit on-device
- [ ] Lien transaction ↔ document (1:N)

## Exigences fonctionnelles — Pilotage financier

### Dashboard personnalisable
- [ ] Widgets : Solde total, Par compte, Budget du mois, Objectifs, Prévisions, Graphiques, Alertes, Transactions récentes
- [ ] Grille responsive (mobile: 1 col, tablette: 2, desktop: 3-4)
- [ ] États explicites : Vide, Données partielles, Complet
- [ ] Personnalisation : Afficher/masquer, réorganiser, tailles

### Budgets
- [ ] Mensuels / Annuels / Personnalisés (période libre)
- [ ] Par catégorie / Sous-catégorie / Compte / Personne
- [ ] Alertes seuils : 50%, 75%, 90%, 100%, Dépassement
- [ ] Report solde non utilisé (optionnel)
- [ ] Budgets récurrents (copie mois suivant + ajustement)

### Objectifs d'épargne
- [ ] Nom, montant cible, date cible, compte lié
- [ ] Versements programmés / libres
- [ ] Progression visuelle, projection date atteinte
- [ ] Priorisation (ordre d'affichage)
- [ ] Simulation "Et si j'augmente de X€/mois ?"

### Prévisions de trésorerie
- [ ] Horizon : 30j, 90j, 180j, 365j
- [ ] Basé sur : Solde actuel + Récurrences confirmées + Moyennes historiques + Budgets
- [ ] Scénarios : Optimiste / Réaliste / Pessimiste
- [ ] Alertes : Solde prévisionnel < seuil, échéance importante

### Graphiques & Analyses
- [ ] Évolution soldes (ligne, aires)
- [ ] Répartition dépenses (camembert, anneau, barres empilées)
- [ ] Comparaison périodes (M/M, A/A, Personnalisé)
- [ ] Top catégories, Top marchands, Évolution par catégorie
- [ ] Détection variations inhabituelles (écart > 2σ ou > 50% vs moyenne)
- [ ] Export images (PNG/SVG) + données (CSV)

### Alertes & Notifications
- [ ] Seuils budget, Solde bas, Échéances récurrentes, Objectifs à risque
- [ ] Anomalies : Doublon détecté, Montant inhabituel, Catégorie non affectée
- [ ] Canaux : In-app, Push (mobile/desktop), Email (optionnel, futur)
- [ ] Gestion : Lu/Non lu, Snooze, Désactiver par type

### Calendrier financier
- [ ] Vue mensuelle : Revenus (vert), Dépenses (rouge), Transferts (bleu), Récurrences
- [ ] Navigation clavier/swipe
- [ ] Création rapide transaction depuis calendrier
- [ ] Synchronisation optionnelle CalDAV (futur)

## Exigences fonctionnelles — Avancées (à étudier/prioriser)

| Fonctionnalité | Utilité | Faisabilité | Confidentialité | Coût | Complexité | Priorité |
|----------------|---------|-------------|-----------------|------|------------|----------|
| Abonnements détection auto | Haute | Moyenne | Locale possible | Faible | Moyenne | P1 |
| Doublons import (hash + fuzzy) | Haute | Haute | Locale | Faible | Faible | P0 |
| OCR justificatifs local | Moyenne | Moyenne | **Locale requise** | Moyenne | Haute | P2 |
| Assistant catégorisation ML | Moyenne | Moyenne | Locale (CoreML/TFLite) | Moyenne | Haute | P2 |
| Prévisions ML historique | Haute | Moyenne | Locale | Faible | Moyenne | P1 |
| Simulations budgets | Haute | Haute | Locale | Faible | Faible | P1 |
| Rapports exportables PDF/Excel | Haute | Haute | Locale | Faible | Faible | P0 |
| Multi-devises (taux manuels/auto) | Moyenne | Moyenne | Locale | Faible | Moyenne | P2 |
| Dépenses partagées (groupe) | Moyenne | Haute | Locale + sync optionnelle | Moyenne | Moyenne | P3 (Famille) |
| Objectifs/projets financiers | Haute | Haute | Locale | Faible | Faible | P1 |
| Widgets système (iOS/Android) | Moyenne | Haute | Locale | Faible | Moyenne | P2 |
| Automatisations locales (règles) | Moyenne | Moyenne | Locale | Faible | Moyenne | P2 |
| Notifications intelligentes | Haute | Haute | Locale | Faible | Faible | P1 |

## Exigences non-fonctionnelles

### Performance
- Démarrage à froid < 1s (mobile), < 2s (desktop)
- Navigation entre écrans < 100ms
- Filtrage 1000 transactions < 50ms
- Recherche full-text 5000 transactions < 200ms
- Sync arrière-plan < 5s (1000 items)
- Build size < 50MB (mobile), < 100MB (desktop)

### Sécurité & Confidentialité
- **Chiffrement au repos** : AES-256-GCM (Web: WebCrypto, Flutter: SQLCipher/FlutterSecureStorage)
- **Clé dérivée** : PBKDF2/Argon2 depuis phrase secrète utilisateur (jamais stockée)
- **Phrase oubliée = données perdues** (pas de backdoor)
- **Pas de secrets en base** : Tokens bancaires, clés API → Secure Enclave/Keystore
- **Isolation familyId** : 100% des requêtes filtrées par familyId
- **Soft delete** : isDeleted + deletedAt, jamais suppression physique sans confirmation owner
- **RGPD** : Export complet, Anonymisation 30j, Suppression définitive encadrée

### Fiabilité
- Migrations base de données : Versionnées, réversibles, testées
- Sauvegarde : Atomique, vérifiée (checksum), restaurable sur autre appareil
- Gestion erreurs : Try/catch explicites, messages utilisateur clairs, logs développeur
- Mode dégradé : Fonctionne sans réseau, sync différée

### Accessibilité (WCAG 2.1 AA)
- Contraste ≥ 4.5:1 (texte), ≥ 3:1 (UI)
- Tailles cibles ≥ 44×44pt (mobile), ≥ 32×32pt (desktop)
- Navigation clavier complète (Tab, Enter, Échap, Flèches)
- Lecteurs d'écran : Labels, rôles, états ARIA
- Redimensionnement texte jusqu'à 200% sans perte fonctionnelle
- Réduction animations (prefers-reduced-motion)

### Multiplateforme
| Plateforme | Framework | Build | Test CI | Distribution |
|------------|-----------|-------|---------|--------------|
| Android | Flutter | ✅ | 🔄 | Play Store / APK direct |
| iOS | Flutter | 🔄 (Mac requis) | 🔄 | TestFlight / App Store |
| macOS | Flutter | ✅ | 🔄 | DMG / Mac App Store |
| Windows | Flutter | 🔄 (Windows requis) | 🔄 | MSIX / Installeur |
| Linux | Flutter | ✅ | 🔄 | AppImage / Flatpak / Snap |
| Web PWA | Next.js | ✅ | ✅ | Vercel / Static export |

### Qualité code
- **TypeScript strict** : `strict: true`, `noUncheckedIndexedAccess`
- **Dart analysis** : `flutter_lints` + règles projet
- **Tests** : Unitaires (>80% Core), Intégration (parcours critiques), E2E (Playwright)
- **Lint/Format** : Prettier (TS), `dart format` (Dart), ESLint + Dart Analyze en CI
- **Commits** : Conventional Commits, pas de push direct sur main
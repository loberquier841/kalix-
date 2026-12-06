# KALIX — Étude technique IA et Banque

Date : 22 novembre 2026

## 1. Audit des services existants

- `InsightService` : génère des conseils déterministes à partir des transactions et d'un `PeriodReport`. Aucune donnée inventée.
- `ReportService` : calcule bilan, dépenses par catégorie, moyenne quotidienne. Source des chiffres.
- `AiPage` : affiche les analyses déterministes réelles (`AiAnalysisService`) ; un fournisseur Gemini optionnel et consent-based existe, aucun modèle local exécutable n'est intégré.
- `BankingPage` / `RemoteBankService` : connexion bancaire optionnelle, read-only, via un connecteur GoCardless auto-hébergé configuré explicitement. Powens et Enable Banking restent « En préparation ». Aucun secret bancaire n'est stocké dans Flutter.
- `DatabaseService` : SQLite, montants en centimes, chiffrement applicatif, migrations versionnées (schéma 15).
- `ImportService` / `StatementImportService` / `XlsxImportService` : CSV, relevés texte OFX/QIF/CAMT convertis, et XLSX converti feuille par feuille après choix explicite. Aucun import silencieux.

Conclusion : le moteur IA déterministe reste la source de vérité ; aucun LLM local réel n'est installé. La banque n'est pas un mock : elle est optionnelle, consentie et repose sur un connecteur externe que la personne héberge. Aucune fausse connexion n'est présentée comme réelle.

## 2. IA KALIX — Architecture proposée

### Principe
- Moteur déterministe KALIX = source de vérité pour tous les calculs.
- Modèle local optionnel = interprétation et explication, jamais inventeur de données.
- Fonctionnement hors ligne après téléchargement du modèle.
- Aucune transmission automatique des données financières.

### Comparaison modèles
| Modèle | Taille | Forces | Limites |
|---|---|---|---|
| Gemma 3 1B | ~1B params | Bonne qualité d'instruction, multilingue correct | Mémoire plus élevée, temps de réponse moyen |
| Qwen 0.6B | ~0.6B params | Très léger, rapide, faible RAM | Français moins naturel, plus d'hallucinations |

Décision recommandée : commencer par Qwen 0.6B pour la légèreté, avec option Gemma 3 1B pour la qualité, sélectionnable par l'utilisateur. Tester les deux sur des prompts financiers français avant choix final.

### Moteur d'inférence
- Option Flutter : `llama_cpp_dart` (wrapper llama.cpp) ou `flutter_gemma` selon disponibilité.
- Formats : GGUF quantisé (Q4_K_M) pour réduire la mémoire.
- Téléchargement : manuel, avec hash SHA-256, stockage dans le répertoire de l'app, suppression possible.

### Capacités
- Répondre aux questions sur dépenses/revenus (via données agrégées).
- Analyser les transactions (catégories, tendances).
- Expliquer les évolutions du budget.
- Identifier les dépenses récurrentes.
- Proposer des catégories (suggestion, confirmation requise).
- Aider à préparer des budgets.
- Analyser les objectifs.
- Produire des prévisions explicables (basées sur le moteur déterministe).
- Générer des rapports compréhensibles.

### Sécurité
- Aucune donnée financière brute envoyée au modèle cloud.
- Toute modification financière exige une confirmation explicite.
- Modèle désactivable/supprimable.
- Indication claire si le modèle n'est pas disponible.

## 3. BANQUE KALIX — Architecture proposée

### Fournisseurs à évaluer
- Powens (ex-Budget Insight) : couverture FR/EU large, AISP agréé.
- Enable Banking : couverture EU, API standard.
- GoCardless Bank Account Data : couverture EU, gratuit jusqu'à certaines limites.
- Autres : Tink, Plaid (selon conditions).

### Comparaison (à vérifier contractuellement)
| Critère | Powens | Enable Banking | GoCardless |
|---|---|---|---|
| Banques FR | Large | Moyenne | Large |
| Banques EU | Oui | Oui | Oui |
| Comptes pro | Oui | Selon banque | Selon banque |
| Historique | 90j-2ans | Variable | Variable |
| Synchro | Périodique (selon banque) | Périodique | Périodique |
| Prix | Contrat requis | Freemium | Freemium avec limites |
| Réglementaire | AISP agréé ACPR | AISP agréé | AISP agréé |

### Architecture
- Lecture seule par défaut. Aucun virement/paiement automatique.
- Consentement officiel (OAuth) via le fournisseur.
- Relais serveur minimal : secrets/callbacks uniquement, pas de stockage de données bancaires.
- Import automatique des comptes et transactions.
- Synchronisation périodique avec détection des doublons (hash exact + fuzzy).
- Catégorisation automatique (suggestion, confirmation).
- Gestion des reconnexions et révocation du consentement.
- Affichage de la date de dernière synchronisation.
- Import CSV en solution de secours.

### Réglementaire
- Accès professionnel aux données de compte en France relève du régime AISP/PSIC.
- Vérifier statut ACPR et contrats avant activation.
- Ne contourner aucune restriction.

## 4. Ce qui est gratuit / payant / infra / hors ligne

| Élément | Gratuit | Payant/Contrat | Infra | Hors ligne |
|---|---|---|---|---|
| Moteur déterministe KALIX | Oui | Non | Non | Oui |
| IA locale (modèle + inférence) | Non implémentée | Pas de modèle embarqué | Non | N/A |
| Gemini optionnel | Non | Clé API + consentement requis | Réseau requis | Non |
| Import CSV/XLSX/OFX/QIF/CAMT | Oui | Non | Non | Oui |
| Banque AISP GoCardless | Oui si connecteur auto-hébergé | Contrat fournisseur requis | Connecteur distant requis | Non (réseau requis) |
| Sauvegarde portable chiffrée | Oui | Non | Non | Oui |

## 5. Phases proposées

1. IA : intégrer un moteur d'inférence local réel (ONNX/TFLite/llama.cpp) avant d'afficher un statut « prêt » ; garder le moteur déterministe comme source de vérité.
2. Banque : conserver le flux GoCardless read-only existant, ajouter un retour deep-link optionnel et brancher Powens/Enable Banking uniquement avec un connecteur réel.
3. Sécurité : maintenir consentement explicite, révocation et absence de secrets dans le client ; tester le renouvellement et la révocation de bout en bout.
4. Documentation : distinguer explicitement opérationnel, optionnel et en préparation.

## 6. Risques

- Modèles locaux peuvent halluciner : toujours valider les chiffres via le moteur déterministe.
- Intégration bancaire nécessite un partenaire agréé : ne pas simuler.
- Mémoire/CPU sur appareils modestes : tester avant déploiement.

## 7. Livrable immédiat

- Étude technique et architecture (ce document).
- Aucune fonctionnalité non opérationnelle n'est présentée comme terminée.
- Prochaine étape : implémenter l'IA locale (moteur + modèle) en mode opt-in.
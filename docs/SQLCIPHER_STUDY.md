# Étude : chiffrer toute la base avec SQLCipher

Rédigée le 2026-12-16. **Étude seulement : rien n'est implémenté, aucune donnée n'a été migrée.** La décision appartient à Loïs.

## Ce qui existe aujourd'hui
Chiffrement champ par champ (AES-256-GCM, `CryptoService`). Le fichier SQLite lui-même n'est pas chiffré.

## Ce que ça laisse visible à qui copie le fichier
- la structure : tables, nombre de lignes, identifiants, liens entre lignes ;
- les colonnes laissées en clair volontairement ou non, par exemple `type`, `currency`, `frequency`, les horodatages `created_at` / `updated_at`, les mots-clés et catégories de `category_rules` ;
- tout oubli futur : une nouvelle colonne est en clair tant que personne ne pense à la chiffrer (cas trouvé le 2026-12-16 : les conversations IA, corrigé).

## Ce que SQLCipher apporterait
Le fichier entier est chiffré : un oubli de colonne ne fuit plus. Il ne protège pas contre un logiciel espion actif sur l'appareil déverrouillé.

## Ce que ça coûte
| Plateforme | Aujourd'hui | À faire |
|---|---|---|
| Android | `sqflite` | changer de paquet (par ex. `sqflite_sqlcipher`), vérifier taille et compatibilité |
| macOS | `sqflite_common_ffi` + SQLite du système | embarquer une bibliothèque SQLCipher, signer, tester le bac à sable |
| Windows | `sqflite_common_ffi` + `winsqlite3` | embarquer une DLL SQLCipher dans l'installateur |
| Web | SQLite WebAssembly | pas de solution directe : garder le chiffrement par champ |

## Risques
1. **Perte de données** si la conversion du fichier est interrompue ou si la clé est perdue.
2. Deux chemins à maintenir tant que le web reste en chiffrement par champ.
3. Retour en arrière impossible pour une ancienne version de l'app.

## Procédure minimale si c'est décidé
1. Sauvegarde portable obligatoire et vérifiée avant conversion.
2. Conversion vers un **nouveau** fichier (`sqlcipher_export`), l'ancien reste intact.
3. Comparaison : nombre de lignes par table, soldes de chaque compte.
4. Bascule seulement si tout concorde ; ancien fichier conservé jusqu'à confirmation.
5. Essais sur une copie de vraies données, plateforme par plateforme.

## Recommandation
**Pas maintenant.** Le gain est réel mais modéré, le risque porte sur toutes les données, et il faut le tester sur appareils. À reprendre après les essais réels Mac + Android, en commençant par une seule plateforme. Le chiffrement par champ reste en place dans tous les cas.

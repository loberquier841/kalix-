import 'package:flutter/material.dart';

import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/transaction_rule_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Règles de catégorisation automatique (catalogue KALIX-F13501–13550).
///
/// Liste les règles système (fixes, non supprimables) et les règles apprises
/// localement à partir des corrections manuelles de l'utilisateur, avec la
/// possibilité de supprimer ces dernières. `TransactionRuleService.learnFromCorrection`
/// existait déjà mais n'était jamais appelé avant le 2026-12-14 : aucune règle
/// n'était donc jamais réellement apprise.
class CategoryRulesPage extends StatefulWidget {
  const CategoryRulesPage({super.key});

  @override
  State<CategoryRulesPage> createState() => _CategoryRulesPageState();
}

class _CategoryRulesPageState extends State<CategoryRulesPage> {
  final _db = DatabaseService.instance;
  bool _loading = true;
  List<TransactionRule> _learned = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows = await _db.getCategoryRules(userId: AppScope.activeUserId);
    if (!mounted) return;
    setState(() {
      _learned = rows;
      _loading = false;
    });
  }

  Future<void> _delete(TransactionRule rule) async {
    await _db.deleteCategoryRuleByContent(rule.keywords, rule.category,
        userId: AppScope.activeUserId);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Règle supprimée.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Règles de catégorisation')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 860),
                child: ListView(
                  padding: const EdgeInsets.all(TenaSpacing.lg),
                  children: [
                    const Text(
                      'Chaque fois que vous changez manuellement la catégorie '
                      'd’une transaction, KALIX mémorise une règle locale pour '
                      'reconnaître des opérations similaires à l’avenir — '
                      'sans aucun envoi à distance.',
                      style: TextStyle(
                        fontSize: 13,
                        color: TenaColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: TenaSpacing.xl),
                    Text(
                      'Règles apprises (${_learned.length})',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: TenaSpacing.sm),
                    if (_learned.isEmpty)
                      TenaCard(
                        child: const Text(
                          'Aucune règle apprise pour l’instant. Corrigez la '
                          'catégorie d’une transaction pour en créer une.',
                          style: TextStyle(color: TenaColors.textSecondary),
                        ),
                      )
                    else
                      ..._learned.map(
                        (rule) => Padding(
                          padding: const EdgeInsets.only(bottom: TenaSpacing.sm),
                          child: TenaCard(
                            child: Row(
                              children: [
                                const Icon(Icons.auto_awesome_outlined, size: 18),
                                const SizedBox(width: TenaSpacing.sm),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        rule.category,
                                        style: const TextStyle(fontWeight: FontWeight.w700),
                                      ),
                                      Text(
                                        rule.keywords.join(', '),
                                        style: const TextStyle(
                                          fontSize: 12.5,
                                          color: TenaColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Supprimer cette règle',
                                  icon: const Icon(Icons.delete_outline, size: 20),
                                  onPressed: () => _delete(rule),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: TenaSpacing.xl),
                    const Text(
                      'Règles système (fixes)',
                      style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                    const SizedBox(height: TenaSpacing.sm),
                    ...TransactionRuleService.defaultRules.map(
                      (rule) => Padding(
                        padding: const EdgeInsets.only(bottom: TenaSpacing.sm),
                        child: TenaCard(
                          child: Row(
                            children: [
                              const Icon(Icons.lock_outline, size: 18, color: TenaColors.textSecondary),
                              const SizedBox(width: TenaSpacing.sm),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      rule.category,
                                      style: const TextStyle(fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      rule.keywords.join(', '),
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: TenaColors.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}

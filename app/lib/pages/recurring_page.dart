import '../services/budget_insights.dart';
import '../theme/tena_theme.dart';
import '../models/money.dart';
import '../theme/tena_theme.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';

import '../models/account.dart';
import '../models/category.dart';
import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import '../services/account_service.dart';
import '../services/app_scope.dart';
import '../services/category_repository.dart';
import '../services/database_service.dart';
import '../services/recurring_rule_service.dart';
import '../services/subscription_suggestion_service.dart';

class _RuleDraft {
  final String name;
  final int amountCents;
  final String category;
  final String description;
  final TransactionType type;
  final RecurrenceFrequency frequency;
  final DateTime startDate;
  final int? dayOfMonth;
  final int? dayOfWeek;
  final bool isActive;
  final String accountId;
  final String? toAccountId;

  const _RuleDraft({
    required this.name,
    required this.amountCents,
    required this.category,
    required this.description,
    required this.type,
    required this.frequency,
    required this.startDate,
    this.dayOfMonth,
    this.dayOfWeek,
    this.isActive = true,
    this.accountId = 'default',
    this.toAccountId,
  });
}

class RecurringPage extends StatefulWidget {
  const RecurringPage({super.key});

  @override
  State<RecurringPage> createState() => _RecurringPageState();
}

class _RecurringPageState extends State<RecurringPage> {
  List<RecurringTransaction> _rules = [];
  List<Category> _categories = [];
  List<Account> _accounts = [];
  bool _loading = true;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final rules = await RecurringRuleService.instance
        .getRules(userId: AppScope.activeUserId);
    final categories = await CategoryRepository.instance
        .getCategories(userId: AppScope.activeUserId);
    final accounts =
        await AccountService.getAccounts(userId: AppScope.activeUserId);
    if (!mounted) return;
    setState(() {
      _rules = rules;
      _categories = categories;
      _accounts = accounts;
      _loading = false;
    });
  }

  Future<void> _findSubscriptions() async {
    final userId = AppScope.activeUserId;
    final suggestions = SubscriptionSuggestionService.suggest(
      transactions:
          await DatabaseService.instance.getTransactions(userId: userId),
      rules: await RecurringRuleService.instance.getRules(userId: userId),
      now: DateTime.now(),
    );
    if (!mounted) return;
    String date(DateTime d) => '${d.day.toString().padLeft(2, '0')}/'
        '${d.month.toString().padLeft(2, '0')}/${d.year}';
    final added = <SubscriptionSuggestion>{};
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Abonnements repérés'),
          content: SizedBox(
            width: 480,
            child: suggestions.isEmpty
                ? const Text('Aucun nouvel abonnement repéré. Il faut au moins '
                    'deux paiements semblables, sur deux mois différents.')
                : SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text('Une fois ajouté, KALIX crée la dépense tout '
                            'seul à chaque échéance. Si tu importes aussi tes '
                            'relevés bancaires, elle apparaîtrait deux fois.'),
                        for (final s in suggestions)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            title: Text(s.name),
                            subtitle: Text('${_formatAmount(s.amountCents)} · '
                                '${s.frequency.label} · prochaine le '
                                '${date(s.nextDate)}'),
                            trailing: added.contains(s)
                                ? const Icon(Icons.check)
                                : IconButton(
                                    tooltip: 'Ajouter',
                                    icon: const Icon(Icons.add_circle_outline),
                                    onPressed: () async {
                                      setDialogState(() => added.add(s));
                                      await RecurringRuleService.instance.add(
                                        name: s.name,
                                        amountCents: s.amountCents,
                                        category: s.category,
                                        type: TransactionType.expense,
                                        frequency: s.frequency,
                                        startDate: s.nextDate,
                                        dayOfMonth: s.frequency ==
                                                RecurrenceFrequency.weekly
                                            ? null
                                            : s.nextDate.day,
                                        dayOfWeek: s.frequency ==
                                                RecurrenceFrequency.weekly
                                            ? s.nextDate.weekday
                                            : null,
                                        userId: userId,
                                      );
                                    },
                                  ),
                          ),
                      ],
                    ),
                  ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
          ],
        ),
      ),
    );
    if (mounted) await _load();
  }

  Future<void> _generateDue() async {
    setState(() => _generating = true);
    final created = await RecurringRuleService.instance
        .generateDue(userId: AppScope.activeUserId);
    await _load();
    if (!mounted) return;
    setState(() => _generating = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(created == 0
            ? 'Aucune nouvelle échéance à générer.'
            : '$created transaction(s) générée(s).'),
      ),
    );
  }

  Future<_RuleDraft?> _showEditor({RecurringTransaction? existing}) {
    final nameController = TextEditingController(text: existing?.name ?? '');
    final amountController = TextEditingController(
      text: existing == null
          ? ''
          : (existing.amountCents / 100).toStringAsFixed(2),
    );
    final descriptionController =
        TextEditingController(text: existing?.description ?? '');
    var type = existing?.type ?? TransactionType.expense;
    var frequency = existing?.frequency ?? RecurrenceFrequency.monthly;
    var category = existing?.category ??
        (_categories.isNotEmpty ? _categories.first.name : 'Autres');
    var startDate = existing?.startDate ?? DateTime.now();
    var isActive = existing?.isActive ?? true;
    var toAccountId = existing?.transferAccountId;
    var accountId = _accounts.any((a) => a.id == existing?.accountId)
        ? existing!.accountId
        : (_accounts.isNotEmpty ? _accounts.first.id : 'default');
    final dayController = TextEditingController(
      text: existing?.dayOfMonth?.toString() ?? '1',
    );

    return showDialog<_RuleDraft>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(existing == null
                  ? 'Nouvelle récurrence'
                  : 'Modifier la récurrence'),
              content: SizedBox(
                width: 480,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: nameController,
                        autofocus: true,
                        decoration: const InputDecoration(
                          labelText: 'Nom',
                          hintText: 'Ex. Loyer',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Montant (€)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<TransactionType>(
                        initialValue: type,
                        decoration: const InputDecoration(
                          labelText: 'Type',
                          border: OutlineInputBorder(),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: TransactionType.expense,
                            child: Text('Dépense'),
                          ),
                          DropdownMenuItem(
                            value: TransactionType.income,
                            child: Text('Revenu'),
                          ),
                          DropdownMenuItem(
                            value: TransactionType.transfer,
                            child: Text('Transfert'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => type = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _categories.any(
                                (c) => c.name == category)
                            ? category
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Catégorie',
                          border: OutlineInputBorder(),
                        ),
                        items: _categories
                            .map((c) => DropdownMenuItem(
                                  value: c.name,
                                  child: Text(c.name),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => category = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _accounts.any((a) => a.id == accountId)
                            ? accountId
                            : null,
                        decoration: const InputDecoration(
                          labelText: 'Compte',
                          border: OutlineInputBorder(),
                        ),
                        items: _accounts
                            .map((a) => DropdownMenuItem(
                                  value: a.id,
                                  child: Text(a.name),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => accountId = value);
                          }
                        },
                      ),
                      if (type == TransactionType.transfer) ...[
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('vers-$accountId'),
                          initialValue: _accounts.any((a) =>
                                  a.id == toAccountId && a.id != accountId)
                              ? toAccountId
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Vers le compte',
                            border: OutlineInputBorder(),
                          ),
                          items: _accounts
                              .where((a) => a.id != accountId)
                              .map((a) => DropdownMenuItem(
                                    value: a.id,
                                    child: Text(a.name),
                                  ))
                              .toList(),
                          onChanged: (value) =>
                              setDialogState(() => toAccountId = value),
                        ),
                      ],
                      if (_accounts.any((a) =>
                          a.id == accountId && a.isLockedAt(DateTime.now())))
                        Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            'Compte à terme avant son échéance : un retrait '
                            'peut être refusé ou pénalisé par ta banque.',
                            style: TextStyle(
                                color: TenaColors.warning, fontSize: 12),
                          ),
                        ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<RecurrenceFrequency>(
                        initialValue: frequency,
                        decoration: const InputDecoration(
                          labelText: 'Fréquence',
                          border: OutlineInputBorder(),
                        ),
                        items: RecurrenceFrequency.values
                            .map((f) => DropdownMenuItem(
                                  value: f,
                                  child: Text(f.label),
                                ))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setDialogState(() => frequency = value);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDatePicker(
                                  context: context,
                                  initialDate: startDate,
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime(2100),
                                );
                                if (picked != null) {
                                  setDialogState(() => startDate = picked);
                                }
                              },
                              icon: const Icon(Icons.event),
                              label: Text(
                                'Début : ${startDate.day.toString().padLeft(2, '0')}/'
                                '${startDate.month.toString().padLeft(2, '0')}/'
                                '${startDate.year}',
                              ),
                            ),
                          ),
                          if (frequency == RecurrenceFrequency.monthly ||
                              frequency == RecurrenceFrequency.yearly) ...[
                            const SizedBox(width: 12),
                            SizedBox(
                              width: 110,
                              child: TextField(
                                controller: dayController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'Jour',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descriptionController,
                        decoration: const InputDecoration(
                          labelText: 'Description (optionnel)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Active'),
                        value: isActive,
                        onChanged: (value) =>
                            setDialogState(() => isActive = value),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    if (name.isEmpty) return;
                    final normalized =
                        amountController.text.replaceAll(',', '.').trim();
                    final euros = double.tryParse(normalized);
                    if (euros == null || euros <= 0) return;
                    if (type == TransactionType.transfer &&
                        (toAccountId == null || toAccountId == accountId)) {
                      return;
                    }
                    final day = int.tryParse(dayController.text.trim());
                    Navigator.pop(
                      context,
                      _RuleDraft(
                        name: name,
                        amountCents: (euros * 100).round(),
                        category: category,
                        description: descriptionController.text.trim(),
                        type: type,
                        frequency: frequency,
                        startDate: startDate,
                        dayOfMonth:
                            frequency == RecurrenceFrequency.monthly ||
                                    frequency == RecurrenceFrequency.yearly
                                ? (day == null ? null : day.clamp(1, 31))
                                : null,
                        dayOfWeek: frequency == RecurrenceFrequency.weekly
                            ? startDate.weekday
                            : null,
                        isActive: isActive,
                        accountId: accountId,
                        toAccountId: type == TransactionType.transfer
                            ? toAccountId
                            : null,
                      ),
                    );
                  },
                  child: Text(existing == null ? 'Créer' : 'Enregistrer'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _add() async {
    final draft = await _showEditor();
    if (draft == null) return;
    await RecurringRuleService.instance.add(
      name: draft.name,
      amountCents: draft.amountCents,
      category: draft.category,
      type: draft.type,
      frequency: draft.frequency,
      startDate: draft.startDate,
      description: draft.description,
      dayOfMonth: draft.dayOfMonth,
      dayOfWeek: draft.dayOfWeek,
      isActive: draft.isActive,
      accountId: draft.accountId,
      transferAccountId: draft.toAccountId,
      userId: AppScope.activeUserId,
    );
    await _load();
  }

  Future<void> _edit(RecurringTransaction rule) async {
    final draft = await _showEditor(existing: rule);
    if (draft == null) return;
    await RecurringRuleService.instance.update(
      rule.copyWith(
        name: draft.name,
        amountCents: draft.amountCents,
        category: draft.category,
        description: draft.description,
        type: draft.type,
        frequency: draft.frequency,
        dayOfMonth: draft.dayOfMonth,
        dayOfWeek: draft.dayOfWeek,
        isActive: draft.isActive,
        accountId: draft.accountId,
        transferAccountId: draft.toAccountId,
      ),
      userId: AppScope.activeUserId,
    );
    await _load();
  }

  Future<void> _delete(RecurringTransaction rule) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer la récurrence ?'),
        content: Text(
          'La règle « ${rule.name} » sera retirée. Les transactions déjà '
          'générées sont conservées.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await RecurringRuleService.instance
        .delete(rule.id, userId: AppScope.activeUserId);
    await _load();
  }

  Future<void> _toggle(RecurringTransaction rule, bool active) async {
    await RecurringRuleService.instance
        .setActive(rule.id, active, userId: AppScope.activeUserId);
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Récurrences',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'Loyer, abonnements, salaire… Les échéances créent de '
                        'vraies transactions datées, sans doublon.',
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: _generating ? null : _generateDue,
                  icon: _generating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.playlist_add_check),
                  label: const Text('Générer'),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: _add,
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _findSubscriptions,
              icon: const Icon(Icons.auto_awesome_outlined, size: 18),
              label: const Text('Repérer mes abonnements'),
            ),
            if (yearlyRecurringCents(_rules) > 0) ...[
              const SizedBox(height: 8),
              Text(
                'Tes dépenses régulières coûtent '
                '${Money.fromCents(yearlyRecurringCents(_rules)).format(symbol: true, group: true)} par an.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
            const SizedBox(height: 16),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _rules.isEmpty
                      ? const Center(
                          child: Text(
                            'Aucune récurrence. Ajoute un loyer ou un '
                            'abonnement pour ne rien oublier.',
                          ),
                        )
                      : ListView.separated(
                          itemCount: _rules.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 8),
                          itemBuilder: (context, index) {
                            final rule = _rules[index];
                            return Card(
                              child: ListTile(
                                leading: CircleAvatar(
                                  child: Icon(
                                    rule.type == TransactionType.income
                                        ? Icons.arrow_downward
                                        : Icons.arrow_upward,
                                  ),
                                ),
                                title: Text(rule.name),
                                subtitle: Text(
                                  '${_formatAmount(rule.amountCents)} · '
                                  '${rule.category} · ${rule.frequency.label}\n'
                                  'Prochaine : ${_formatDate(rule.nextGenerationDate)}',
                                ),
                                isThreeLine: true,
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Switch(
                                      value: rule.isActive,
                                      onChanged: (value) =>
                                          _toggle(rule, value),
                                    ),
                                    PopupMenuButton<String>(
                                      onSelected: (value) {
                                        if (value == 'edit') {
                                          _edit(rule);
                                        } else if (value == 'delete') {
                                          _delete(rule);
                                        }
                                      },
                                      itemBuilder: (context) => const [
                                        PopupMenuItem(
                                          value: 'edit',
                                          child: ListTile(
                                            leading: Icon(Icons.edit),
                                            title: Text('Modifier'),
                                          ),
                                        ),
                                        PopupMenuItem(
                                          value: 'delete',
                                          child: ListTile(
                                            leading:
                                                Icon(Icons.delete_outline),
                                            title: Text('Supprimer'),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatAmount(int cents) {
    final sign = cents < 0 ? '-' : '';
    final abs = cents.abs();
    final euros = (abs ~/ 100).toString();
    final rest = (abs % 100).toString().padLeft(2, '0');
    return PrivacyService.mask('$sign$euros,$rest ${Money.symbol}');
  }

  String _formatDate(DateTime date) {
    final local = date.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/${local.year}';
  }
}

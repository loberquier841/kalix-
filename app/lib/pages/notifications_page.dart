import 'package:flutter/material.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../theme/tena_theme.dart';

/// Centre de notifications locales (LOT 9) — données réelles, aucune fausse alerte.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<BudgetNotification> _items = const [];
  bool _loading = true;
  Set<NotificationKind> _muted = {};

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final userId = AppScope.activeUserId;
    // Évaluation réelle des alertes budget à partir des données SQLite.
    try {
      final now = DateTime.now();
      final txs = await DatabaseService.instance.getTransactions(userId: userId);
      final spent = <String, double>{};
      for (final t in txs.where((t) =>
          t.type == TransactionType.expense &&
          t.date.year == now.year &&
          t.date.month == now.month)) {
        spent[t.category] = (spent[t.category] ?? 0) + t.amount;
      }
      final budgets = await DatabaseService.instance.getBudgets(userId: userId);
      final budgetMap = <String, double>{};
      for (final b in budgets) {
        if (b.category != null && !b.isDeleted) {
          budgetMap[b.category!] = await DatabaseService.instance
              .getEffectiveCategoryBudget(b.category!, now, userId: userId);
        }
      }
      final alerts = NotificationRules.checkBudgets(
        spentByCategory: spent, budgetByCategory: budgetMap, now: now);

      // Solde négatif (KALIX-F04251–04300) et objectifs (jamais appelées
      // avant le 2026-12-14 : la règle existait mais rien ne la déclenchait).
      final monthTxs = txs.where(
          (t) => t.date.year == now.year && t.date.month == now.month);
      var income = 0.0;
      var expenses = 0.0;
      for (final t in monthTxs) {
        if (t.type == TransactionType.income || t.type == TransactionType.refund) {
          income += t.amount.abs();
        } else if (t.type == TransactionType.expense) {
          expenses += t.amount.abs();
        }
      }
      final negativeBalanceAlerts = NotificationRules.checkNegativeBalance(
        income: income, expenses: expenses, now: now);

      final goals = await DatabaseService.instance.getGoals(userId: userId);
      final goalAlerts = NotificationRules.checkGoals(
        goals: goals
            .map((g) => (
                  name: g.name,
                  targetEuros: g.targetCents / 100.0,
                  savedEuros: g.savedCents / 100.0,
                ))
            .toList(),
        now: now,
      );

      _muted = await NotificationService.mutedKinds(userId: userId);
      await NotificationService.pushNew(
        [
          if (!_muted.contains(NotificationKind.budgets)) ...[
            ...alerts,
            ...NotificationRules.checkPeriodBudgets(
              budgets: await DatabaseService.instance
                  .getPeriodBudgets(userId: userId),
              transactions: txs,
              now: now,
            ),
          ],
          if (!_muted.contains(NotificationKind.balance))
            ...negativeBalanceAlerts,
          if (!_muted.contains(NotificationKind.goals)) ...goalAlerts,
        ],
        userId: userId,
      );
    } catch (_) {}
    final list = await NotificationService.getNotifications(userId: userId);
    if (!mounted) return;
    setState(() { _items = list; _loading = false; });
  }

  Future<void> _openSettings() async {
    final userId = AppScope.activeUserId;
    final muted = await NotificationService.mutedKinds(userId: userId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Alertes à recevoir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final kind in NotificationKind.values)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(kind.label),
                  value: !muted.contains(kind),
                  onChanged: (enabled) async {
                    await NotificationService.setKindEnabled(kind, enabled,
                        userId: userId);
                    setDialogState(() =>
                        enabled ? muted.remove(kind) : muted.add(kind));
                  },
                ),
            ],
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
    if (mounted) await _refresh();
  }

  Future<void> _clearAll() async {
    await NotificationService.markAllRead(userId: AppScope.activeUserId);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Padding(padding: const EdgeInsets.all(TenaSpacing.lg), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Alertes locales calculées depuis tes données réelles.', style: const TextStyle(color: TenaColors.textSecondary, fontSize: 12))),
          TextButton(onPressed: _clearAll, child: const Text('Tout effacer')),
          IconButton(tooltip: 'Régler les alertes', icon: const Icon(Icons.tune), onPressed: _openSettings),
          IconButton(tooltip: 'Actualiser', icon: const Icon(Icons.refresh), onPressed: _refresh),
        ]),
        const SizedBox(height: 12),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty ? const Center(child: Text('Aucune notification. Tes budgets sont sous contrôle.', style: TextStyle(color: TenaColors.textSecondary)))
          : ListView.separated(itemCount: _items.length, separatorBuilder: (_, __) => const SizedBox(height: 8), itemBuilder: (c,i){
            final n = _items[i];
            final color = n.severity == NotificationSeverity.critical ? TenaColors.danger : (n.severity == NotificationSeverity.warning ? TenaColors.gold : TenaColors.info);
            return Card(child: ListTile(
              leading: Icon(Icons.notifications_active_outlined, color: color),
              title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${n.message}\n${n.createdAt.toLocal().toString().substring(0,16)}', style: const TextStyle(fontSize: 12)),
              isThreeLine: true,
              trailing: IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.close), onPressed: () async { await NotificationService.remove(n.id, userId: AppScope.activeUserId); await _refresh(); }),
            ));
          })),
      ])),
    );
  }
}

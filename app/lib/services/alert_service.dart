import 'balance_widget.dart';
import 'budget_service.dart';
import '../models/transaction.dart';
import 'database_service.dart';
import 'friends_service.dart';
import 'health_rules.dart';
import 'notification_service.dart';

/// Calcule les alertes (budgets, plafonds, solde, objectifs) depuis les données
/// réelles. Utilisé par la page Notifications et à l'ouverture de l'application.
class AlertService {
  AlertService._();

  /// Enregistre les alertes en cours qui ne le sont pas encore et renvoie
  /// toutes les alertes en cours, catégories coupées exclues.
  static Future<List<BudgetNotification>> evaluate({
    required String userId,
    DateTime? at,
  }) async {
      final now = at ?? DateTime.now();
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

      final forecasts = NotificationRules.checkForecast(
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

      final surplus = NotificationRules.checkSurplus(
          globalBudget: await BudgetService.getGlobalBudget(userId: userId),
          expenses: expenses,
          now: now);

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

      final balances = await DatabaseService.instance
          .getAccountBalances(userId: userId);
      // Sans compte renseigné, le solde est inconnu : aucune alerte inventée.
      final lowBalance = balances.isEmpty
          ? null
          : NotificationRules.checkLowBalance(
              availableCents: balances
                  .where((b) => !b.account.isDebt)
                  .fold(0, (sum, b) => sum + b.balanceCents),
              rules: await DatabaseService.instance
                  .getRecurringTransactions(userId: userId),
              now: now);

      await BalanceWidget.update(balances.isEmpty
          ? null
          : balances
              .where((b) => !b.account.isDebt)
              .fold<int>(0, (sum, b) => sum + b.balanceCents));

      final outlook = balances.isEmpty
          ? const <BudgetNotification>[]
          : NotificationRules.checkMonthOutlook(
              outlook: monthOutlook(
                availableCents: balances
                    .where((b) => !b.account.isDebt)
                    .fold(0, (sum, b) => sum + b.balanceCents),
                rules: await DatabaseService.instance
                    .getRecurringTransactions(userId: userId),
                monthlySavingsCents: 0,
                now: now,
              ),
              now: now);

      final overdrafts = NotificationRules.checkOverdrafts(
        accounts: [
          for (final b in balances)
            if (!b.account.isDebt)
              (
                id: b.account.id,
                name: b.account.name,
                balanceCents: b.balanceCents,
                overdraftCents: b.account.overdraftCents,
              ),
        ],
        now: now,
      );

      final unusual = NotificationRules.checkUnusualAmounts(
          transactions: await DatabaseService.instance
              .getTransactions(userId: userId),
          now: now);

      final consents = NotificationRules.checkBankConsents(
          connections:
              await DatabaseService.instance.getBankConnections(userId: userId),
          now: now);

      final upcoming = NotificationRules.checkUpcoming(
          rules: await DatabaseService.instance
              .getRecurringTransactions(userId: userId),
          now: now);

      final subscriptions =
          NotificationRules.checkSubscriptions(transactions: txs, now: now);

      final weekly =
          NotificationRules.checkWeekly(transactions: txs, now: now);

      List<SharedExpense> friends = const [];
      try {
        friends = await FriendsService.load(userId: userId);
      } catch (_) {
        // Liste illisible : les autres alertes restent.
      }

      final muted = await NotificationService.mutedKinds(userId: userId);
      final profile = await NotificationService.profile(userId: userId);
      final current = <BudgetNotification>[
          if (!muted.contains(NotificationKind.budgets)) ...[
            ...alerts,
            ...forecasts,
            ...surplus,
            ...NotificationRules.checkPeriodBudgets(
              budgets: await DatabaseService.instance
                  .getPeriodBudgets(userId: userId),
              transactions: txs,
              now: now,
            ),
          ],
          if (!muted.contains(NotificationKind.balance)) ...[
            ...negativeBalanceAlerts,
            ...overdrafts,
            ?lowBalance,
            ...outlook,
          ],
          if (!muted.contains(NotificationKind.unusual)) ...[
            ...NotificationRules.checkBankFees(transactions: txs, now: now),
          ],
          if (!muted.contains(NotificationKind.reminders))
            ...NotificationRules.checkRefunds(transactions: txs, now: now),
          if (!muted.contains(NotificationKind.goals)) ...goalAlerts,
          if (!muted.contains(NotificationKind.bank)) ...consents,
          if (!muted.contains(NotificationKind.unusual)) ...unusual,
          if (!muted.contains(NotificationKind.reminders)) ...subscriptions,
          if (weekly != null && !muted.contains(NotificationKind.reminders))
            weekly,
          if (!muted.contains(NotificationKind.reminders)) ...upcoming,
          if (!muted.contains(NotificationKind.reminders))
            ...NotificationRules.checkFriends(expenses: friends, now: now),
        ]..removeWhere((a) => !profile.shows(a.severity));
      await NotificationService.pushNew(current, userId: userId);
      final dismissed = await NotificationService.dismissedIds(userId: userId);
      return current.where((a) => !dismissed.contains(a.id)).toList();
  }
}

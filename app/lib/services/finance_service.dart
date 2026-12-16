import '../models/finance_summary.dart';
import '../models/transaction.dart';
import 'database_service.dart';

class FinanceService {
  static Future<List<Transaction>> getTransactions({String userId = 'primary'}) {
    return DatabaseService.instance.getTransactions(userId: userId);
  }

  static Future<FinanceSummary> getSummaryForMonth(
    DateTime month, {
    String userId = 'primary',
  }) async {
    final transactions = await getTransactions(userId: userId);

    final monthTransactions = transactions.where((transaction) {
      return transaction.date.year == month.year &&
          transaction.date.month == month.month;
    }).toList();

    int incomeCents = 0;
    int expensesCents = 0;

    for (final transaction in monthTransactions) {
      if (transaction.type == TransactionType.income ||
          transaction.type == TransactionType.refund) {
        incomeCents += transaction.amountCents;
      } else if (transaction.type == TransactionType.expense) {
        expensesCents += transaction.amountCents;
      }
      // TransactionType.transfer is excluded from both income and expenses
    }

    final income = incomeCents / 100.0;
    final expenses = expensesCents / 100.0;

    return FinanceSummary(
      balance: (incomeCents - expensesCents) / 100.0,
      income: income,
      expenses: expenses,
      recentTransactions: monthTransactions.take(5).toList(),
      allTransactions: monthTransactions,
    );
  }

  static Future<FinanceSummary> getSummaryForRange(
    DateTime start,
    DateTime end, {
    String userId = 'primary',
  }) async {
    final transactions = await getTransactions(userId: userId);

    final rangeTransactions = transactions.where((transaction) {
      return !transaction.date.isBefore(start) &&
          transaction.date.isBefore(end);
    }).toList();

    int incomeCents = 0;
    int expensesCents = 0;

    for (final transaction in rangeTransactions) {
      if (transaction.type == TransactionType.income ||
          transaction.type == TransactionType.refund) {
        incomeCents += transaction.amountCents;
      } else if (transaction.type == TransactionType.expense) {
        expensesCents += transaction.amountCents;
      }
    }

    final income = incomeCents / 100.0;
    final expenses = expensesCents / 100.0;

    return FinanceSummary(
      balance: (incomeCents - expensesCents) / 100.0,
      income: income,
      expenses: expenses,
      recentTransactions: rangeTransactions.take(5).toList(),
      allTransactions: rangeTransactions,
    );
  }

  static Future<FinanceSummary> getSummary({String userId = 'primary'}) async {
    final transactions = await getTransactions(userId: userId);

    int incomeCents = 0;
    int expensesCents = 0;

    for (final transaction in transactions) {
      if (transaction.type == TransactionType.income ||
          transaction.type == TransactionType.refund) {
        incomeCents += transaction.amountCents;
      } else if (transaction.type == TransactionType.expense) {
        expensesCents += transaction.amountCents;
      }
      // TransactionType.transfer is excluded from both income and expenses
    }

    final income = incomeCents / 100.0;
    final expenses = expensesCents / 100.0;

    return FinanceSummary(
      balance: (incomeCents - expensesCents) / 100.0,
      income: income,
      expenses: expenses,
      recentTransactions: transactions.take(5).toList(),
      allTransactions: transactions,
    );
  }
}

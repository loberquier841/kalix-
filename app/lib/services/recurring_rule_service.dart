/// Service de haut niveau pour les transactions récurrentes (v13).
///
/// Fine façade au-dessus de [DatabaseService] : toute la persistance et la
/// génération idempotente vivent dans la couche base de données. Les pages et
/// les futurs modules passent par ce service pour ne pas dupliquer la logique.
library;

import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import 'app_scope.dart';
import 'database_service.dart';

class RecurringRuleService {
  RecurringRuleService._();

  static final RecurringRuleService instance = RecurringRuleService._();

  Future<List<RecurringTransaction>> getRules({
    bool includeDeleted = false,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final rules = await DatabaseService.instance.getRecurringTransactions(
      includeDeleted: includeDeleted,
      userId: userId,
    );
    rules.sort((a, b) => a.nextGenerationDate.compareTo(b.nextGenerationDate));
    return rules;
  }

  Future<RecurringTransaction?> getRule(
    String id, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance
        .getRecurringTransactionById(id, userId: userId);
  }

  Future<void> upsert(
    RecurringTransaction rule, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance
        .insertRecurringTransaction(rule, userId: userId);
  }

  Future<RecurringTransaction> add({
    required String name,
    required int amountCents,
    required String category,
    required TransactionType type,
    required RecurrenceFrequency frequency,
    required DateTime startDate,
    String description = '',
    String accountId = 'default',
    String? transferAccountId,
    int? dayOfMonth,
    int? dayOfWeek,
    DateTime? endDate,
    bool isActive = true,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final now = DateTime.now().toUtc();
    final start = DateTime.utc(startDate.year, startDate.month, startDate.day);
    final rule = RecurringTransaction(
      id: 'rec_${now.microsecondsSinceEpoch}_${name.hashCode & 0xffff}',
      name: name.trim(),
      amountCents: amountCents.abs(),
      category: category,
      description: description.trim().isEmpty ? null : description.trim(),
      type: type,
      accountId: accountId,
      transferAccountId: transferAccountId,
      frequency: frequency,
      dayOfMonth: dayOfMonth,
      dayOfWeek: dayOfWeek,
      startDate: start,
      endDate: endDate == null
          ? null
          : DateTime.utc(endDate.year, endDate.month, endDate.day),
      nextGenerationDate: start,
      isActive: isActive,
      userId: userId,
      createdAt: now,
      updatedAt: now,
    );
    await upsert(rule, userId: userId);
    return rule;
  }

  Future<void> update(
    RecurringTransaction rule, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance
        .updateRecurringTransaction(
          rule.copyWith(updatedAt: DateTime.now().toUtc()),
          userId: userId,
        );
  }

  Future<void> setActive(
    String id,
    bool active, {
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final rule = await getRule(id, userId: userId);
    if (rule == null) return;
    await update(rule.copyWith(isActive: active), userId: userId);
  }

  Future<void> delete(
    String id, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance
        .deleteRecurringTransaction(id, userId: userId);
  }

  Future<void> restore(
    String id, {
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance
        .restoreRecurringTransaction(id, userId: userId);
  }

  /// Génère toutes les échéances dues jusqu'à [now].
  Future<int> generateDue({
    DateTime? now,
    int maxPerRule = 120,
    String? userId,
  }) {
    userId ??= AppScope.activeUserId;
    return DatabaseService.instance.generateDueRecurringTransactions(
      userId: userId,
      now: now,
      maxPerRule: maxPerRule,
    );
  }
}

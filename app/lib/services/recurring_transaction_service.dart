import '../models/recurring_transaction.dart';
import '../models/transaction.dart';
import 'app_scope.dart';
import 'database_service.dart';

/// Service pour gérer les transactions récurrentes et échéances (LOT 9.3).
class RecurringTransactionService {
  static final DatabaseService _db = DatabaseService.instance;

  /// Récupère toutes les transactions récurrentes actives.
  static Future<List<RecurringTransaction>> getAll({String? userId, bool includeDeleted = false}) async {
    userId ??= AppScope.activeUserId;
    return _db.getRecurringTransactions(includeDeleted: includeDeleted, userId: userId);
  }

  /// Récupère une transaction récurrente par ID.
  static Future<RecurringTransaction?> getById(String id, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    return _db.getRecurringTransactionById(id, userId: userId);
  }

  /// Crée une nouvelle transaction récurrente.
  static Future<void> create({
    required String name,
    required int amountCents,
    required String category,
    required TransactionType type,
    String? description,
    String accountId = 'default',
    String? transferAccountId,
    required RecurrenceFrequency frequency,
    int? dayOfMonth,
    int? dayOfWeek,
    required DateTime startDate,
    DateTime? endDate,
    String? userId,
  }) async {
    userId ??= AppScope.activeUserId;
    final now = DateTime.now();
    // Calculer la première date de génération
    DateTime nextGen = _calculateFirstGeneration(startDate, frequency, dayOfMonth, dayOfWeek);

    final recurring = RecurringTransaction(
      id: 'rec_${now.millisecondsSinceEpoch}',
      name: name.trim(),
      amountCents: amountCents,
      category: category,
      description: description?.trim(),
      type: type,
      accountId: accountId,
      transferAccountId: transferAccountId,
      frequency: frequency,
      dayOfMonth: dayOfMonth,
      dayOfWeek: dayOfWeek,
      startDate: startDate,
      endDate: endDate,
      nextGenerationDate: nextGen,
      userId: userId,
      createdAt: now,
      updatedAt: now,
    );

    await _db.insertRecurringTransaction(recurring, userId: userId);
  }

  /// Met à jour une transaction récurrente.
  static Future<void> update(RecurringTransaction recurring, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    await _db.updateRecurringTransaction(recurring.copyWith(updatedAt: DateTime.now()), userId: userId);
  }

  /// Supprime (logique) une transaction récurrente.
  static Future<void> delete(String id, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    await _db.deleteRecurringTransaction(id, userId: userId);
  }

  /// Supprime définitivement une transaction récurrente.
  static Future<void> purge(String id, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    await _db.purgeRecurringTransaction(id, userId: userId);
  }

  /// Active/désactive une transaction récurrente.
  static Future<void> setActive(String id, bool active, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final recurring = await getById(id, userId: userId);
    if (recurring == null) return;
    await update(recurring.copyWith(isActive: active), userId: userId);
  }

  /// Génère manuellement les transactions dues maintenant.
  /// Retourne le nombre de transactions créées.
  static Future<int> generateDueNow({String? userId}) async {
    userId ??= AppScope.activeUserId;
    return _db.generateDueRecurringTransactions(userId: userId);
  }

  /// Génère les transactions pour une récurrence spécifique jusqu'à une date.
  static Future<int> generateUpTo(String id, DateTime until, {String? userId}) async {
    userId ??= AppScope.activeUserId;
    final recurring = await getById(id, userId: userId);
    if (recurring == null || !recurring.isActive || recurring.isDeleted) return 0;

    int generated = 0;
    DateTime nextGen = recurring.nextGenerationDate;
    while (nextGen.isBefore(until) || nextGen.isAtSameMomentAs(until)) {
      final tx = Transaction(
        id: 'rec_${recurring.id}_${nextGen.millisecondsSinceEpoch}',
        amountCents: recurring.amountCents,
        category: recurring.category,
        description: recurring.description ?? recurring.name,
        date: nextGen,
        type: recurring.type,
        accountId: recurring.accountId,
        transferAccountId: recurring.transferAccountId,
        notes: 'Générée automatiquement: ${recurring.name}',
      );
      await _db.insertTransaction(tx, userId: userId);
      generated++;
      nextGen = recurring.calculateNextGenerationDate(fromDate: nextGen);
    }

    if (nextGen != recurring.nextGenerationDate) {
      await update(recurring.copyWith(
        lastGeneratedDate: recurring.nextGenerationDate,
        nextGenerationDate: nextGen,
      ), userId: userId);
    }
    return generated;
  }

  /// Calcule la première date de génération selon les paramètres.
  static DateTime _calculateFirstGeneration(
    DateTime startDate,
    RecurrenceFrequency frequency,
    int? dayOfMonth,
    int? dayOfWeek,
  ) {
    final now = DateTime.now();
    DateTime base = startDate.isAfter(now) ? startDate : now;

    switch (frequency) {
      case RecurrenceFrequency.daily:
        return base;
      case RecurrenceFrequency.weekly:
        if (dayOfWeek != null) {
          // Ajuster au bon jour de la semaine (1=lundi)
          int diff = dayOfWeek - base.weekday;
          if (diff < 0) diff += 7;
          return base.add(Duration(days: diff));
        }
        return base;
      case RecurrenceFrequency.monthly:
        if (dayOfMonth != null) {
          int year = base.year;
          int month = base.month;
          if (dayOfMonth > DateTime(year, month + 1, 0).day) {
            // Le jour demandé n'existe pas ce mois-ci, passer au mois suivant
            month++;
            if (month > 12) { month = 1; year++; }
          }
          return DateTime(year, month, dayOfMonth).isBefore(base)
              ? DateTime(year, month + 1 > 12 ? year + 1 : year, month + 1 > 12 ? 1 : month + 1, dayOfMonth)
              : DateTime(year, month, dayOfMonth);
        }
        return base;
      case RecurrenceFrequency.yearly:
        if (dayOfMonth != null) {
          final thisYear = DateTime(base.year, startDate.month, dayOfMonth);
          return thisYear.isBefore(base)
              ? DateTime(base.year + 1, startDate.month, dayOfMonth)
              : thisYear;
        }
        return base;
    }
  }

  /// Récupère les prochaines échéances (pour affichage).
  static Future<List<UpcomingRecurrence>> getUpcoming({int limit = 10, String? userId}) async {
    userId ??= AppScope.activeUserId;
    final recurring = await getAll(userId: userId);
    final now = DateTime.now();
    final upcoming = <UpcomingRecurrence>[];

    for (final r in recurring) {
      if (!r.isActive || r.isDeleted) continue;
      if (r.endDate != null && now.isAfter(r.endDate!)) continue;

      DateTime nextGen = r.nextGenerationDate;
      int count = 0;
      while ((nextGen.isBefore(now.add(const Duration(days: 90))) || nextGen.isAtSameMomentAs(now.add(const Duration(days: 90)))) && count < 5) {
        upcoming.add(UpcomingRecurrence(
          recurringId: r.id,
          name: r.name,
          amountCents: r.amountCents,
          category: r.category,
          date: nextGen,
          type: r.type,
        ));
        nextGen = r.calculateNextGenerationDate(fromDate: nextGen);
        count++;
      }
    }

    upcoming.sort((a, b) => a.date.compareTo(b.date));
    return upcoming.take(limit).toList();
  }
}

/// Échéance à venir pour affichage.
class UpcomingRecurrence {
  final String recurringId;
  final String name;
  final int amountCents;
  final String category;
  final DateTime date;
  final TransactionType type;

  const UpcomingRecurrence({
    required this.recurringId,
    required this.name,
    required this.amountCents,
    required this.category,
    required this.date,
    required this.type,
  });
}
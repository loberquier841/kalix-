import 'date_text.dart';
import 'transaction.dart';

enum BudgetPeriod {
  weekly('par semaine', 'cette semaine'),
  yearly('par an', 'cette année'),
  custom('sur une durée choisie', 'sur la période');

  const BudgetPeriod(this.label, this.currentLabel);

  final String label;
  final String currentLabel;
}

/// Plafond de dépenses d'une catégorie sur une semaine ou une année civile,
/// indépendant des budgets mensuels.
class PeriodBudget {
  final String id;
  final String category;
  final BudgetPeriod period;
  final int amountCents;

  const PeriodBudget({
    required this.id,
    required this.category,
    required this.period,
    required this.amountCents,
  });

  // La portée et les dates sont écrites dans [category] pour garder la même
  // table, la même sauvegarde et la même synchronisation :
  //   [@du:AAAA-MM-JJ:jours|](nom de catégorie | @compte:id:nom | @projet:nom)
  static final RegExp _custom = RegExp(r'^@du:(\d{4}-\d{2}-\d{2}):(\d+)\|');

  String get _scope => category.replaceFirst(_custom, '');

  /// Début et durée d'une période choisie, sinon `null`.
  (DateTime, int)? get customRange {
    final m = _custom.firstMatch(category);
    final start = m == null ? null : DateTime.tryParse(m.group(1)!);
    return start == null ? null : (start, int.parse(m!.group(2)!));
  }

  /// Nom affiché : catégorie, compte ou projet.
  String get title {
    final scope = _scope;
    if (scope.startsWith('@compte:')) {
      final parts = scope.split(':');
      return 'Compte ${parts.sublist(2).join(':')}';
    }
    if (scope.startsWith('@projet:')) return 'Projet ${scope.substring(8)}';
    return scope;
  }

  bool _covers(Transaction t) {
    final scope = _scope;
    if (scope.startsWith('@compte:')) return t.accountId == scope.split(':')[1];
    if (scope.startsWith('@projet:')) {
      final tag = scope.substring(8).toLowerCase();
      return t.tags.any((x) => x.toLowerCase() == tag);
    }
    return t.category == scope;
  }

  /// Dépenses couvertes dans la semaine (lundi à dimanche), l'année qui
  /// contient [now], ou la période choisie.
  int spentCents(Iterable<Transaction> transactions, DateTime now) {
    final DateTime from;
    final DateTime until;
    switch (period) {
      case BudgetPeriod.weekly:
        from = DateTime(now.year, now.month, now.day - DateText.daysSinceWeekStart(now));
        until = DateTime(from.year, from.month, from.day + 7);
      case BudgetPeriod.yearly:
        from = DateTime(now.year);
        until = DateTime(now.year + 1);
      case BudgetPeriod.custom:
        final range = customRange;
        if (range == null) return 0;
        from = range.$1;
        until = DateTime(from.year, from.month, from.day + range.$2);
    }
    var total = 0;
    for (final t in transactions) {
      if (t.isDeleted ||
          t.type != TransactionType.expense ||
          !_covers(t) ||
          t.date.isBefore(from) ||
          !t.date.isBefore(until)) {
        continue;
      }
      total += t.amountCents.abs();
    }
    return total;
  }
}

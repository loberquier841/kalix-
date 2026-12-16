import '../models/transaction.dart';

/// Filtres appliqués à la liste des transactions.
///
/// La logique est extraite de l'écran pour rester testable sans dépendre de
/// Flutter ni de la base : l'écran ne fait plus que fournir les critères.
class TransactionFilter {
  /// Texte recherché dans la catégorie, la description et la note.
  final String search;

  /// Type sélectionné, ou `null` pour tous les types.
  final TransactionType? type;

  /// Catégories sélectionnées (vide = toutes).
  final List<String> categories;

  /// Comptes sélectionnés (vide = tous).
  final List<String> accountIds;

  /// Étiquettes sélectionnées : une transaction passe si elle en porte au
  /// moins une (vide = toutes).
  final List<String> tags;

  /// Bornes de période incluses (jour de début et jour de fin).
  final DateTime? startDate;
  final DateTime? endDate;

  /// Bornes de montant incluses, en euros.
  final double? minAmount;
  final double? maxAmount;

  const TransactionFilter({
    this.search = '',
    this.type,
    this.categories = const [],
    this.accountIds = const [],
    this.tags = const [],
    this.startDate,
    this.endDate,
    this.minAmount,
    this.maxAmount,
  });

  bool get hasDateRange => startDate != null || endDate != null;

  bool get hasAmountRange => minAmount != null || maxAmount != null;

  /// Vrai dès qu'un critère autre que la recherche simple est actif.
  bool get hasAdvancedFilters => type != null || hasDateRange || hasAmountRange || categories.isNotEmpty || accountIds.isNotEmpty || tags.isNotEmpty;

  bool get isEmpty =>
      search.isEmpty &&
      type == null &&
      categories.isEmpty &&
      accountIds.isEmpty &&
      tags.isEmpty &&
      startDate == null &&
      endDate == null &&
      minAmount == null &&
      maxAmount == null;

  /// Vrai si [transaction] satisfait tous les critères renseignés.
  bool matches(Transaction transaction) {
    if (type != null && transaction.type != type) return false;

    if (categories.isNotEmpty && !categories.contains(transaction.category)) return false;

    if (accountIds.isNotEmpty && !accountIds.contains(transaction.accountId)) return false;

    if (tags.isNotEmpty && !transaction.tags.any(tags.contains)) return false;

    if (search.isNotEmpty) {
      final text = [
        transaction.category,
        transaction.description,
        transaction.notes,
        ...transaction.tags,
      ].join(' ').toLowerCase();

      if (!text.contains(search.toLowerCase())) return false;
    }

    if (startDate != null) {
      final start = _dayStart(startDate!);
      if (_dayStart(transaction.date).isBefore(start)) return false;
    }

    if (endDate != null) {
      final end = _dayStart(endDate!);
      // Comparaison au jour près : une transaction enregistrée à 18 h le
      // dernier jour de la période doit rester incluse.
      if (_dayStart(transaction.date).isAfter(end)) return false;
    }

    final amount = transaction.amount;

    if (minAmount != null && amount < minAmount!) return false;
    if (maxAmount != null && amount > maxAmount!) return false;

    return true;
  }

  List<Transaction> apply(Iterable<Transaction> transactions) {
    return transactions.where(matches).toList();
  }

  TransactionFilter copyWith({
    String? search,
    TransactionType? type,
    List<String>? categories,
    List<String>? accountIds,
    List<String>? tags,
    DateTime? startDate,
    DateTime? endDate,
    double? minAmount,
    double? maxAmount,
  }) {
    return TransactionFilter(
      search: search ?? this.search,
      type: type ?? this.type,
      categories: categories ?? this.categories,
      accountIds: accountIds ?? this.accountIds,
      tags: tags ?? this.tags,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      minAmount: minAmount ?? this.minAmount,
      maxAmount: maxAmount ?? this.maxAmount,
    );
  }

  static DateTime _dayStart(DateTime date) {
    return DateTime(date.year, date.month, date.day);
  }
}
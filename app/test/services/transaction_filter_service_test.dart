import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/transaction_filter_service.dart';

Transaction _transaction({
  String id = 't',
  double amount = 10,
  String category = 'Courses',
  String description = '',
  String notes = '',
  DateTime? date,
  TransactionType type = TransactionType.expense,
}) {
  return Transaction(
    id: id,
    amount: amount,
    category: category,
    description: description,
    date: date ?? DateTime(2026, 3, 15, 12),
    type: type,
    notes: notes,
  );
}

void main() {
  group('TransactionFilter', () {
    test('un filtre vide conserve toutes les transactions', () {
      const filter = TransactionFilter();
      final transactions = [
        _transaction(id: 'a', type: TransactionType.expense),
        _transaction(id: 'b', type: TransactionType.income),
      ];

      expect(filter.isEmpty, isTrue);
      expect(filter.hasAdvancedFilters, isFalse);
      expect(filter.apply(transactions), hasLength(2));
    });

    test('la recherche couvre catégorie, description et note', () {
      final transactions = [
        _transaction(id: 'a', category: 'Courses'),
        _transaction(id: 'b', description: 'Plein essence'),
        _transaction(id: 'c', notes: 'Remboursement assurance'),
        _transaction(id: 'd', category: 'Loisirs'),
      ];

      const filter = TransactionFilter(search: 'assurance');

      final result = filter.apply(transactions);

      expect(result.map((t) => t.id), ['c']);
    });

    test('la recherche ignore la casse', () {
      final transactions = [_transaction(id: 'a', description: 'Loyer MARS')];

      const filter = TransactionFilter(search: 'mars');

      expect(filter.apply(transactions), hasLength(1));
    });

    test('le type filtre revenus, dépenses et transferts', () {
      final transactions = [
        _transaction(id: 'a', type: TransactionType.expense),
        _transaction(id: 'b', type: TransactionType.income),
        _transaction(id: 'c', type: TransactionType.transfer),
      ];

      const filter = TransactionFilter(type: TransactionType.income);

      expect(filter.apply(transactions).map((t) => t.id), ['b']);
    });

    test('la période inclut les journées de début et de fin', () {
      final transactions = [
        _transaction(id: 'avant', date: DateTime(2026, 3, 31, 23, 59)),
        _transaction(id: 'debut', date: DateTime(2026, 4, 1, 0, 1)),
        _transaction(id: 'fin', date: DateTime(2026, 4, 30, 23, 59)),
        _transaction(id: 'apres', date: DateTime(2026, 5, 1, 0, 1)),
      ];

      final filter = TransactionFilter(
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 4, 30),
      );

      expect(
        filter.apply(transactions).map((t) => t.id),
        ['debut', 'fin'],
      );
    });

    test('une seule borne de période est acceptée', () {
      final transactions = [
        _transaction(id: 'avant', date: DateTime(2026, 3, 31)),
        _transaction(id: 'apres', date: DateTime(2026, 4, 2)),
      ];

      final fromFilter = TransactionFilter(startDate: DateTime(2026, 4, 1));
      final untilFilter = TransactionFilter(endDate: DateTime(2026, 4, 1));

      expect(fromFilter.apply(transactions).map((t) => t.id), ['apres']);
      expect(untilFilter.apply(transactions).map((t) => t.id), ['avant']);
    });

    test('les bornes de montant sont incluses', () {
      final transactions = [
        _transaction(id: 'bas', amount: 9.99),
        _transaction(id: 'min', amount: 10),
        _transaction(id: 'max', amount: 50),
        _transaction(id: 'haut', amount: 50.01),
      ];

      final filter = TransactionFilter(minAmount: 10, maxAmount: 50);

      expect(filter.apply(transactions).map((t) => t.id), ['min', 'max']);
    });

    test('les critères se cumulent', () {
      final transactions = [
        _transaction(
          id: 'bon',
          amount: 25,
          category: 'Courses',
          type: TransactionType.expense,
          date: DateTime(2026, 4, 10),
        ),
        _transaction(
          id: 'mauvais-type',
          amount: 25,
          category: 'Courses',
          type: TransactionType.income,
          date: DateTime(2026, 4, 10),
        ),
        _transaction(
          id: 'hors-periode',
          amount: 25,
          category: 'Courses',
          type: TransactionType.expense,
          date: DateTime(2026, 5, 10),
        ),
        _transaction(
          id: 'hors-montant',
          amount: 5,
          category: 'Courses',
          type: TransactionType.expense,
          date: DateTime(2026, 4, 10),
        ),
      ];

      final filter = TransactionFilter(
        search: 'courses',
        type: TransactionType.expense,
        startDate: DateTime(2026, 4, 1),
        endDate: DateTime(2026, 4, 30),
        minAmount: 10,
        maxAmount: 50,
      );

      expect(filter.apply(transactions).map((t) => t.id), ['bon']);
    });

    test('les indicateurs reflètent les filtres actifs', () {
      const none = TransactionFilter();
      const typed = TransactionFilter(type: TransactionType.expense);
      final dated = TransactionFilter(startDate: DateTime(2026, 1, 1));
      const ranged = TransactionFilter(minAmount: 10);

      expect(none.hasAdvancedFilters, isFalse);
      expect(typed.hasAdvancedFilters, isTrue);
      expect(dated.hasDateRange, isTrue);
      expect(dated.hasAmountRange, isFalse);
      expect(ranged.hasAmountRange, isTrue);
      expect(typed.isEmpty, isFalse);
    });
  });
}

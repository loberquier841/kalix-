import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/transaction_filter_service.dart';

void main() {
  Transaction tx(String id, List<String> tags) => Transaction(
        id: id,
        amountCents: 100,
        category: 'Loisirs',
        description: id,
        date: DateTime(2026),
        type: TransactionType.expense,
        tags: tags,
      );
  final all = [tx('a', ['vacances']), tx('b', ['pro', 'train']), tx('c', [])];

  List<String> ids(List<String> tags) =>
      TransactionFilter(tags: tags).apply(all).map((t) => t.id).toList();

  test('sans étiquette sélectionnée, tout passe', () {
    expect(ids([]), ['a', 'b', 'c']);
  });

  test('une étiquette ne garde que ses transactions', () {
    expect(ids(['pro']), ['b']);
  });

  test('plusieurs étiquettes : il suffit d’en porter une', () {
    expect(ids(['pro', 'vacances']), ['a', 'b']);
  });
}

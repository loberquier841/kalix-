import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/transaction_tools.dart';

void main() {
  Transaction tx(String id, int cents,
          {TransactionType type = TransactionType.expense,
          String? refundOf,
          List<String> tags = const [],
          String notes = ''}) =>
      Transaction(
        id: id,
        amountCents: cents,
        category: 'Courses',
        description: 'Magasin',
        date: DateTime(2026, 12, 1),
        type: type,
        accountId: 'default',
        refundOf: refundOf,
        tags: tags,
        notes: notes,
      );

  test('reste à rembourser', () {
    final e = tx('e', 5000);
    expect(remainingAfterRefunds(e, [e]), isNull);
    expect(
        remainingAfterRefunds(e, [
          tx('r1', 1000, type: TransactionType.refund, refundOf: 'e'),
          tx('r2', 1500, type: TransactionType.refund, refundOf: 'e'),
        ]),
        2500);
  });

  test('séparer 50 € en 30 et 20 conserve le total', () {
    final (a, b) = splitTransaction(tx('e', 5000),
        partCents: 2000, partCategory: 'Hygiène', newId: 'n')!;
    expect(a.id, 'e');
    expect(a.amountCents, 3000);
    expect(b.amountCents, 2000);
    expect(b.category, 'Hygiène');
    expect(
        splitTransaction(tx('e', 5000),
            partCents: 5000, partCategory: 'x', newId: 'n'),
        isNull);
  });

  test('doublons proposés puis fusion des notes et étiquettes', () {
    final kept = tx('a', 1200, tags: ['pro']);
    final other = tx('b', 1200, tags: ['midi'], notes: 'ticket');
    expect(probableDuplicates(kept, [kept, other, tx('c', 999)]), [other]);
    final merged = mergedTransaction(kept, other);
    expect(merged.tags, ['pro', 'midi']);
    expect(merged.notes, 'ticket');
  });
}

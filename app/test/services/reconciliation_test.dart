import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/banking/bank_transaction.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/banking/reconciliation.dart';

void main() {
  final day = DateTime(2026, 12, 10);
  final bank = BankTransaction(
    id: 'b',
    accountId: 'default',
    transactionDate: day,
    amountCents: -2350,
    label: 'CARREFOUR MARKET PARIS 18',
    createdAt: day,
    updatedAt: day,
  );
  Transaction entry(String id, int cents, String label, int shift) =>
      Transaction(
        id: id,
        amountCents: cents,
        category: 'Alimentation',
        description: label,
        date: day.add(Duration(days: shift)),
        type: TransactionType.expense,
        accountId: 'default',
      );

  test('propose la saisie correspondante, sans doublon de lien', () {
    final list = [
      entry('loin', -2350, 'Carrefour', 9),
      entry('autre', -999, 'Carrefour', 0),
      entry('ok', -2350, 'Courses Carrefour', -2),
    ];
    expect(matchingEntry(bank, list)!.id, 'ok');
    expect(matchingEntry(bank, list, alreadyLinked: {'ok'}), isNull);
    expect(matchingEntry(bank, [entry('x', -2350, 'Pharmacie', 2)]), isNull);
  });
}

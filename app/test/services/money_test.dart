import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/money.dart';
import 'package:kalix/models/transaction.dart';

void main() {
  group('Money - saisie', () {
    test('parse les formats français et internationaux', () {
      expect(Money.tryParseToCents('12,34'), 1234);
      expect(Money.tryParseToCents('12.34'), 1234);
      expect(Money.tryParseToCents('1 234,56 €'), 123456);
      expect(Money.tryParseToCents('1\u202F234,56'), 123456);
      expect(Money.tryParseToCents('1.234,56'), 123456);
      expect(Money.tryParseToCents('1,234.56'), 123456);
      expect(Money.tryParseToCents('-12,30'), -1230);
      expect(Money.tryParseToCents('(12,30)'), -1230);
      expect(Money.tryParseToCents('+7'), 700);
      expect(Money.tryParseToCents('0,01'), 1);
    });

    test('refuse les saisies non monétaires', () {
      expect(Money.tryParseToCents(''), isNull);
      expect(Money.tryParseToCents('abc'), isNull);
      expect(Money.tryParseToCents('--'), isNull);
      expect(() => Money.parseToCents('abc'), throwsFormatException);
    });

    test('fromEuros arrondit au centime le plus proche', () {
      expect(Money.fromEuros(12.345).cents, 1235);
      expect(Money.fromEuros(12.344).cents, 1234);
      expect(Money.fromEuros(10).cents, 1000);
    });
  });

  group('Money - calculs', () {
    test('addition exacte là où les doubles échouent', () {
      var total = Money.zero;
      for (var i = 0; i < 10; i++) {
        total += const Money.fromCents(10);
      }
      expect(total.cents, 100);
      expect(total.format(symbol: true), '1,00\u00A0€');

      // 0.1 + 0.2 en double vaut 0.30000000000000004
      expect(0.1 + 0.2 == 0.3, isFalse);
      expect(
        (Money.fromEuros(0.1) + Money.fromEuros(0.2)).cents,
        Money.fromEuros(0.3).cents,
      );
    });

    test('format signé et groupé', () {
      expect(const Money.fromCents(123456).format(symbol: true, group: true), '1\u202F234,56\u00A0€');
      expect(const Money.fromCents(-5).format(), '-0,05');
      expect(const Money.fromCents(5).format(signed: true), '+0,05');
    });
  });

  group('Transaction - centimes', () {
    test('conserve le montant exact en centimes', () {
      final t = Transaction(
        id: 't1',
        amountCents: 1999,
        category: 'A',
        description: 'x',
        date: DateTime.utc(2026, 1, 1),
        type: TransactionType.expense,
      );
      expect(t.amountCents, 1999);
      expect(t.amount, 19.99);
      expect(t.money.cents, 1999);
    });

    test('la compatibilité API en euros est convertie une seule fois', () {
      final t = Transaction(
        id: 't1',
        amount: 19.99,
        category: 'A',
        description: 'x',
        date: DateTime.utc(2026, 1, 1),
        type: TransactionType.expense,
      );
      expect(t.amountCents, 1999);
    });

    test('copyWith préserve les centimes', () {
      final t = Transaction(
        id: 't1',
        amountCents: 1999,
        category: 'A',
        description: 'x',
        date: DateTime.utc(2026, 1, 1),
        type: TransactionType.expense,
      );
      final copy = t.copyWith(description: 'y');
      expect(copy.amountCents, 1999);
      expect(copy.description, 'y');
    });
  });
}

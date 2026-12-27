import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/loan_terms.dart';

void main() {
  test('prêt immobilier de 25 ans : tableau complet et soldé', () {
    final t = LoanTerms(
      principalCents: 20000000,
      rateBps: 350,
      months: 300,
      firstPayment: DateTime(2027, 1, 5),
      insuranceCents: 3000,
    );
    expect(t.paymentCents, 100125); // 200 000 € à 3,5 % sur 25 ans
    final lines = t.schedule();
    expect(lines, hasLength(300));
    expect(lines.last.remainingCents, 0);
    expect(lines.fold<int>(0, (s, l) => s + l.capitalCents), 20000000);
    for (var i = 1; i < lines.length; i++) {
      expect(lines[i].remainingCents, lessThan(lines[i - 1].remainingCents));
    }
    expect(t.remainingAt(DateTime(2026, 12, 1)), 20000000);
    expect(t.remainingAt(DateTime(2027, 1, 5)), lines.first.remainingCents);
  });

  test('taux nul et données invalides', () {
    final t = LoanTerms(
        principalCents: 100000,
        rateBps: 0,
        months: 3,
        firstPayment: DateTime(2027));
    expect(t.schedule().last.remainingCents, 0);
    expect(LoanTerms.fromJson({'months': 0}), isNull);
    expect(LoanTerms.fromJson(t.toJson())!.months, 3);
  });
}

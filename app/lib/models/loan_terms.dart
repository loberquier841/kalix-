/// Paramètres d'un prêt à taux fixe et tableau d'amortissement indicatif.
/// Montants en centimes entiers.
library;

import 'dart:math' as math;

class LoanTerms {
  final int principalCents;

  /// Taux annuel en points de base (325 = 3,25 %).
  final int rateBps;
  final int months;

  /// Date de la première échéance.
  final DateTime firstPayment;

  /// Assurance emprunteur, payée en plus de la mensualité.
  final int insuranceCents;

  const LoanTerms({
    required this.principalCents,
    required this.rateBps,
    required this.months,
    required this.firstPayment,
    this.insuranceCents = 0,
  });

  double get _monthlyRate => rateBps / 10000 / 12;

  /// Mensualité hors assurance.
  int get paymentCents {
    if (rateBps == 0) return (principalCents / months).ceil();
    final r = _monthlyRate;
    return (principalCents * r / (1 - math.pow(1 + r, -months))).round();
  }

  List<LoanLine> schedule() {
    final lines = <LoanLine>[];
    var balance = principalCents;
    final payment = paymentCents;
    for (var i = 0; i < months && balance > 0; i++) {
      final interest = (balance * _monthlyRate).round();
      // La dernière échéance solde le restant exact.
      final capital = (i == months - 1 || payment - interest >= balance)
          ? balance
          : payment - interest;
      balance -= capital;
      lines.add(LoanLine(
        date: DateTime(firstPayment.year, firstPayment.month + i,
            math.min(firstPayment.day, 28)),
        capitalCents: capital,
        interestCents: interest,
        remainingCents: balance,
      ));
    }
    return lines;
  }

  /// Capital restant dû après les échéances passées à la date [at].
  int remainingAt(DateTime at) {
    var left = principalCents;
    for (final line in schedule()) {
      if (line.date.isAfter(at)) break;
      left = line.remainingCents;
    }
    return left;
  }

  Map<String, dynamic> toJson() => {
        'principalCents': principalCents,
        'rateBps': rateBps,
        'months': months,
        'firstPayment': firstPayment.toIso8601String(),
        'insuranceCents': insuranceCents,
      };

  static LoanTerms? fromJson(Object? json) {
    if (json is! Map) return null;
    final principal = (json['principalCents'] as num?)?.toInt() ?? 0;
    final months = (json['months'] as num?)?.toInt() ?? 0;
    final first = DateTime.tryParse('${json['firstPayment']}');
    if (principal <= 0 || months <= 0 || months > 600 || first == null) {
      return null;
    }
    return LoanTerms(
      principalCents: principal,
      rateBps: (json['rateBps'] as num?)?.toInt() ?? 0,
      months: months,
      firstPayment: first,
      insuranceCents: (json['insuranceCents'] as num?)?.toInt() ?? 0,
    );
  }
}

class LoanLine {
  final DateTime date;
  final int capitalCents;
  final int interestCents;
  final int remainingCents;

  const LoanLine({
    required this.date,
    required this.capitalCents,
    required this.interestCents,
    required this.remainingCents,
  });
}

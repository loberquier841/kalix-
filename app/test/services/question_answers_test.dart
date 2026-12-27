import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/models/transaction_document.dart';
import 'package:kalix/services/ai/question_answers.dart';

var _n = 0;
Transaction tx(String label, String category, int cents, DateTime date,
        [TransactionType type = TransactionType.expense]) =>
    Transaction(
        id: 't${_n++}',
        amountCents: cents,
        category: category,
        description: label,
        date: date,
        type: type);

TransactionDocument doc(Transaction t, String name) => TransactionDocument(
    id: 'd${_n++}',
    transactionId: t.id,
    fileName: name,
    relativePath: name,
    mimeType: 'application/pdf',
    sizeBytes: 1,
    createdAt: '2026-12-01T00:00:00Z',
    updatedAt: '2026-12-01T00:00:00Z');

class _NoNetwork extends HttpOverrides {
  int attempts = 0;
  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw StateError('réseau interdit');
  }
}

void main() {
  final now = DateTime(2026, 12, 20);
  final jan = tx('EDF', 'Électricité', 8000, DateTime(2026, 1, 5));
  final feb = tx('EDF', 'Électricité', 8200, DateTime(2026, 2, 5));
  final all = [
    tx('Chez Paul', 'Restaurants', 2550, DateTime(2026, 12, 3)),
    tx('Sushi', 'Restaurants', 1800, DateTime(2026, 12, 8)),
    tx('Sushi', 'Restaurants', 900, DateTime(2026, 11, 8)),
    tx('Remb', 'Restaurants', 500, DateTime(2026, 12, 9), TransactionType.refund),
    jan,
    feb,
  ];
  final docs = [doc(jan, 'edf-janvier.pdf'), doc(feb, 'edf-fevrier.pdf')];
  String? ask(String q) => answerDataQuestion(
      question: q, transactions: all, documents: docs, now: now);

  test('total exact d’une catégorie sur la période demandée', () {
    expect(ask('combien j’ai dépensé en restau ce mois-ci'), contains('38,50'));
    expect(ask('Combien j’ai dépensé au resto le mois dernier ?'),
        contains('9,00'));
    expect(ask('combien en électricité en janvier'), contains('80,00'));
  });

  test('sans donnée : refus honnête, aucun chiffre', () {
    final a = ask('combien j’ai dépensé en jardinage ce mois-ci')!;
    expect(a, contains('aucune dépense'));
    expect(a, isNot(matches(r'\d,\d\d')));
  });

  test('factures d’un mois : exactement celles-là', () {
    final a = ask('montre mes factures de janvier')!;
    expect(a, contains('edf-janvier.pdf'));
    expect(a, isNot(contains('edf-fevrier.pdf')));
    expect(ask('montre mes factures de mars'), contains('Aucun justificatif'));
  });

  test('quand ai-je payé la facture', () {
    expect(ask('quand j’ai payé la facture d’électricité'),
        contains('05/02/2026'));
  });

  test('les autres questions sont laissées à la suite', () {
    expect(ask('quel est mon solde ?'), isNull);
    expect(ask('mes objectifs'), isNull);
  });

  test('dix questions sans aucune connexion réseau', () {
    final guard = _NoNetwork();
    HttpOverrides.runWithHttpOverrides(() {
      for (var i = 0; i < 10; i++) {
        ask('combien en restau ce mois-ci');
        ask('montre mes factures de février');
      }
    }, guard);
    expect(guard.attempts, 0);
  });
}

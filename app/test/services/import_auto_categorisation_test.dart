import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/transaction.dart';
import 'package:kalix/services/import_service.dart';
import 'package:kalix/services/transaction_rule_service.dart';

void main() {
  Transaction importedFrom(String csv) => ImportService.analyzeCsv(csv)
      .rows
      .single
      .prepared!
      .toTransaction();

  final rules = TransactionRuleService();

  test('une ligne de relevé sans catégorie est classée automatiquement', () {
    final tx = importedFrom('date;libelle;montant\n10/03/2026;CB CARREFOUR CITY;-42,10\n');
    expect(rules.apply(tx).category, 'Alimentation');
  });

  for (final placeholder in ['Autre', 'Autres', 'Non classée', 'autre']) {
    test('« $placeholder » compte comme non classée', () {
      final tx = Transaction(
        id: '1', amountCents: 1299, category: placeholder,
        description: 'NETFLIX.COM', date: DateTime(2026), type: TransactionType.expense);
      expect(rules.apply(tx).category, 'Abonnements');
    });
  }

  test('une catégorie choisie n’est jamais remplacée', () {
    final tx = importedFrom(
        'date;libelle;montant;categorie\n10/03/2026;CB CARREFOUR CITY;-42,10;Cadeaux\n');
    expect(rules.apply(tx).category, 'Cadeaux');
  });
}

import 'package:flutter/material.dart';

import '../models/money.dart';
import '../services/privacy_service.dart';
import '../services/report_service.dart';

const _months = [
  'janvier', 'février', 'mars', 'avril', 'mai', 'juin', 'juillet', 'août',
  'septembre', 'octobre', 'novembre', 'décembre',
];

/// Résumé du mois écoulé, présenté sans rien demander.
Future<void> showMonthRecap(BuildContext context, PeriodReport report) {
  String euros(double v) => PrivacyService.mask(
      Money.fromEuros(v).format(symbol: true, group: true));
  final change = report.expensesVariation;
  return showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Ton résumé de ${_months[report.month.month - 1]}'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Revenus : ${euros(report.income)}'),
            Text('Dépenses : ${euros(report.expenses)}'),
            Text(report.balance >= 0
                ? 'Mis de côté : ${euros(report.balance)}'
                : 'Dépensé en plus : ${euros(-report.balance)}'),
            if (change != null)
              Text('Dépenses ${change >= 0 ? 'en hausse' : 'en baisse'} de '
                  '${(change.abs() * 100).round()} % sur le mois d’avant.'),
            if (report.topCategories.isNotEmpty) ...[
              const SizedBox(height: 12),
              const Text('Principales dépenses',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              for (final c in report.topCategories.take(3))
                Text('${c.category} : ${euros(c.total)}'),
            ],
          ],
        ),
      ),
      actions: [
        FilledButton(
            onPressed: () => Navigator.pop(ctx), child: const Text('Fermer')),
      ],
    ),
  );
}

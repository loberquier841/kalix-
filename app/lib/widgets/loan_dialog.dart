import 'package:flutter/material.dart';

import '../models/date_text.dart';
import '../models/loan_terms.dart';
import '../models/money.dart';

/// Saisie d'un prêt puis tableau d'amortissement indicatif. Renvoie les
/// paramètres à enregistrer, ou `null` si la personne ferme.
class LoanDialog extends StatefulWidget {
  const LoanDialog({super.key, this.initial});

  final LoanTerms? initial;

  @override
  State<LoanDialog> createState() => _LoanDialogState();
}

class _LoanDialogState extends State<LoanDialog> {
  late final TextEditingController _amount = TextEditingController(
      text: widget.initial == null ? '' : _money(widget.initial!.principalCents));
  late final TextEditingController _rate = TextEditingController(
      text: widget.initial == null
          ? ''
          : (widget.initial!.rateBps / 100).toString().replaceAll('.', ','));
  late final TextEditingController _months = TextEditingController(
      text: widget.initial == null ? '' : '${widget.initial!.months}');
  late final TextEditingController _insurance = TextEditingController(
      text: (widget.initial?.insuranceCents ?? 0) == 0
          ? ''
          : _money(widget.initial!.insuranceCents));
  late DateTime _first = widget.initial?.firstPayment ?? DateTime.now();

  static String _money(int cents) => Money.fromCents(cents).format(group: true);

  LoanTerms? get _terms {
    final principal = Money.tryParseToCents(_amount.text);
    final rate = double.tryParse(_rate.text.trim().replaceAll(',', '.'));
    final months = int.tryParse(_months.text.trim());
    final insurance = _insurance.text.trim().isEmpty
        ? 0
        : Money.tryParseToCents(_insurance.text);
    if (principal == null || principal <= 0 || insurance == null || insurance < 0) {
      return null;
    }
    if (rate == null || rate < 0 || rate > 30) return null;
    if (months == null || months < 1 || months > 600) return null;
    return LoanTerms(
      principalCents: principal,
      rateBps: (rate * 100).round(),
      months: months,
      firstPayment: _first,
      insuranceCents: insurance,
    );
  }

  @override
  void dispose() {
    _amount.dispose();
    _rate.dispose();
    _months.dispose();
    _insurance.dispose();
    super.dispose();
  }

  Widget _field(TextEditingController c, String label) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(labelText: label),
        onChanged: (_) => setState(() {}),
      );

  String _summary(LoanTerms t) {
    final lines = t.schedule();
    final interest = lines.fold<int>(0, (s, l) => s + l.interestCents);
    final years = t.months % 12 == 0
        ? '${t.months ~/ 12} ans'
        : '${t.months} mois';
    return 'Mensualité : ${_money(t.paymentCents + t.insuranceCents)}'
        '${t.insuranceCents > 0 ? ' dont ${_money(t.insuranceCents)} d’assurance' : ''}\n'
        'Durée : $years. Intérêts au total : ${_money(interest)}\n'
        'Restant dû aujourd’hui : ${_money(t.remainingAt(DateTime.now()))}';
  }

  @override
  Widget build(BuildContext context) {
    final terms = _terms;
    final lines = terms?.schedule() ?? const <LoanLine>[];
    return AlertDialog(
      title: const Text('Prêt ou crédit'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _field(_amount, 'Montant emprunté'),
            _field(_rate, 'Taux annuel fixe (%)'),
            _field(_months, 'Durée (mois)'),
            _field(_insurance, 'Assurance par mois (facultatif)'),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Première échéance'),
              subtitle: Text(DateText.day(_first)),
              onTap: () async {
                final d = await showDatePicker(
                  context: context,
                  initialDate: _first,
                  firstDate: DateTime(1990),
                  lastDate: DateTime(2100),
                );
                if (d != null) setState(() => _first = d);
              },
            ),
            if (terms != null) ...[
              Text(_summary(terms)),
              const SizedBox(height: 8),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text('Tableau mois par mois'),
                children: [
                  SizedBox(
                    height: 220,
                    width: 320,
                    child: ListView.builder(
                      itemCount: lines.length,
                      itemBuilder: (_, i) => Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Text(
                          '${DateText.day(lines[i].date)} : capital '
                          '${_money(lines[i].capitalCents)}, intérêts '
                          '${_money(lines[i].interestCents)}, reste '
                          '${_money(lines[i].remainingCents)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const Text(
                'Calcul indicatif : le tableau de ta banque fait foi.',
                style: TextStyle(fontSize: 11),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Fermer'),
        ),
        FilledButton(
          onPressed: terms == null ? null : () => Navigator.pop(context, terms),
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

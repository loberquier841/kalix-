import '../services/exchange_rate.dart';
import 'package:flutter/material.dart';

import '../models/money.dart';
import '../models/transaction.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../services/trips_service.dart';
import '../ui/user_error.dart';

class TripsPage extends StatefulWidget {
  const TripsPage({super.key});

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage> {
  List<Trip> _trips = const [];
  List<Transaction> _transactions = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final trips = await TripsService.load();
      final transactions = await DatabaseService.instance
          .getTransactions(userId: AppScope.activeUserId);
      if (!mounted) return;
      setState(() {
        _trips = trips;
        _transactions = transactions;
      });
    } catch (e) {
      if (mounted) setState(() => _error = userError(e));
    }
  }

  Future<void> _store(List<Trip> next) async {
    await TripsService.save(next);
    if (mounted) setState(() => _trips = next);
  }

  Future<void> _add() async {
    final trip = await showDialog<Trip>(
        context: context, builder: (_) => const _TripDialog());
    if (trip != null) await _store([..._trips, trip]);
  }

  /// Saisie dans la devise du voyage, enregistrée en euros.
  Future<void> _addExpense(Trip trip) async {
    final messenger = ScaffoldMessenger.of(context);
    var label = '', amount = '';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Dépense en ${trip.currency}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              decoration: const InputDecoration(labelText: 'Pour quoi'),
              onChanged: (v) => label = v),
          TextField(
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration:
                  InputDecoration(labelText: 'Montant (${trip.currency})'),
              onChanged: (v) => amount = v),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Ajouter')),
        ],
      ),
    );
    final value = double.tryParse(amount.replaceAll(',', '.').trim()) ?? 0;
    if (ok != true || value <= 0) return;
    final rate = await ExchangeRate.toEuro(trip.currency);
    if (rate == null) {
      messenger.showSnackBar(const SnackBar(
          content: Text('Aucun taux connu : réessaie avec Internet.')));
      return;
    }
    final now = DateTime.now();
    final euros = (value * rate.toEur * 100).round();
    await DatabaseService.instance.insertTransaction(
      Transaction(
        id: 'voyage_${now.microsecondsSinceEpoch}',
        amountCents: euros,
        category: 'Voyage',
        description: trip.currency == 'EUR'
            ? label.trim()
            : '${label.trim()} (${value.toStringAsFixed(2)} ${trip.currency})',
        date: now,
        type: TransactionType.expense,
        tags: [trip.name],
      ),
      userId: AppScope.activeUserId,
    );
    if (rate.stale) {
      messenger.showSnackBar(SnackBar(
          content: Text('Hors ligne : taux du '
              '${rate.date.day}/${rate.date.month}, pas à jour.')));
    }
    await _load();
  }

  String _euros(int cents) =>
      Money.fromCents(cents).format(symbol: true, group: true);

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    return Scaffold(
      appBar: AppBar(title: const Text('Voyage')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Donne à tes dépenses de voyage une étiquette au nom du '
              'voyage : KALIX les additionne ici.'),
          const SizedBox(height: 12),
          if (_error != null)
            Text('Liste illisible : $_error')
          else
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.luggage_outlined),
              label: const Text('Nouveau voyage'),
            ),
          for (final trip in _trips)
            ListTile(
              title: Text(trip.name),
              subtitle: Text(
                  '${_euros(trip.spent(_transactions))} sur ${_euros(trip.budgetCents)}\n'
                  '${_euros(trip.perDay(_transactions, now))} par jour restant'),
              isThreeLine: true,
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                IconButton(
                  tooltip: 'Ajouter une dépense',
                  icon: const Icon(Icons.add),
                  onPressed: () => _addExpense(trip),
                ),
                IconButton(
                  tooltip: 'Supprimer',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _store(
                      [for (final t in _trips) if (!identical(t, trip)) t]),
                ),
              ]),
            ),
        ],
      ),
    );
  }
}

class _TripDialog extends StatefulWidget {
  const _TripDialog();

  @override
  State<_TripDialog> createState() => _TripDialogState();
}

class _TripDialogState extends State<_TripDialog> {
  final _name = TextEditingController();
  final _budget = TextEditingController();
  DateTime _end = DateTime.now().add(const Duration(days: 7));
  String _currency = 'EUR';
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _budget.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouveau voyage'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Nom')),
            TextField(
                controller: _budget,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(labelText: 'Budget ($_currency)')),
            DropdownButtonFormField<String>(
              initialValue: _currency,
              decoration: const InputDecoration(labelText: 'Devise sur place'),
              items: [
                for (final c in ExchangeRate.currencies)
                  DropdownMenuItem(value: c, child: Text(c))
              ],
              onChanged: (v) => setState(() => _currency = v ?? 'EUR'),
            ),
            TextButton(
              onPressed: () async {
                final picked = await showDatePicker(
                    context: context,
                    initialDate: _end,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 730)));
                if (picked != null && mounted) setState(() => _end = picked);
              },
              child: Text('Retour le ${_end.day}/${_end.month}/${_end.year}'),
            ),
            if (_error != null) Text(_error!),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler')),
        FilledButton(
          onPressed: _busy
              ? null
              : () async {
            final cents = ((double.tryParse(_budget.text
                            .replaceAll(',', '.')
                            .replaceAll(' ', '')) ??
                        0) *
                    100)
                .round();
            if (_name.text.trim().isEmpty || cents <= 0) {
              setState(() => _error = 'Indique un nom et un budget.');
              return;
            }
            setState(() => _busy = true);
            final rate = await ExchangeRate.toEuro(_currency);
            if (!context.mounted) return;
            if (rate == null) {
              setState(() {
                _busy = false;
                _error = 'Aucun taux connu : réessaie avec Internet.';
              });
              return;
            }
            Navigator.of(context).pop(Trip(
                _name.text.trim(), (cents * rate.toEur).round(), _end,
                currency: _currency));
          },
          child: const Text('Créer'),
        ),
      ],
    );
  }
}

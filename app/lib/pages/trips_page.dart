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
              trailing: IconButton(
                tooltip: 'Supprimer',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _store(
                    [for (final t in _trips) if (!identical(t, trip)) t]),
              ),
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
                decoration: const InputDecoration(labelText: 'Budget (€)')),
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
          onPressed: () {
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
            Navigator.of(context).pop(Trip(_name.text.trim(), cents, _end));
          },
          child: const Text('Créer'),
        ),
      ],
    );
  }
}

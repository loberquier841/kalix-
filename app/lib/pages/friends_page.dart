import 'package:flutter/material.dart';

import '../models/money.dart';
import '../services/friends_service.dart';
import '../ui/user_error.dart';

/// Qui doit quoi à qui. Aucun paiement : KALIX ne fait que compter.
class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});

  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  List<SharedExpense> _expenses = const [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final expenses = await FriendsService.load();
      if (mounted) setState(() => _expenses = expenses);
    } catch (e) {
      // Illisible : on ne propose pas d'écrire par-dessus.
      if (mounted) setState(() => _error = userError(e));
    }
  }

  Future<void> _store(List<SharedExpense> next) async {
    await FriendsService.save(next);
    if (mounted) setState(() => _expenses = next);
  }

  Future<void> _add() async {
    final added = await showDialog<SharedExpense>(
        context: context, builder: (_) => const _ExpenseDialog());
    if (added != null) await _store([..._expenses, added]);
  }

  String _euros(int cents) =>
      Money.fromCents(cents).format(symbol: true, group: true);

  @override
  Widget build(BuildContext context) {
    final transfers = settleUp(_expenses);
    return Scaffold(
      appBar: AppBar(title: const Text('Entre amis')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_error != null)
            Text('Liste illisible : $_error')
          else
            FilledButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.group_add_outlined),
              label: const Text('Ajouter une dépense partagée'),
            ),
          const SizedBox(height: 16),
          if (transfers.isEmpty)
            const Text('Personne ne doit rien à personne.')
          else
            for (final t in transfers)
              ListTile(
                title: Text('${t.from} doit ${_euros(t.cents)} à ${t.to}'),
                trailing: TextButton(
                  onPressed: () => _store([
                    ..._expenses,
                    SharedExpense(
                      id: '${DateTime.now().microsecondsSinceEpoch}',
                      label: 'Remboursement',
                      amountCents: t.cents,
                      paidBy: t.from,
                      participants: [t.to],
                      date: DateTime.now(),
                    ),
                  ]),
                  child: const Text('C’est réglé'),
                ),
              ),
          const Divider(),
          for (final e in _expenses.reversed)
            ListTile(
              title: Text(e.label),
              subtitle: Text('${e.paidBy} a payé ${_euros(e.amountCents)} '
                  'pour ${e.participants.join(', ')}'),
              trailing: IconButton(
                tooltip: 'Supprimer',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _store(
                    [for (final x in _expenses) if (x.id != e.id) x]),
              ),
            ),
        ],
      ),
    );
  }
}

class _ExpenseDialog extends StatefulWidget {
  const _ExpenseDialog();

  @override
  State<_ExpenseDialog> createState() => _ExpenseDialogState();
}

class _ExpenseDialogState extends State<_ExpenseDialog> {
  final _label = TextEditingController();
  final _amount = TextEditingController();
  final _paidBy = TextEditingController(text: 'Moi');
  final _with = TextEditingController();
  bool _remind = false;
  String? _error;

  @override
  void dispose() {
    _label.dispose();
    _amount.dispose();
    _paidBy.dispose();
    _with.dispose();
    super.dispose();
  }

  void _ok() {
    final cents = ((double.tryParse(_amount.text
                    .replaceAll(',', '.')
                    .replaceAll(' ', '')) ??
                0) *
            100)
        .round();
    final payer = _paidBy.text.trim();
    final people = {
      payer,
      for (final p in _with.text.split(',')) p.trim(),
    }..remove('');
    if (cents <= 0 || payer.isEmpty || people.length < 2) {
      setState(() =>
          _error = 'Indique un montant, qui a payé et avec qui partager.');
      return;
    }
    final now = DateTime.now();
    Navigator.of(context).pop(SharedExpense(
      id: '${now.microsecondsSinceEpoch}',
      label: _label.text.trim().isEmpty ? 'Dépense' : _label.text.trim(),
      amountCents: cents,
      paidBy: payer,
      participants: people.toList(),
      date: now,
      remindOn: _remind ? now.add(const Duration(days: 7)) : null,
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Dépense partagée'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
                controller: _label,
                decoration: const InputDecoration(labelText: 'Pour quoi')),
            TextField(
                controller: _amount,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: 'Montant (€)')),
            TextField(
                controller: _paidBy,
                decoration: const InputDecoration(labelText: 'Payé par')),
            TextField(
                controller: _with,
                decoration: const InputDecoration(
                    labelText: 'Avec qui (noms séparés par des virgules)')),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Me le rappeler dans 7 jours'),
              value: _remind,
              onChanged: (v) => setState(() => _remind = v),
            ),
            if (_error != null) Text(_error!),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Annuler')),
        FilledButton(onPressed: _ok, child: const Text('Ajouter')),
      ],
    );
  }
}

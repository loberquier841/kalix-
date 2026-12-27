import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/money.dart';
import '../services/family_service.dart';
import '../services/kalix_cloud_service.dart';
import '../ui/user_error.dart';
import 'cloud_account_page.dart';

/// Budget commun à deux ou en famille. Les comptes personnels restent privés.
class FamilyPage extends StatefulWidget {
  const FamilyPage({super.key, this.service});

  /// Pour les essais.
  final FamilyService? service;

  @override
  State<FamilyPage> createState() => _FamilyPageState();
}

class _FamilyPageState extends State<FamilyPage> {
  late final FamilyService _service =
      widget.service ?? FamilyService(CloudAccountPage.service);
  List<FamilyGroup> _groups = const [];
  int _selected = 0;
  bool _busy = false;
  String? _error;

  bool get _connected => _service.cloud.session != null;

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (_connected) _load();
    // Les dépenses des autres arrivent sans rien toucher.
    _timer = Timer.periodic(const Duration(seconds: 30), (_) {
      if (_connected && !_busy) _refresh();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final groups = await _service.sync();
      if (mounted) setState(() => _groups = groups);
    } catch (_) {
      // Hors ligne : la liste affichée reste.
    }
  }

  Future<void> _load() => _run(() async {});

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
    } on CloudException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(userError(e))));
    }
    try {
      final groups = await _service.sync();
      if (mounted) setState(() => _groups = groups);
    } catch (e) {
      if (mounted) {
        setState(() => _error =
            e is CloudException ? e.message : 'Serveur injoignable.');
      }
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<List<String>?> _ask(String title, List<String> labels,
      {String action = 'Valider'}) async {
    final values = List.filled(labels.length, '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < labels.length; i++)
            TextField(
              autofocus: i == 0,
              decoration: InputDecoration(labelText: labels[i]),
              keyboardType: labels[i].contains('€')
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              onChanged: (v) => values[i] = v.trim(),
            ),
        ]),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
        ],
      ),
    );
    return ok == true ? values : null;
  }

  static int? _cents(String text) {
    final value = double.tryParse(text.replaceAll(',', '.').trim());
    return value == null || value < 0 ? null : (value * 100).round();
  }

  String _euros(int cents) =>
      Money.fromCents(cents).format(symbol: true, group: true);

  Future<void> _create() async {
    final v = await _ask('Nouveau groupe', ['Nom (Couple, Maison…)'],
        action: 'Créer');
    if (v != null && v[0].isNotEmpty) {
      await _run(() => _service.create(v[0]));
    }
  }

  Future<void> _join() async {
    final v = await _ask('Rejoindre', ['Code d’invitation'],
        action: 'Rejoindre');
    if (v != null && v[0].isNotEmpty) await _run(() => _service.join(v[0]));
  }

  Future<void> _invite(FamilyGroup group) async {
    final role = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(title: const Text('Droits'), children: [
        for (final r in familyRoles.entries.where((r) => r.key != 'admin'))
          SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, r.key),
              child: Text(r.value)),
      ]),
    );
    if (role == null) return;
    String? code;
    await _run(() async => code = await _service.invite(group.id, role));
    if (code == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Code d’invitation'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          SelectableText(code!,
              style: const TextStyle(fontSize: 22, letterSpacing: 1)),
          const SizedBox(height: 8),
          const Text('Valable 7 jours, pour une seule personne. Elle doit '
              'avoir son compte KALIX.'),
        ]),
        actions: [
          TextButton(
              onPressed: () {
                Clipboard.setData(ClipboardData(text: code!));
                Navigator.pop(ctx);
              },
              child: const Text('Copier')),
        ],
      ),
    );
  }

  Future<bool> _confirm(String title, String text, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(text),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Annuler')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(action)),
          ],
        ),
      ) ??
      false;

  @override
  Widget build(BuildContext context) {
    if (!_connected) {
      return Scaffold(
        appBar: AppBar(title: const Text('Famille')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Text(
                  'Partage un budget à deux ou en famille. Chacun garde ses '
                  'comptes privés ; seules les dépenses que tu ajoutes ici '
                  'sont partagées, chiffrées.',
                  textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () async {
                  await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => const CloudAccountPage()));
                  if (mounted && _connected) await _load();
                },
                child: const Text('Me connecter'),
              ),
            ]),
          ),
        ),
      );
    }
    final group = _groups.isEmpty
        ? null
        : _groups[_selected.clamp(0, _groups.length - 1)];
    return Scaffold(
      appBar: AppBar(title: const Text('Famille'), actions: [
        IconButton(
            tooltip: 'Actualiser',
            onPressed: _busy ? null : _load,
            icon: const Icon(Icons.refresh)),
        PopupMenuButton<String>(
          tooltip: 'Groupes',
          onSelected: (v) => v == 'new' ? _create() : _join(),
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'new', child: Text('Créer un groupe')),
            PopupMenuItem(value: 'join', child: Text('Rejoindre avec un code')),
          ],
        ),
      ]),
      floatingActionButton: group?.canWrite == true
          ? FloatingActionButton.extended(
              onPressed: _busy ? null : () => _addExpense(group!),
              icon: const Icon(Icons.add),
              label: const Text('Dépense'),
            )
          : null,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          if (_busy) const LinearProgressIndicator(),
          if (_error != null) Text(_error!),
          if (group == null && !_busy && _error == null) ...[
            const Text('Aucun groupe pour l’instant.'),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: _create, child: const Text('Créer un groupe')),
            const SizedBox(height: 8),
            OutlinedButton(
                onPressed: _join, child: const Text('J’ai un code')),
          ],
          if (_groups.length > 1)
            Wrap(spacing: 8, children: [
              for (var i = 0; i < _groups.length; i++)
                ChoiceChip(
                  label: Text(_groups[i].data?.name ?? 'En attente'),
                  selected: _groups[i] == group,
                  onSelected: (_) => setState(() => _selected = i),
                ),
            ]),
          if (group != null) ..._groupView(group),
        ],
      ),
    );
  }

  Future<void> _addExpense(FamilyGroup group) async {
    final v = await _ask('Dépense commune', ['Pour quoi', 'Montant (€)'],
        action: 'Ajouter');
    if (v == null) return;
    final cents = _cents(v[1]);
    if (v[0].isEmpty || cents == null || cents == 0) return;
    await _run(
        () => _service.addExpense(group.id, v[0], cents, DateTime.now()));
  }

  Future<void> _setAmount(
      String title, void Function(FamilyData, int) apply, String id) async {
    final v = await _ask(title, ['Montant par mois (€)']);
    final cents = v == null ? null : _cents(v[0]);
    if (cents != null) {
      await _run(() => _service.update(id, (d) => apply(d, cents)));
    }
  }

  List<Widget> _groupView(FamilyGroup group) {
    final data = group.data;
    if (data == null) {
      final me = group.members.firstWhere((m) => m.userId == group.me);
      return [
        Card(
          child: ListTile(
            title: const Text('En attente de l’administrateur'),
            subtitle: Text('Donne-lui ce code de vérification : '
                '${FamilyService.fingerprint(me.pub)}'),
          ),
        ),
        TextButton(
            onPressed: () => _run(() => _service.leave(group.id)),
            child: const Text('Annuler ma demande')),
      ];
    }
    final month = DateTime.now();
    String who(String id) {
      if (id == group.me) return 'Moi';
      for (final m in group.members) {
        if (m.userId == id) return m.email.split('@').first;
      }
      return 'Ancien membre';
    }

    final spent = data.spentIn(month);
    final adults = [
      for (final m in group.members)
        if (m.ready && (m.role == 'admin' || m.role == 'membre')) m.userId
    ];
    final balances = data.balances(month, adults);
    final expenses = [...data.expenses]
      ..sort((a, b) => b.date.compareTo(a.date));
    return [
      Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(data.name, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(data.budgetCents == 0
                ? '${_euros(spent)} dépensés ce mois-ci'
                : '${_euros(spent)} sur ${_euros(data.budgetCents)} ce mois-ci'),
            if (data.budgetCents > 0) ...[
              const SizedBox(height: 8),
              LinearProgressIndicator(
                  value: (spent / data.budgetCents).clamp(0, 1).toDouble()),
            ],
            if (group.canWrite && group.role != 'enfant')
              TextButton(
                  onPressed: () => _setAmount('Budget commun',
                      (d, c) => d.budgetCents = c, group.id),
                  child: const Text('Fixer le budget')),
          ]),
        ),
      ),
      if (adults.length > 1)
        Card(
          child: Column(children: [
            const ListTile(title: Text('Équilibre du mois, à parts égales')),
            for (final b in balances.entries)
              ListTile(
                dense: true,
                title: Text(who(b.key)),
                trailing: Text(b.value >= 0
                    ? 'à recevoir ${_euros(b.value)}'
                    : 'doit ${_euros(-b.value)}'),
              ),
          ]),
        ),
      Card(
        child: Column(children: [
          ListTile(
            title: const Text('Membres'),
            trailing: group.isAdmin
                ? TextButton(
                    onPressed: () => _invite(group),
                    child: const Text('Inviter'))
                : null,
          ),
          for (final m in group.members)
            ListTile(
              title: Text(m.userId == group.me ? 'Moi' : m.email),
              subtitle: Text([
                familyRoles[m.role] ?? m.role,
                if (data.caps[m.userId] != null)
                  'plafond ${_euros(data.caps[m.userId]!)}',
                if (!m.ready)
                  'en attente, code ${FamilyService.fingerprint(m.pub)}',
              ].join(' · ')),
              trailing: !group.isAdmin || m.userId == group.me
                  ? null
                  : PopupMenuButton<String>(
                      tooltip: 'Gérer ce membre',
                      onSelected: (action) async {
                        if (action == 'accept') {
                          if (await _confirm(
                              'Donner accès à ${m.email} ?',
                              'Vérifie avec cette personne que son code est '
                                  'bien ${FamilyService.fingerprint(m.pub)}.',
                              'Le code correspond')) {
                            await _run(() => _service.accept(group, m));
                          }
                        } else if (action == 'cap') {
                          await _setAmount('Plafond de ${m.email}',
                              (d, c) => d.caps[m.userId] = c, group.id);
                        } else if (await _confirm(
                            'Retirer ${m.email} ?',
                            'Cette personne ne pourra plus lire ni modifier le '
                                'budget commun.',
                            'Retirer')) {
                          await _run(
                              () => _service.remove(group.id, m.userId));
                        }
                      },
                      itemBuilder: (_) => [
                        if (!m.ready)
                          const PopupMenuItem(
                              value: 'accept', child: Text('Donner accès')),
                        if (m.role == 'enfant')
                          const PopupMenuItem(
                              value: 'cap', child: Text('Fixer un plafond')),
                        const PopupMenuItem(
                            value: 'remove', child: Text('Retirer')),
                      ],
                    ),
            ),
        ]),
      ),
      for (final e in expenses.take(100))
        ListTile(
          title: Text(e.label),
          subtitle: Text('${who(e.by)}, ${e.date.day}/${e.date.month}'),
          trailing: Row(mainAxisSize: MainAxisSize.min, children: [
            Text(_euros(e.cents)),
            if (group.canWrite && (e.by == group.me || group.isAdmin))
              IconButton(
                tooltip: 'Supprimer',
                icon: const Icon(Icons.delete_outline),
                onPressed: () => _run(() => _service.update(
                    group.id,
                    (d) => d.expenses.removeWhere((x) => x.id == e.id))),
              ),
          ]),
        ),
      TextButton(
        onPressed: () async {
          final admin = group.isAdmin;
          if (await _confirm(
              admin ? 'Supprimer le groupe ?' : 'Quitter le groupe ?',
              admin
                  ? 'Les dépenses communes seront effacées pour tout le monde.'
                  : 'Tu n’auras plus accès à ce budget.',
              admin ? 'Supprimer' : 'Quitter')) {
            await _run(() => admin
                ? _service.dissolve(group.id)
                : _service.leave(group.id));
          }
        },
        child: Text(group.isAdmin ? 'Supprimer le groupe' : 'Quitter'),
      ),
    ];
  }
}

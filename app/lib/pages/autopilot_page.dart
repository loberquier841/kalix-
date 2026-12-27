import 'package:flutter/material.dart';

import '../models/nav_index.dart';
import '../services/app_scope.dart';
import '../services/autopilot_service.dart';
import '../services/database_service.dart';
import '../services/subscription_suggestion_service.dart';

/// Ce que KALIX fait tout seul, et ce qu'il propose.
class AutopilotPage extends StatefulWidget {
  final void Function(int index) onNavigate;
  const AutopilotPage({super.key, required this.onNavigate});

  @override
  State<AutopilotPage> createState() => _AutopilotPageState();
}

class _AutopilotPageState extends State<AutopilotPage> {
  bool _auto = false;
  int _pending = 0;
  int _subscriptions = 0;
  String? _message;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final user = AppScope.activeUserId;
    final db = DatabaseService.instance;
    final auto = await AutopilotService.isEnabled(userId: user);
    final pending = await AutopilotService.pending(userId: user);
    final suggestions = SubscriptionSuggestionService.suggest(
      transactions: await db.getTransactions(userId: user),
      rules: await db.getRecurringTransactions(userId: user),
      now: DateTime.now(),
    );
    if (!mounted) return;
    setState(() {
      _auto = auto;
      _pending = pending.length;
      _subscriptions = suggestions.length;
    });
  }

  Future<void> _categorize() async {
    final done = await AutopilotService.run(userId: AppScope.activeUserId);
    _message = '$done opération(s) rangée(s).';
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Card(
            child: SwitchListTile(
              title: const Text('Ranger automatiquement'),
              subtitle: const Text(
                  'À l’ouverture, les opérations sans catégorie sont rangées '
                  'd’après tes règles. Tes choix ne sont jamais modifiés.'),
              value: _auto,
              onChanged: (v) async {
                await AutopilotService.setEnabled(v,
                    userId: AppScope.activeUserId);
                if (mounted) setState(() => _auto = v);
              },
            ),
          ),
          Card(
            child: ListTile(
              title: Text('$_pending opération(s) à ranger'),
              trailing: FilledButton(
                onPressed: _pending == 0 ? null : _categorize,
                child: const Text('Ranger'),
              ),
            ),
          ),
          Card(
            child: ListTile(
              title: Text('$_subscriptions abonnement(s) repéré(s)'),
              subtitle: const Text('À confirmer un par un dans Récurrences.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => widget.onNavigate(navIndex('Récurrences')),
            ),
          ),
          Card(
            child: ListTile(
              title: const Text('Récurrences et alertes'),
              subtitle: const Text(
                  'Les opérations récurrentes sont créées à leur date ; les '
                  'alertes se règlent dans Paramètres.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => widget.onNavigate(navIndex('Paramètres')),
            ),
          ),
          if (_message != null) Text(_message!),
        ],
      ),
    );
  }
}

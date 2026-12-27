import 'package:flutter/material.dart';

import '../services/kalix_cloud_service.dart';
import '../services/premium_gate.dart';
import 'tena_card.dart';

/// Vérification de l'adresse et espace créateur, sous la fiche du compte.
class CloudAccountExtras extends StatefulWidget {
  final KalixCloudService service;
  const CloudAccountExtras({super.key, required this.service});

  @override
  State<CloudAccountExtras> createState() => _CloudAccountExtrasState();
}

class _CloudAccountExtrasState extends State<CloudAccountExtras> {
  final _code = TextEditingController();
  CloudProfile? _me;
  Map<String, int> _stats = const {};
  List<CloudFeedback> _feedback = const [];
  String? _message;

  @override
  void initState() {
    super.initState();
    _run(_load);
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final me = await widget.service.me();
    final stats = me.admin ? await widget.service.adminStats() : <String, int>{};
    final feedback =
        me.admin ? await widget.service.adminFeedback() : <CloudFeedback>[];
    PremiumGate.premium = me.premium;
    if (!mounted) return;
    setState(() {
      _me = me;
      _stats = stats;
      _feedback = feedback;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } on CloudException catch (e) {
      // Un ancien serveur ne connaît pas ces routes : on n'affiche rien.
      if (mounted && e.code != 'NOT_INSTALLED') {
        setState(() => _message = e.message);
      }
    }
  }

  Future<void> _toggleReset(bool enabled) async {
    if (enabled) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Activer l’oubli par e-mail ?'),
          content: const Text('Sans mot de passe ni clé de secours, un code '
              'reçu par e-mail suffira. En contrepartie, le serveur garde une '
              'copie protégée de ta clé : une boîte mail piratée, ou le '
              'serveur, pourraient ouvrir tes données. Tu peux le désactiver '
              'à tout moment.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Non')),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('J’accepte ce risque')),
          ],
        ),
      );
      if (ok != true) return;
    }
    await _run(() async {
      await widget.service.setEmailReset(enabled);
      await _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final me = _me;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (me != null && me.verified && me.escrowAvailable)
          SwitchListTile.adaptive(
            title: const Text('Mot de passe oublié par e-mail'),
            subtitle: const Text('Désactivé par défaut. Moins sûr.'),
            value: me.escrow,
            onChanged: _toggleReset,
          ),
        if (me != null && !me.verified && me.mail)
          TenaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Vérifie ton adresse e-mail'),
                TextButton(
                  onPressed: () => _run(() async {
                    await widget.service.sendVerificationCode();
                    setState(() => _message = 'Code envoyé.');
                  }),
                  child: const Text('Recevoir un code'),
                ),
                TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  decoration:
                      const InputDecoration(labelText: 'Code à 6 chiffres'),
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: () => _run(() async {
                    await widget.service.verifyEmail(_code.text);
                    _message = 'Adresse vérifiée.';
                    await _load();
                  }),
                  child: const Text('Valider'),
                ),
              ],
            ),
          ),
        if (me != null && me.admin)
          TenaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Espace créateur',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                Text([
                  for (final e in _stats.entries) '${e.key} : ${e.value}'
                ].join(' · ')),
                for (final f in _feedback)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(f.text),
                    subtitle: Text(f.tag),
                    trailing: Text('× ${f.count}'),
                  ),
              ],
            ),
          ),
        if (_message != null) Text(_message!),
      ],
    );
  }
}

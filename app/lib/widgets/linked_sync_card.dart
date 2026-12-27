import 'package:flutter/material.dart';

import '../pages/sync_journal_page.dart';
import '../services/linked_sync_service.dart';
import '../services/wifi_transfer_service.dart';
import '../theme/tena_theme.dart';
import 'tena_card.dart';

/// Activation de la synchronisation automatique avec un second appareil.
class LinkedSyncCard extends StatefulWidget {
  const LinkedSyncCard({super.key});

  @override
  State<LinkedSyncCard> createState() => _LinkedSyncCardState();
}

class _LinkedSyncCardState extends State<LinkedSyncCard> {
  final _address = TextEditingController();
  final _code = TextEditingController();
  Map<String, String>? _config;
  List<String> _localAddresses = const [];
  bool _busy = false;
  String? _error;

  LinkedSync get _sync => LinkedSync.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _address.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final config = await _sync.config();
    var addresses = const <String>[];
    if (config?['role'] == 'host') {
      try {
        addresses = await WifiTransfer.localAddresses();
      } catch (_) {
        addresses = const [];
      }
    }
    if (!mounted) return;
    setState(() {
      _config = config;
      _localAddresses = addresses;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
      await _load();
    } on WifiTransferException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Ça n’a pas fonctionné sur cet appareil.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final config = _config;
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Synchro automatique',
              style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            'Comptes, transactions, catégories, abonnements, budgets et objectifs se mettent à jour tout '
            'seuls entre deux appareils, quand KALIX est ouvert sur les deux et '
            'qu’ils sont sur le même Wi-Fi.',
            style: TextStyle(color: TenaColors.textSecondary, height: 1.35),
          ),
          const SizedBox(height: TenaSpacing.md),
          if (config == null) ...[
            FilledButton.icon(
              onPressed: _busy ? null : () => _run(_sync.enableHost),
              icon: const Icon(Icons.laptop_mac_rounded),
              label: const Text('Cet appareil est le principal'),
            ),
            const SizedBox(height: TenaSpacing.lg),
            const Text('Ou lie cet appareil au principal :'),
            const SizedBox(height: TenaSpacing.sm),
            TextField(
              controller: _address,
              autocorrect: false,
              decoration: const InputDecoration(
                labelText: 'Adresse du principal',
                hintText: '192.168.1.20:47653',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: TenaSpacing.sm),
            TextField(
              controller: _code,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                labelText: 'Code de liaison',
                hintText: 'XXXX-XXXX-XXXX-XXXX',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: TenaSpacing.sm),
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => _run(() => _sync.link(
                      address: _address.text, code: _code.text)),
              icon: const Icon(Icons.link_rounded),
              label: const Text('Lier'),
            ),
          ] else if (config['role'] == 'host') ...[
            const Text('Cet appareil est le principal. À saisir sur l’autre :'),
            const SizedBox(height: TenaSpacing.sm),
            for (final address in _localAddresses)
              SelectableText('$address:${LinkedSync.defaultPort}',
                  style: const TextStyle(fontSize: 18)),
            SelectableText(WifiTransfer.displayCode(config['code'] ?? ''),
                style: const TextStyle(
                    fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: TenaSpacing.sm),
            Text(
              'Ne donne ce code à personne : il donne accès à tes comptes.',
              style: TextStyle(color: TenaColors.textSecondary),
            ),
            TextButton(
              onPressed: _busy ? null : () => _run(_sync.unlink),
              child: const Text('Désactiver'),
            ),
          ] else ...[
            Text('Lié à ${config['address']}'),
            const SizedBox(height: TenaSpacing.sm),
            Wrap(spacing: TenaSpacing.sm, children: [
              FilledButton.tonal(
                onPressed: _busy ? null : () => _run(_sync.syncNow),
                child: const Text('Synchroniser maintenant'),
              ),
              TextButton(
                onPressed: _busy ? null : () => _run(_sync.unlink),
                child: const Text('Délier'),
              ),
            ]),
          ],
          ValueListenableBuilder<String?>(
            valueListenable: _sync.status,
            builder: (_, status, _) => status == null
                ? const SizedBox.shrink()
                : Padding(
                    padding: const EdgeInsets.only(top: TenaSpacing.sm),
                    child: Text(status),
                  ),
          ),
          TextButton.icon(
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const SyncJournalPage())),
            icon: const Icon(Icons.history_rounded),
            label: const Text('Journal de synchronisation'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: TenaSpacing.sm),
              child: Text(_error!, style: const TextStyle(color: TenaColors.danger)),
            ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.only(top: TenaSpacing.sm),
              child: LinearProgressIndicator(),
            ),
        ],
      ),
    );
  }
}

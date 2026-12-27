import '../ui/user_error.dart';
import 'package:flutter/material.dart';

import '../services/wifi_transfer_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/linked_sync_card.dart';
import '../widgets/tena_card.dart';

/// Envoi ou réception des données entre deux appareils sur le même Wi-Fi.
class WifiTransferPage extends StatefulWidget {
  const WifiTransferPage({super.key});

  @override
  State<WifiTransferPage> createState() => _WifiTransferPageState();
}

class _WifiTransferPageState extends State<WifiTransferPage> {
  final _address = TextEditingController();
  final _code = TextEditingController();
  WifiTransferSender? _sender;
  List<String> _localAddresses = const [];
  bool _busy = false;
  String? _message;

  @override
  void dispose() {
    _sender?.stop();
    _address.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _startSending() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final addresses = await WifiTransfer.localAddresses();
      if (addresses.isEmpty) {
        throw const WifiTransferException(
            'Aucun réseau local détecté. Connecte cet appareil au Wi-Fi.');
      }
      final sender = await WifiTransferSender.start();
      if (!mounted) {
        await sender.stop();
        return;
      }
      setState(() {
        _sender = sender;
        _localAddresses = addresses;
      });
      sender.done.then((sent) {
        if (!mounted || _sender != sender) return;
        setState(() {
          _sender = null;
          _message = sent
              ? 'Données envoyées. Regarde l’autre appareil pour le résultat.'
              : 'Envoi arrêté, rien n’a été transmis.';
        });
      });
    } catch (e) {
      if (mounted) setState(() => _message = '${userError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _receive() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      final result =
          await WifiTransfer.receive(address: _address.text, code: _code.text);
      if (!mounted) return;
      setState(() => _message = result.success
          ? 'Données reçues (${result.transactionsRestored} transactions). '
              'Ferme puis rouvre KALIX pour tout voir.'
          : result.errorMessage ?? 'La restauration a échoué.');
    } catch (e) {
      if (mounted) setState(() => _message = '${userError(e)}');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sender = _sender;
    return Scaffold(
      appBar: AppBar(title: const Text('Transfert Wi-Fi')),
      body: ListView(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        children: [
          Text(
            'Copie tes données d’un appareil à l’autre, sur le même Wi-Fi. '
            'Elles voyagent chiffrées. Ce qui existe déjà sur l’appareil qui '
            'reçoit n’est pas écrasé.',
            style: TextStyle(color: TenaColors.textSecondary, height: 1.35),
          ),
          const SizedBox(height: TenaSpacing.lg),
          TenaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('1. Sur l’appareil qui a les données',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: TenaSpacing.md),
                if (sender == null)
                  FilledButton.icon(
                    onPressed: _busy ? null : _startSending,
                    icon: const Icon(Icons.upload_rounded),
                    label: const Text('Envoyer mes données'),
                  )
                else ...[
                  const Text('Adresse'),
                  for (final address in _localAddresses)
                    SelectableText('$address:${sender.port}',
                        style: const TextStyle(fontSize: 20)),
                  const SizedBox(height: TenaSpacing.md),
                  const Text('Code'),
                  SelectableText(WifiTransfer.displayCode(sender.code),
                      style: const TextStyle(
                          fontSize: 24, fontWeight: FontWeight.w700)),
                  const SizedBox(height: TenaSpacing.md),
                  Text(
                    'Garde cet écran ouvert. Valable 5 minutes, une seule fois.',
                    style: TextStyle(color: TenaColors.textSecondary),
                  ),
                  TextButton(
                      onPressed: sender.stop, child: const Text('Arrêter')),
                ],
              ],
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          TenaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('2. Sur l’appareil qui reçoit',
                    style: TextStyle(fontWeight: FontWeight.w700)),
                const SizedBox(height: TenaSpacing.md),
                TextField(
                  controller: _address,
                  enabled: !_busy && sender == null,
                  autocorrect: false,
                  decoration: const InputDecoration(
                    labelText: 'Adresse',
                    hintText: '192.168.1.20:51234',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: TenaSpacing.md),
                TextField(
                  controller: _code,
                  enabled: !_busy && sender == null,
                  autocorrect: false,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Code',
                    hintText: 'XXXX-XXXX-XXXX-XXXX',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: TenaSpacing.md),
                FilledButton.icon(
                  onPressed: _busy || sender != null ? null : _receive,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Recevoir'),
                ),
              ],
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          const LinkedSyncCard(),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(TenaSpacing.lg),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_message != null)
            Padding(
              padding: const EdgeInsets.all(TenaSpacing.md),
              child: Text(_message!),
            ),
        ],
      ),
    );
  }
}

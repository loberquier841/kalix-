import '../ui/user_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../connect/pairing/secure_pairing_service.dart';
import '../models/peer.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Écran « Appareils de confiance ».
///
/// Génère et affiche un code d'appairage à 6 chiffres produit par
/// [SecurePairingService] (jamais une valeur inventée à l'écran) et liste les
/// appareils déjà reliés, avec révocation. Le vrai transport réseau entre deux
/// appareils relève du Jour 2 (synchronisation) : cet écran ne fait que
/// préparer l'appairage.
class TrustedDevicesPage extends StatefulWidget {
  const TrustedDevicesPage({super.key});

  @override
  State<TrustedDevicesPage> createState() => _TrustedDevicesPageState();
}

class _TrustedDevicesPageState extends State<TrustedDevicesPage> {
  final _pairing = SecurePairingService.instance;

  String? _code;
  bool _generating = false;
  List<PeerInfo> _peers = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadPeers();
  }

  Future<void> _loadPeers() async {
    try {
      final peers = await _pairing.listPairedDevices();
      if (!mounted) return;
      setState(() {
        _peers = peers;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _generate() async {
    setState(() => _generating = true);
    try {
      final code = await _pairing.generatePairingCode();
      if (!mounted) return;
      setState(() => _code = code);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Code non généré : ${userError(e)}')),
      );
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  Future<void> _revoke(PeerInfo peer) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Retirer cet appareil ?'),
        content: const Text(
            'Il ne pourra plus se synchroniser sans un nouvel appairage.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Retirer')),
        ],
      ),
    );
    if (ok != true) return;
    await _pairing.revokePairing(peerDeviceId: peer.peerId);
    await _loadPeers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Appareils de confiance')),
      body: ListView(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        children: [
          TenaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Relier un nouvel appareil', style: TenaLabels.title),
                const SizedBox(height: TenaSpacing.sm),
                const Text(
                  'Affiche un code à saisir sur l’autre appareil. Il expire '
                  'au bout de 5 minutes. La synchronisation elle-même arrive '
                  'dans une prochaine version.',
                  style: TextStyle(fontSize: 13),
                ),
                const SizedBox(height: TenaSpacing.md),
                if (_code != null) ...[
                  Center(
                    child: SelectableText(
                      _code!,
                      style: const TextStyle(
                        fontSize: 40,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 8,
                        fontFeatures: [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.sm),
                  Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: _code!));
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Code copié.')),
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 18),
                      label: const Text('Copier'),
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.sm),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: FilledButton.icon(
                    onPressed: _generating ? null : _generate,
                    icon: const Icon(Icons.qr_code_2_rounded, size: 18),
                    label: Text(_code == null
                        ? 'Générer un code'
                        : 'Générer un nouveau code'),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          TenaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Appareils reliés', style: TenaLabels.title),
                const SizedBox(height: TenaSpacing.sm),
                if (_loading)
                  const Padding(
                    padding: EdgeInsets.all(TenaSpacing.md),
                    child: Center(child: CircularProgressIndicator()),
                  )
                else if (_peers.where((p) => !p.revoked).isEmpty)
                  const Text('Aucun appareil relié pour l’instant.',
                      style: TextStyle(fontSize: 13))
                else
                  for (final peer in _peers.where((p) => !p.revoked))
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.devices_rounded),
                      title: Text(peer.peerId),
                      subtitle: Text(
                          'Relié le ${peer.addedAt.toLocal().toString().substring(0, 10)}'),
                      trailing: TextButton(
                        onPressed: () => _revoke(peer),
                        child: const Text('Retirer'),
                      ),
                    ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

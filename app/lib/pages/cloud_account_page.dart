import '../services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../ui/sensitive_clipboard.dart';
import '../ui/confirm_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/platform_info.dart';
import '../models/backup_models.dart';
import '../services/backup_service.dart';
import '../services/cloud_server_settings.dart';
import '../services/cloud_sync_state.dart';
import '../services/kalix_cloud_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Compte KALIX : connexion, création, clé de secours, sauvegarde chiffrée de bout en bout.
/// Peu de texte, grandes zones tactiles, états explicites. Le serveur ne voit jamais les données en clair.
///
/// Sur le web, l'app et l'API partagent la même origine. Sur Mac/Linux/
/// Windows, il n'y a pas d'origine web : sans [CloudServerSettings], le
/// compte était injoignable sur ces plateformes et le même compte ne
/// pouvait donc pas être retrouvé entre portable et PC.
class CloudAccountPage extends StatefulWidget {
  const CloudAccountPage({super.key});

  /// Service partagé pendant la durée de vie de l'onglet (la session reste en mémoire seulement).
  static KalixCloudService? _shared;
  static KalixCloudService get service =>
      _shared ??= KalixCloudService(baseUrl: CloudServerSettings.resolvedUrl(Uri.base.origin));

  /// Réinitialise le service après un changement d'adresse de serveur.
  static void resetService() => _shared = null;

  static int? _knownVersion; // dernière version distante vue par cet appareil

  @override
  State<CloudAccountPage> createState() => _CloudAccountPageState();
}

enum _Mode { login, register, recover }

class _CloudAccountPageState extends State<CloudAccountPage> {
  final _email = TextEditingController();
  final _pass = TextEditingController();
  final _key = TextEditingController();
  _Mode _mode = _Mode.login;
  bool _busy = false, _showPass = false;
  String? _msg;
  bool _msgError = false;
  List<CloudDevice> _devices = const [];
  CloudStatus? _status;
  DateTime? _lastSyncAt;

  KalixCloudService get _svc => CloudAccountPage.service;
  bool get _in => _svc.session != null;

  @override
  void initState() {
    super.initState();
    if (_in) {
      _loadDevices();
      _loadSyncState();
    }
    _checkStatus();
  }

  Future<void> _loadSyncState() async {
    final email = _svc.session?.email;
    if (email == null) return;
    final st = await CloudSyncState.load(email);
    CloudAccountPage._knownVersion ??= st.version;
    if (mounted) setState(() => _lastSyncAt = st.at);
  }

  String _formatSyncTime(DateTime utc) {
    final local = utc.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}/${two(local.month)}/${local.year} à ${two(local.hour)}:${two(local.minute)}';
  }

  Future<void> _checkStatus() async {
    final st = await _svc.status();
    if (mounted) setState(() => _status = st);
  }

  @override
  void dispose() {
    _email.dispose();
    _pass.dispose();
    _key.dispose();
    super.dispose();
  }

  void _say(String m, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _msg = m;
      _msgError = error;
    });
  }

  Future<void> _run(Future<void> Function() job, {String? ok}) async {
    setState(() {
      _busy = true;
      _msg = null;
    });
    try {
      await job();
      if (ok != null) _say(ok);
    } on CloudConflict {
      _say('Une version plus récente existe sur le compte. Récupérez-la d’abord.', error: true);
    } on CloudException catch (e) {
      _say(e.message, error: true);
    } catch (e) {
      _say('Échec : $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _loadDevices() async {
    try {
      final d = await _svc.devices();
      await _announceNewDevices(d);
      if (mounted) setState(() => _devices = d);
    } catch (_) {}
  }

  Future<void> _submit() => _run(() async {
        switch (_mode) {
          case _Mode.login:
            await _svc.login(_email.text, _pass.text);
            _pass.clear();
            await _loadDevices();
            await _loadSyncState();
            _say('Connecté.');
          case _Mode.register:
            final recovery = await _svc.register(_email.text, _pass.text);
            _pass.clear();
            await _loadDevices();
            if (mounted) await _showRecovery(recovery);
            _say('Compte créé.');
          case _Mode.recover:
            await _svc.recover(_email.text, _key.text, _pass.text);
            _pass.clear();
            _key.clear();
            setState(() => _mode = _Mode.login);
            _say('Mot de passe changé. Connectez-vous.');
        }
      });

  Future<void> _showRecovery(String key) async {
    var saved = false;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Votre clé de secours'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Notez-la maintenant. Elle ne sera plus affichée.'),
            const SizedBox(height: 12),
            SelectableText(key, style: const TextStyle(fontFamily: 'monospace', fontSize: 16, fontWeight: FontWeight.w700, height: 1.5)),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: () => copySensitive(key),
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copier'),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: saved,
              onChanged: (v) => set(() => saved = v ?? false),
              title: const Text('Je l’ai notée'),
            ),
          ]),
          actions: [FilledButton(onPressed: saved ? () => Navigator.pop(ctx) : null, child: const Text('Continuer'))],
        ),
      ),
    );
  }

  Future<bool> _confirm(String title, String body, String action) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(action)),
          ],
        ),
      ) ??
      false;

  Future<void> _push() => _run(() async {
        var base = CloudAccountPage._knownVersion;
        if (base == null) {
          base = await _svc.remoteVersion();
          if (base > 0 && !await _confirm('Remplacer la sauvegarde du compte ?', 'Une sauvegarde existe déjà. Elle sera remplacée par celle de cet appareil.', 'Remplacer')) return;
        }
        final json = await BackupService.createBackupJson(encrypt: false);
        CloudAccountPage._knownVersion = await _svc.push(json, base);
        await CloudSyncState.save(_svc.session!.email, CloudAccountPage._knownVersion!);
        if (mounted) setState(() => _lastSyncAt = DateTime.now().toUtc());
        _say('Sauvegarde envoyée (chiffrée). Version ${CloudAccountPage._knownVersion}.');
      });

  Future<void> _pull() => _run(() async {
        final (version, json) = await _svc.pull();
        if (json == null) {
          _say('Rien à récupérer : le compte est vide.');
          return;
        }
        if (!await _confirm('Récupérer la sauvegarde ?', 'Elle sera ajoutée à cet appareil. Rien n’est supprimé ni remplacé.', 'Récupérer')) return;
        final BackupRestoreResult r = await BackupService.restoreFromJsonDetailed(json);
        if (!r.success) {
          _say(r.errorMessage ?? 'Restauration impossible.', error: true);
          return;
        }
        CloudAccountPage._knownVersion = version;
        await CloudSyncState.save(_svc.session!.email, version);
        if (mounted) setState(() => _lastSyncAt = DateTime.now().toUtc());
        _say('Récupéré : ${r.transactionsRestored} opérations, ${r.accountsRestored} comptes, ${r.budgetsRestored} budgets.');
      });

  Future<void> _delete() async {
    if (!await confirmIdentity(context, 'Confirmer avant suppression')) return;
    if (!mounted) return;
    final pw = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer le compte ?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Définitif : le compte et sa sauvegarde seront effacés du serveur. Les données de cet appareil restent.'),
          const SizedBox(height: 12),
          TextField(controller: pw, obscureText: true, decoration: const InputDecoration(labelText: 'Mot de passe')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Supprimer')),
        ],
      ),
    );
    final text = pw.text;
    pw.dispose();
    if (ok != true) return;
    final email = _svc.session?.email;
    await _run(() async {
      await _svc.deleteAccount(text);
      CloudAccountPage._knownVersion = null;
      if (email != null) await CloudSyncState.clear(email);
      setState(() {
        _devices = const [];
        _lastSyncAt = null;
      });
      _say('Compte supprimé.');
    });
  }

  /// Signale, dans Notifications, un appareil jamais vu sur ce compte.
  /// Vérifié à l'ouverture de cette page : ce n'est pas une alerte instantanée.
  Future<void> _announceNewDevices(List<CloudDevice> devices) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const key = 'kalix_known_cloud_devices';
      final known = prefs.getStringList(key);
      await prefs.setStringList(key, [for (final d in devices) d.id]);
      if (known == null) return;
      final now = DateTime.now();
      await NotificationService.pushNew([
        for (final d in devices)
          if (!d.current && !known.contains(d.id))
            BudgetNotification(
              id: 'securite_appareil_${d.id}',
              title: 'Nouvel appareil connecté',
              message: '${d.label}. Si ce n’est pas toi, déconnecte-le dans '
                  'Compte KALIX et change ton mot de passe.',
              severity: NotificationSeverity.critical,
              createdAt: now,
              pageIndex: NotificationService.pageNotifications,
            ),
      ]);
    } catch (_) {
      // L'alerte est un plus : la liste des appareils reste affichée.
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Compte KALIX'),
        actions: [
          if (!PlatformInfo.isWeb)
            IconButton(
              tooltip: 'Adresse du serveur',
              icon: const Icon(Icons.dns_outlined),
              onPressed: _busy ? null : _editServerUrl,
            ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(TenaSpacing.lg),
          children: [
            if (!PlatformInfo.isWeb) _serverBanner(),
            if (_in) ..._account() else ..._form(),
            if (_msg != null)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: Semantics(
                  liveRegion: true,
                  child: Row(children: [
                    Icon(_msgError ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, color: _msgError ? Colors.redAccent : TenaColors.gold),
                    const SizedBox(width: 8),
                    Expanded(child: Text(_msg!)),
                  ]),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _serverBanner() => Padding(
        padding: const EdgeInsets.only(bottom: TenaSpacing.md),
        child: TenaCard(
          padding: const EdgeInsets.symmetric(horizontal: TenaSpacing.md, vertical: TenaSpacing.sm),
          child: Row(children: [
            const Icon(Icons.dns_outlined, size: 18, color: TenaColors.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                CloudServerSettings.resolvedUrl(''),
                style: const TextStyle(fontSize: 11, color: TenaColors.textSecondary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ]),
        ),
      );

  Future<void> _editServerUrl() async {
    final controller = TextEditingController(text: CloudServerSettings.customUrl ?? '');
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Adresse du serveur KALIX'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Laissez vide pour utiliser l’adresse par défaut (${CloudServerSettings.defaultUrl}).',
              style: const TextStyle(fontSize: 12, color: TenaColors.textSecondary)),
          const SizedBox(height: 12),
          TextField(
            controller: controller,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: 'https://…', prefixIcon: Icon(Icons.link_rounded)),
          ),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
          FilledButton(onPressed: () => Navigator.pop(ctx, controller.text), child: const Text('Enregistrer')),
        ],
      ),
    );
    if (result == null) return;
    final error = CloudServerSettings.validate(result);
    if (error != null) {
      _say(error, error: true);
      return;
    }
    await CloudServerSettings.setCustomUrl(result);
    CloudAccountPage.resetService();
    CloudAccountPage._knownVersion = null;
    setState(() {
      _status = null;
      _devices = const [];
    });
    _checkStatus();
    _say('Serveur mis à jour.');
  }

  Widget _statusBanner() {
    final st = _status;
    if (st == null) return const LinearProgressIndicator();
    return TenaCard(
      child: ListTile(
        leading: const Icon(Icons.cloud_off_rounded, color: Colors.orangeAccent),
        title: const Text('Comptes indisponibles'),
        subtitle: Text(cloudStatusHelp(st)),
        trailing: IconButton(tooltip: 'Vérifier à nouveau', icon: const Icon(Icons.refresh_rounded), onPressed: () {
          setState(() => _status = null);
          _checkStatus();
        }),
      ),
    );
  }

  List<Widget> _form() {
    if (_status != CloudStatus.ready) return [_statusBanner()];
    final isRec = _mode == _Mode.recover;
    return [
      SegmentedButton<_Mode>(
        segments: const [
          ButtonSegment(value: _Mode.login, label: Text('Connexion')),
          ButtonSegment(value: _Mode.register, label: Text('Créer')),
          ButtonSegment(value: _Mode.recover, label: Text('Oubli')),
        ],
        showSelectedIcon: false,
        selected: {_mode},
        onSelectionChanged: _busy ? null : (s) => setState(() {
          _mode = s.first;
          _msg = null;
        }),
      ),
      const SizedBox(height: 16),
      TextField(
        controller: _email,
        style: const TextStyle(color: Colors.white),
        keyboardType: TextInputType.emailAddress,
        autofillHints: const [AutofillHints.email],
        decoration: const InputDecoration(labelText: 'E-mail', prefixIcon: Icon(Icons.mail_outline_rounded)),
      ),
      if (isRec) ...[
        const SizedBox(height: 12),
        TextField(controller: _key, style: const TextStyle(color: Colors.white), autocorrect: false, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Clé de secours', prefixIcon: Icon(Icons.key_rounded))),
      ],
      const SizedBox(height: 12),
      TextField(
        controller: _pass,
        style: const TextStyle(color: Colors.white),
        obscureText: !_showPass,
        autofillHints: [_mode == _Mode.login ? AutofillHints.password : AutofillHints.newPassword],
        onSubmitted: (_) => _busy ? null : _submit(),
        decoration: InputDecoration(
          labelText: isRec ? 'Nouveau mot de passe' : 'Mot de passe',
          helperText: _mode == _Mode.login ? null : '10 caractères minimum',
          prefixIcon: const Icon(Icons.lock_outline_rounded),
          suffixIcon: IconButton(
            tooltip: _showPass ? 'Masquer' : 'Afficher',
            icon: Icon(_showPass ? Icons.visibility_off_rounded : Icons.visibility_rounded),
            onPressed: () => setState(() => _showPass = !_showPass),
          ),
        ),
      ),
      const SizedBox(height: 20),
      SizedBox(
        height: 52,
        child: FilledButton(
          onPressed: _busy ? null : _submit,
          child: _busy
              ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5))
              : Text(switch (_mode) { _Mode.login => 'Se connecter', _Mode.register => 'Créer mon compte', _Mode.recover => 'Changer le mot de passe' }),
        ),
      ),
      const SizedBox(height: 16),
      const Row(children: [
        Icon(Icons.lock_rounded, size: 18),
        SizedBox(width: 8),
        Expanded(child: Text('Chiffré sur votre appareil. Le serveur ne lit rien.', style: TextStyle(color: TenaColors.textSecondary))),
      ]),
    ];
  }

  List<Widget> _account() {
    final s = _svc.session!;
    return [
      TenaCard(
        child: ListTile(
          leading: Icon(Icons.verified_user_rounded, color: TenaColors.gold),
          title: Text(s.email),
          subtitle: const Text('Connecté'),
        ),
      ),
      const SizedBox(height: 8),
      Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(children: [
          Icon(
            _lastSyncAt == null ? Icons.sync_disabled_rounded : Icons.sync_rounded,
            size: 14,
            color: TenaColors.textSecondary,
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _lastSyncAt == null
                  ? 'Aucune synchronisation effectuée sur cet appareil.'
                  : 'Dernière synchronisation : ${_formatSyncTime(_lastSyncAt!)} (version ${CloudAccountPage._knownVersion}).',
              style: const TextStyle(fontSize: 11, color: TenaColors.textSecondary),
            ),
          ),
        ]),
      ),
      Row(children: [
        Expanded(child: SizedBox(height: 56, child: FilledButton.icon(onPressed: _busy ? null : _push, icon: const Icon(Icons.cloud_upload_rounded), label: const Text('Envoyer')))),
        const SizedBox(width: 12),
        Expanded(child: SizedBox(height: 56, child: OutlinedButton.icon(onPressed: _busy ? null : _pull, icon: const Icon(Icons.cloud_download_rounded), label: const Text('Récupérer')))),
      ]),
      if (_busy) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
      const SizedBox(height: 20),
      const Text('Appareils', style: TextStyle(fontWeight: FontWeight.w700)),
      for (final d in _devices)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.devices_rounded),
          title: Text(d.current ? '${d.label} (cet appareil)' : d.label),
          subtitle: Text('Vu le ${d.lastSeen.day.toString().padLeft(2, '0')}/${d.lastSeen.month.toString().padLeft(2, '0')}'),
          trailing: d.current
              ? null
              : IconButton(
                  tooltip: 'Déconnecter cet appareil',
                  icon: const Icon(Icons.link_off_rounded),
                  onPressed: _busy ? null : () => _run(() async {
                        await _svc.revokeDevice(d.id);
                        await _loadDevices();
                      }),
                ),
        ),
      const SizedBox(height: 12),
      OutlinedButton.icon(
        onPressed: _busy ? null : () => _run(() async {
              await _svc.logout();
              CloudAccountPage._knownVersion = null;
              setState(() => _devices = const []);
            }),
        icon: const Icon(Icons.logout_rounded),
        label: const Text('Se déconnecter'),
      ),
      TextButton(onPressed: _busy ? null : _delete, child: const Text('Supprimer le compte', style: TextStyle(color: Colors.redAccent))),
    ];
  }
}

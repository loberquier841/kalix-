import '../ui/user_error.dart';
import 'scam_help_page.dart';
import 'trusted_devices_page.dart';
import '../services/device_integrity_service.dart';
import 'dart:async';

import 'package:flutter/material.dart';

import '../services/privacy_service.dart';
import '../services/security_service.dart';
import '../services/unlock_log_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Sécurité de l'application : PIN local, biométrie (Touch ID sur macOS) et
/// code de secours pour les sauvegardes portables.
///
/// Tout est vérifié sur l'appareil : aucun secret, aucune empreinte biométrique
/// et aucun code de secours ne quitte la machine. Le PIN n'est jamais stocké en
/// clair — seul un condensat salé et itératif l'est (voir [SecurityService]).
class SecurityPage extends StatefulWidget {
  /// Demande le verrouillage immédiat de l'application.
  final VoidCallback onLockRequested;

  /// Service injectable pour les tests ; par défaut, le service système.
  final SecurityService? securityService;

  const SecurityPage({
    super.key,
    required this.onLockRequested,
    this.securityService,
  });

  @override
  State<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends State<SecurityPage> {
  late final SecurityService _security =
      widget.securityService ?? SecurityService();

  bool _loading = true;
  bool _hasPin = false;
  bool _biometricsEnabled = false;
  bool _biometricsAvailable = false;
  String _biometricLabel = 'Biométrie';
  bool _hasBackupCode = false;
  String? _error;
  List<UnlockEntry> _unlockLog = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _loadUnlockLog() async {
    final log = await UnlockLogService.entries();
    if (mounted) setState(() => _unlockLog = log);
  }

  Future<void> _load() async {
    unawaited(_loadUnlockLog());
    var hasPin = false;
    var biometricsEnabled = false;
    var biometricsAvailable = false;
    var label = 'Biométrie';
    var hasBackupCode = false;

    try {
      hasPin = await _security.hasPin();
      biometricsEnabled = await _security.biometricsEnabled();
      biometricsAvailable = await _security.canUseBiometrics();
      label = await _security.biometricLabel();
    } catch (_) {
      // Un stockage sécurisé indisponible ne doit pas bloquer l'écran : les
      // options sont simplement présentées comme indisponibles.
    }

    try {
      hasBackupCode = await _security.hasBackupCode();
    } catch (_) {
      hasBackupCode = false;
    }

    if (!mounted) return;

    setState(() {
      _hasPin = hasPin;
      _biometricsEnabled = biometricsEnabled && biometricsAvailable;
      _biometricsAvailable = biometricsAvailable;
      _biometricLabel = label;
      _hasBackupCode = hasBackupCode;
      _loading = false;
    });
  }

  Future<void> _showMessage(String message) async {
    if (!mounted) return;
    tenaShowSnack(context, message);
  }

  // ── PIN ────────────────────────────────────────────────────────────────

  Future<void> _createPin() async {
    final result = await showDialog<_PinSetupResult>(
      context: context,
      builder: (_) => const _PinSetupDialog(),
    );

    if (result == null) return;

    try {
      await _security.setPin(result.pin);
    } catch (error) {
      await _showMessage('Enregistrement du PIN impossible : ${userError(error)}');
      return;
    }

    await _load();
    await _showMessage('PIN enregistré. Il sera demandé au démarrage.');
  }

  Future<void> _changePin() async {
    final verified = await _verifyCurrentPin();

    if (!verified) return;

    final result = await showDialog<_PinSetupResult>(
      context: context,
      builder: (_) => const _PinSetupDialog(),
    );

    if (result == null) return;

    try {
      await _security.setPin(result.pin);
    } catch (error) {
      await _showMessage('Modification du PIN impossible : ${userError(error)}');
      return;
    }

    await _load();
    await _showMessage('PIN mis à jour.');
  }

  Future<void> _removePin() async {
    final confirmed = await _confirmRemoval(
      title: 'Retirer le PIN',
      message:
          'Sans PIN, l’application ne se verrouille plus au démarrage et la '
          'biométrie est désactivée. Les données restent chiffrées localement.',
      confirmLabel: 'Retirer le PIN',
    );

    if (!confirmed) return;

    // Retirer la protection exige le code : une app laissée ouverte ne suffit pas.
    if (!await _verifyCurrentPin()) return;

    try {
      await _security.removePin();
    } catch (error) {
      await _showMessage('Suppression impossible : ${userError(error)}');
      return;
    }

    await _load();
    await _showMessage('PIN retiré.');
  }

  Future<bool> _verifyCurrentPin() async {
    final password = await _security.usesPassword();
    if (!mounted) return false;
    final pin = await showDialog<String>(
      context: context,
      builder: (_) => _VerifyPinDialog(password: password),
    );

    if (pin == null) return false;

    final valid = await _security.verifyPin(pin);

    if (!valid) await _showMessage('PIN incorrect.');

    return valid;
  }

  // ── Biométrie ──────────────────────────────────────────────────────────

  Future<void> _toggleBiometrics(bool enabled) async {
    if (enabled && !_hasPin) {
      await _showMessage('Crée d’abord un PIN pour activer la biométrie.');
      return;
    }

    try {
      await _security.setBiometricsEnabled(enabled);
    } catch (error) {
      await _showMessage('Réglage impossible : ${userError(error)}');
      return;
    }

    await _load();
    await _showMessage(
      enabled
          ? 'Déverrouillage $_biometricLabel activé.'
          : 'Déverrouillage biométrique désactivé.',
    );
  }

  // ── Code de secours ────────────────────────────────────────────────────

  Future<void> _createBackupCode() async {
    final result = await showDialog<_BackupCodeResult>(
      context: context,
      builder: (_) => const _BackupCodeDialog(requireCurrent: false),
    );

    if (result == null) return;

    try {
      await _security.setBackupCode(result.code);
    } catch (error) {
      await _showMessage('Enregistrement impossible : ${userError(error)}');
      return;
    }

    await _load();
    await _showMessage('Code de secours enregistré.');
  }

  Future<void> _changeBackupCode() async {
    final current = await showDialog<String>(
      context: context,
      builder: (_) => const _BackupCodeDialog(requireCurrent: true),
    );

    if (current == null) return;

    final valid = await _security.verifyBackupCode(current);

    if (!valid) {
      await _showMessage('Code de secours incorrect.');
      return;
    }

    final code = await showDialog<String>(
      context: context,
      builder: (_) => const _BackupCodeDialog(requireCurrent: false),
    );

    if (code == null) return;

    await _security.setBackupCode(code);
    await _load();
    await _showMessage('Code de secours modifié.');
  }

  Future<void> _removeBackupCode() async {
    final verified = await _verifyCurrentPin();

    if (!verified) return;

    final confirmed = await _confirmRemoval(
      title: 'Retirer le code de secours',
      message:
          'Ce code permet de déverrouiller l’application si le PIN est perdu. '
          'Sans lui, la récupération par code de secours sera impossible.',
      confirmLabel: 'Retirer le code',
    );

    if (!confirmed) return;

    try {
      await _security.setBackupCode('');
    } catch (error) {
      await _showMessage('Suppression impossible : ${userError(error)}');
      return;
    }

    await _load();
    await _showMessage('Code de secours retiré.');
  }

  Future<bool> _confirmRemoval({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );

    return result ?? false;
  }

  // ── Interface ──────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TenaColors.background,
      appBar: AppBar(
        title: const Text('Sécurité'),
        backgroundColor: TenaColors.background,
        actions: [
          IconButton(
            tooltip: 'Actualiser',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(
                TenaSpacing.lg,
                TenaSpacing.lg,
                TenaSpacing.lg,
                48,
              ),
              children: [
                _header(),
                const SizedBox(height: TenaSpacing.lg),
                _pinCard(),
                const SizedBox(height: TenaSpacing.md),
                _biometricsCard(),
                const SizedBox(height: TenaSpacing.md),
                _backupCodeCard(),
                const SizedBox(height: TenaSpacing.md),
                _sessionCard(),
                const SizedBox(height: TenaSpacing.md),
                _amountsCard(),
                const SizedBox(height: TenaSpacing.md),
                _autoLockCard(),
                const SizedBox(height: TenaSpacing.md),
                if (DeviceIntegrityService.isCompromised()) ...[
                  _integrityWarning(),
                  const SizedBox(height: TenaSpacing.md),
                ],
                _scamCard(),
                const SizedBox(height: TenaSpacing.md),
                _trustedDevicesCard(),
                const SizedBox(height: TenaSpacing.md),
                _unlockLogCard(),
                const SizedBox(height: TenaSpacing.lg),
                _privacyNote(),
                if (_error != null) ...[
                  const SizedBox(height: TenaSpacing.md),
                  Text(
                    _error!,
                    style: const TextStyle(color: TenaColors.danger),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _header() {
    return TenaSectionTitle(
      title: 'Protection locale',
      subtitle:
          'Le PIN, la biométrie et le code de secours sont vérifiés sur cet '
          'appareil. Aucun secret n’est transmis sur le réseau.',
      icon: Icons.shield_outlined,
    );
  }

  Widget _pinCard() {
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.pin_outlined,
                color: _hasPin ? TenaColors.gold : TenaColors.textTertiary,
              ),
              const SizedBox(width: TenaSpacing.md),
              Expanded(
                child: Text(
                  'Code PIN',
                  style: TenaLabels.title.copyWith(fontSize: 16),
                ),
              ),
              _StatusChip(
                label: _hasPin ? 'PIN activé' : 'PIN désactivé',
                active: _hasPin,
                icon: _hasPin ? Icons.check_circle : Icons.cancel_outlined,
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            _hasPin
                ? 'Un PIN de 4 à 8 chiffres est demandé au démarrage de '
                    'l’application et après une mise en veille prolongée.'
                : 'Aucun PIN : l’application s’ouvre sans vérification. '
                    'C’est recommandé sur un appareil partagé.',
            style: TenaLabels.subtitle,
          ),
          const SizedBox(height: TenaSpacing.lg),
          Wrap(
            spacing: TenaSpacing.sm,
            runSpacing: TenaSpacing.sm,
            children: [
              if (!_hasPin)
                FilledButton.icon(
                  onPressed: _createPin,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Créer un PIN'),
                )
              else ...[
                OutlinedButton.icon(
                  onPressed: _changePin,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Changer le PIN'),
                ),
                TextButton.icon(
                  onPressed: _removePin,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Retirer le PIN'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _biometricsCard() {
    final canEnable = _hasPin && _biometricsAvailable;

    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.fingerprint, color: TenaColors.gold),
              const SizedBox(width: TenaSpacing.md),
              Expanded(
                child: Text(
                  'Déverrouillage biométrique',
                  style: TenaLabels.title.copyWith(fontSize: 16),
                ),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Material(
            color: Colors.transparent,
            child: SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _biometricsEnabled,
            // Sans PIN, la biométrie reste désactivée : un capteur défaillant
            // ne doit pas pouvoir enfermer la personne hors de ses données.
            onChanged: canEnable ? _toggleBiometrics : null,
            title: Text(
              _biometricsAvailable
                  ? 'Utiliser $_biometricLabel'
                  : 'Biométrie indisponible sur cet appareil',
              style: const TextStyle(fontSize: 14),
            ),
            subtitle: Text(
              _hasPin
                  ? (_biometricsAvailable
                        ? 'Déverrouillage rapide sans saisir le PIN.'
                        : 'Aucun capteur biométrique détecté.')
                  : 'Crée d’abord un PIN pour activer la biométrie.',
              style: const TextStyle(fontSize: 12.5),
            ),
          ),
          ),
        ],
      ),
    );
  }

  Widget _backupCodeCard() {
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.key_outlined, color: TenaColors.gold),
              const SizedBox(width: TenaSpacing.md),
              Expanded(
                child: Text(
                  'Code de secours',
                  style: TenaLabels.title.copyWith(fontSize: 16),
                ),
              ),
              _StatusChip(
                label: _hasBackupCode ? 'Défini' : 'Non défini',
                active: _hasBackupCode,
                icon: _hasBackupCode ? Icons.check_circle : Icons.remove,
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            'Le code de secours est demandé pour restaurer une sauvegarde '
            'portable chiffrée. Il est conservé dans le trousseau du système, '
            'jamais en clair dans la base.',
            style: TenaLabels.subtitle,
          ),
          const SizedBox(height: TenaSpacing.lg),
          Wrap(
            spacing: TenaSpacing.sm,
            runSpacing: TenaSpacing.sm,
            children: [
              if (!_hasBackupCode)
                FilledButton.icon(
                  onPressed: _createBackupCode,
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Définir un code de secours'),
                )
              else ...[
                OutlinedButton.icon(
                  onPressed: _changeBackupCode,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Changer le code de secours'),
                ),
                TextButton.icon(
                  onPressed: _removeBackupCode,
                  icon: const Icon(Icons.delete_outline, size: 18),
                  label: const Text('Retirer le code'),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _sessionCard() {
    return TenaCard(
      child: Row(
        children: [
          Icon(Icons.lock_outline, color: TenaColors.gold),
          const SizedBox(width: TenaSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Verrouiller maintenant',
                  style: TenaLabels.title.copyWith(fontSize: 15),
                ),
                const SizedBox(height: 2),
                Text(
                  'Repart d’un écran de déverrouillage PIN, comme après une '
                  'inactivité.',
                  style: TenaLabels.subtitle,
                ),
              ],
            ),
          ),
          OutlinedButton(
            onPressed: widget.onLockRequested,
            child: const Text('Verrouiller'),
          ),
        ],
      ),
    );
  }

  Widget _amountsCard() {
    return TenaCard(
      child: ListenableBuilder(
        listenable: PrivacyService.instance,
        builder: (context, _) => ListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Masquer les montants'),
          subtitle: const Text(
              'Pour ce profil. Le bouton œil les affiche le temps d’une '
              'consultation.'),
          trailing: Switch.adaptive(
            value: PrivacyService.instance.hideAmounts,
            onChanged: PrivacyService.instance.setHideAmounts,
          ),
        ),
      ),
    );
  }

  Widget _autoLockCard() {
    return TenaCard(
      child: ListenableBuilder(
        listenable: PrivacyService.instance,
        builder: (context, _) => Row(children: [
          const Expanded(child: Text('Verrouiller après inactivité')),
          DropdownButton<int>(
            value: PrivacyService.instance.autoLock.inMinutes,
            items: const [
              DropdownMenuItem(value: 1, child: Text('1 min')),
              DropdownMenuItem(value: 5, child: Text('5 min')),
              DropdownMenuItem(value: 15, child: Text('15 min')),
              DropdownMenuItem(value: 0, child: Text('Jamais')),
            ],
            onChanged: (v) {
              if (v != null) PrivacyService.instance.setAutoLockMinutes(v);
            },
          ),
        ]),
      ),
    );
  }

  Widget _scamCard() {
    return TenaCard(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.gpp_maybe_outlined, color: TenaColors.gold),
        title: const Text('Attention aux arnaques'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const ScamHelpPage()),
        ),
      ),
    );
  }

  Widget _integrityWarning() {
    return TenaCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.warning_amber_rounded, color: TenaColors.danger),
        const SizedBox(width: TenaSpacing.md),
        const Expanded(
          child: Text(
            'Cet appareil semble « rooté » ou « jailbreaké ». Sur un tel '
            'appareil, certaines protections peuvent être contournées : '
            'évite d’y conserver des données sensibles.',
            style: TextStyle(fontSize: 13),
          ),
        ),
      ]),
    );
  }

  Widget _trustedDevicesCard() {
    return TenaCard(
      child: ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.devices_rounded, color: TenaColors.gold),
        title: const Text('Appareils de confiance'),
        subtitle: const Text('Relier un appareil, voir ceux déjà reliés.'),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(builder: (_) => const TrustedDevicesPage()),
        ),
      ),
    );
  }

  Widget _unlockLogCard() {
    String two(int v) => v.toString().padLeft(2, '0');
    String when(DateTime d) =>
        '${two(d.day)}/${two(d.month)}/${d.year} ${two(d.hour)}:${two(d.minute)}';
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Historique des déverrouillages',
              style: TenaLabels.title.copyWith(fontSize: 15)),
          const SizedBox(height: TenaSpacing.sm),
          if (_unlockLog.isEmpty)
            Text('Aucune tentative enregistrée.', style: TenaLabels.subtitle),
          for (final e in _unlockLog.take(20))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Icon(e.success ? Icons.check_circle : Icons.cancel,
                    size: 16,
                    color: e.success ? TenaColors.success : TenaColors.danger),
                const SizedBox(width: TenaSpacing.sm),
                Expanded(
                    child: Text('${e.method.label} — '
                        '${e.success ? 'réussi' : 'échec'}')),
                Text(when(e.at), style: TenaLabels.subtitle),
              ]),
            ),
        ],
      ),
    );
  }

  Widget _privacyNote() {
    return Container(
      padding: const EdgeInsets.all(TenaSpacing.lg),
      decoration: BoxDecoration(
        color: TenaColors.info.withValues(alpha: 0.08),
        borderRadius: TenaRadius.md,
        border: Border.all(color: TenaColors.info.withValues(alpha: 0.25)),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.info_outline, size: 18, color: TenaColors.info),
          SizedBox(width: TenaSpacing.md),
          Expanded(
            child: Text(
              'Le PIN n’est jamais stocké en clair : seul un condensat salé est '
              'conservé dans le trousseau du système. La biométrie est '
              'déléguée au système (Touch ID sur Mac compatible) et n’est '
              'jamais lue par KALIX.',
              style: TextStyle(fontSize: 12.5, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pastille d'état (activé / désactivé).
class _StatusChip extends StatelessWidget {
  final String label;
  final bool active;
  final IconData icon;

  const _StatusChip({
    required this.label,
    required this.active,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final color = active ? TenaColors.success : TenaColors.textTertiary;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: TenaSpacing.sm,
        vertical: 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: TenaRadius.sm,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

/// Résultat renvoyé par le dialogue de définition du PIN.
class _PinSetupResult {
  final String pin;

  const _PinSetupResult(this.pin);
}

/// Dialogue de création / modification du PIN.
class _PinSetupDialog extends StatefulWidget {
  const _PinSetupDialog();

  @override
  State<_PinSetupDialog> createState() => _PinSetupDialogState();
}

class _PinSetupDialogState extends State<_PinSetupDialog> {
  final _formKey = GlobalKey<FormState>();
  final _pinController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _error;
  bool _password = false;

  /// Indication seulement : elle ne bloque jamais l'enregistrement.
  String get _strength =>
      SecurityService.passwordStrength(_pinController.text);

  @override
  void dispose() {
    _pinController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pinController.text.trim();
    final confirm = _confirmController.text.trim();

    if (_password
        ? !SecurityService.isValidPassword(pin)
        : !SecurityService.isValidPin(pin)) {
      setState(() => _error = _password
          ? '10 caractères au moins, avec majuscule, minuscule et chiffre.'
          : 'Le PIN doit contenir 4 à 8 chiffres.');
      return;
    }

    if (pin != confirm) {
      setState(() => _error = _password
          ? 'Les deux mots de passe ne correspondent pas.'
          : 'Les deux PIN ne correspondent pas.');
      return;
    }

    Navigator.of(context).pop(_PinSetupResult(pin));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Définir un code'),
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SegmentedButton<bool>(
              segments: const [
                ButtonSegment(value: false, label: Text('PIN')),
                ButtonSegment(value: true, label: Text('Mot de passe')),
              ],
              selected: {_password},
              onSelectionChanged: (v) => setState(() {
                _password = v.single;
                _error = null;
                _pinController.clear();
                _confirmController.clear();
              }),
            ),
            const SizedBox(height: TenaSpacing.md),
            TextFormField(
              controller: _pinController,
              autofocus: true,
              obscureText: true,
              keyboardType: _password
                  ? TextInputType.visiblePassword
                  : TextInputType.number,
              maxLength: _password
                  ? SecurityService.maxSecretLength
                  : SecurityService.maxPinLength,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: _password ? 'Nouveau mot de passe' : 'Nouveau PIN',
                helperText: !_password
                    ? '4 à 8 chiffres'
                    : SecurityService.isValidPassword(_pinController.text)
                        ? 'Solidité : $_strength'
                        : 'Recommandé : 10 caractères, majuscule, chiffre',
              ),
            ),
            const SizedBox(height: TenaSpacing.md),
            TextFormField(
              controller: _confirmController,
              obscureText: true,
              keyboardType: _password
                  ? TextInputType.visiblePassword
                  : TextInputType.number,
              maxLength: _password
                  ? SecurityService.maxSecretLength
                  : SecurityService.maxPinLength,
              decoration: InputDecoration(
                  labelText: _password
                      ? 'Confirmer le mot de passe'
                      : 'Confirmer le PIN'),
            ),
            if (_error != null) ...[
              const SizedBox(height: TenaSpacing.md),
              Text(
                _error!,
                style: const TextStyle(color: TenaColors.danger, fontSize: 12.5),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

/// Dialogue demandant le PIN actuel avant une opération sensible.
class _VerifyPinDialog extends StatefulWidget {
  const _VerifyPinDialog({required this.password});

  final bool password;

  @override
  State<_VerifyPinDialog> createState() => _VerifyPinDialogState();
}

class _VerifyPinDialogState extends State<_VerifyPinDialog> {
  final _pinController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  void _submit() {
    final pin = _pinController.text.trim();

    if (!SecurityService.isValidSecret(pin)) {
      setState(() => _error = widget.password
          ? 'Saisis ton mot de passe.'
          : 'Saisis ton PIN (4 à 8 chiffres).');
      return;
    }

    Navigator.of(context).pop(pin);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Vérification du PIN'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _pinController,
            autofocus: true,
            obscureText: true,
            keyboardType: widget.password
                ? TextInputType.visiblePassword
                : TextInputType.number,
            maxLength: widget.password
                ? SecurityService.maxSecretLength
                : SecurityService.maxPinLength,
            decoration: InputDecoration(
                labelText: widget.password
                    ? 'Mot de passe actuel'
                    : 'PIN actuel'),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null)
            Text(
              _error!,
              style: const TextStyle(color: TenaColors.danger, fontSize: 12.5),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Vérifier'),
        ),
      ],
    );
  }
}

/// Résultat renvoyé par le dialogue de code de secours.
class _BackupCodeResult {
  final String code;

  const _BackupCodeResult(this.code);
}

/// Dialogue de définition du code de secours.
class _BackupCodeDialog extends StatefulWidget {
  /// Exige le code actuel avant d'en définir un nouveau.
  final bool requireCurrent;

  const _BackupCodeDialog({required this.requireCurrent});

  @override
  State<_BackupCodeDialog> createState() => _BackupCodeDialogState();
}

class _BackupCodeDialogState extends State<_BackupCodeDialog> {
  final _codeController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _codeController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool _isValid(String code) => code.trim().length >= 6;

  void _submit() {
    final code = _codeController.text.trim();
    final confirm = _confirmController.text.trim();

    if (!_isValid(code)) {
      setState(() => _error = 'Le code doit contenir au moins 6 caractères.');
      return;
    }

    if (code != confirm) {
      setState(() => _error = 'Les deux codes ne correspondent pas.');
      return;
    }

    Navigator.of(context).pop(code);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.requireCurrent
            ? 'Vérifier le code de secours'
            : 'Définir un code de secours',
      ),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _codeController,
            autofocus: true,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Code de secours',
              helperText: '6 caractères minimum',
            ),
          ),
          if (!widget.requireCurrent) ...[
            const SizedBox(height: TenaSpacing.md),
            TextField(
              controller: _confirmController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Confirmer le code',
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: TenaSpacing.md),
            Text(
              _error!,
              style: const TextStyle(color: TenaColors.danger, fontSize: 12.5),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

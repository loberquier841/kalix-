import 'dart:async';

import '../services/unlock_log_service.dart';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/security_service.dart';
import '../theme/tena_theme.dart';

/// Écran de déverrouillage affiché avant toute donnée financière.
///
/// Le PIN est vérifié contre un condensat salé (voir [SecurityService]) ; la
/// biométrie n'est proposée que si elle a été activée dans les réglages.
class LockScreen extends StatefulWidget {
  final VoidCallback onUnlocked;

  /// Service injectable pour les tests ; par défaut, le service système.
  final SecurityService? securityService;

  const LockScreen({super.key, required this.onUnlocked, this.securityService});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  late final SecurityService _security =
      widget.securityService ?? SecurityService();
  final TextEditingController _pinController = TextEditingController();
  final FocusNode _pinFocus = FocusNode();

  bool _loading = true;
  bool _hasPin = false;
  bool _password = false;
  bool _biometricsEnabled = false;
  bool _busy = false;
  bool _storageError = false;
  String _biometricLabel = 'Biométrie';
  String? _error;
  DateTime? _lockoutUntil;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _pinController.dispose();
    _pinFocus.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (mounted) setState(() => _loading = true);
    try {
      final hasPin = await _security.hasPin();
      final password = hasPin && await _security.usesPassword();
      final biometricsEnabled = await _security.biometricsEnabled();
      final biometricsAvailable = await _security.canUseBiometrics();
      final label = biometricsEnabled && biometricsAvailable
          ? await _security.biometricLabel()
          : 'Biométrie';
      // Persisté (KALIX-F00401–00450) : un redémarrage de l'app ne doit pas
      // remettre la temporisation à zéro.
      final lockoutUntil = await _security.getPinLockoutUntil();

      if (!mounted) return;

      setState(() {
        _hasPin = hasPin;
        _password = password;
        _biometricsEnabled = biometricsEnabled && biometricsAvailable;
        _biometricLabel = label;
        _lockoutUntil = lockoutUntil;
        _storageError = false;
        _loading = false;
      });
    } on SecurityStorageException {
      // Échec fermé : on ne déverrouille jamais quand l'état de sécurité est
      // illisible. La personne peut réessayer, mais pas entrer sans PIN.
      if (!mounted) return;
      setState(() {
        _storageError = true;
        _loading = false;
      });
    }
  }

  Future<void> _unlockWithPin() async {
    if (_busy) return;

    if (_lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!)) {
      final secondsLeft =
          _lockoutUntil!.difference(DateTime.now()).inSeconds + 1;
      setState(
        () => _error = 'Trop de tentatives. Réessaie dans $secondsLeft s.',
      );
      return;
    }

    final pin = _pinController.text;

    if (!SecurityService.isValidSecret(pin)) {
      setState(
        () => _error = _password
            ? 'Saisis ton mot de passe.'
            : 'Saisis ton PIN (4 à 8 chiffres).',
      );
      return;
    }

    setState(() {
      _busy = true;
      _error = null;
    });

    final valid = await _security.verifyPin(pin);
    unawaited(UnlockLogService.record(UnlockMethod.pin, success: valid));

    if (!mounted) return;

    if (valid) {
      _lockoutUntil = null;
      await _security.resetFailedPinAttempts();
      widget.onUnlocked();
      return;
    }

    _lockoutUntil = await _security.recordFailedPinAttempt();

    if (!mounted) return;
    _pinController.clear();
    _pinFocus.requestFocus();
    setState(() {
      _busy = false;
      if (_lockoutUntil != null) {
        final sec = _lockoutUntil!.difference(DateTime.now()).inSeconds + 1;
        _error = 'PIN incorrect. Attente de $sec s requise.';
      } else {
        _error = 'PIN incorrect.';
      }
    });
  }

  Future<void> _unlockWithBiometric() async {
    if (_busy) return;

    setState(() {
      _busy = true;
      _error = null;
    });

    final valid = await _security.authenticateBiometric();
    unawaited(UnlockLogService.record(UnlockMethod.biometric, success: valid));

    if (!mounted) return;

    if (valid) {
      widget.onUnlocked();
      return;
    }

    setState(() {
      _busy = false;
      _error = 'Déverrouillage biométrique annulé ou refusé.';
    });
  }

  /// KALIX-F00901–00950 : le code de secours n'avait aucune limite de
  /// tentatives (contrairement au PIN) — un attaquant avec accès physique
  /// pouvait l'essayer indéfiniment. Partage désormais le même compteur et la
  /// même temporisation persistée que le PIN (`SecurityService`), pour
  /// qu'on ne puisse pas contourner la protection anti-force-brute en
  /// passant par le code de secours.
  Future<void> _unlockWithBackupCode() async {
    if (_busy) return;

    if (_lockoutUntil != null && DateTime.now().isBefore(_lockoutUntil!)) {
      final secondsLeft =
          _lockoutUntil!.difference(DateTime.now()).inSeconds + 1;
      setState(
        () => _error = 'Trop de tentatives. Réessaie dans $secondsLeft s.',
      );
      return;
    }

    final code = await showDialog<String>(
      context: context,
      builder: (ctx) {
        final c = TextEditingController();
        String? err;
        return StatefulBuilder(
          builder: (ctx, setS) {
            return AlertDialog(
              title: const Text('Code de secours'),
              content: TextField(
                controller: c,
                obscureText: true,
                decoration: InputDecoration(
                  labelText: 'Code de secours',
                  errorText: err,
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Annuler'),
                ),
                FilledButton(
                  onPressed: () async {
                    final ok = await _security.verifyBackupCode(c.text);
                    unawaited(
                      UnlockLogService.record(
                        UnlockMethod.backupCode,
                        success: ok,
                      ),
                    );
                    if (!ctx.mounted) return;
                    if (ok) {
                      await _security.resetFailedPinAttempts();
                      if (!ctx.mounted) return;
                      Navigator.pop(ctx, c.text);
                      return;
                    }
                    final lockoutUntil = await _security
                        .recordFailedPinAttempt();
                    if (!ctx.mounted) return;
                    _lockoutUntil = lockoutUntil;
                    if (lockoutUntil != null) {
                      Navigator.pop(ctx, null);
                    } else {
                      setS(() => err = 'Code incorrect');
                    }
                  },
                  child: const Text('Déverrouiller'),
                ),
              ],
            );
          },
        );
      },
    );

    if (!mounted) return;

    if (code != null) {
      _lockoutUntil = null;
      widget.onUnlocked();
      return;
    }

    if (_lockoutUntil != null) {
      final sec = _lockoutUntil!.difference(DateTime.now()).inSeconds + 1;
      setState(() => _error = 'Trop de tentatives. Attente de $sec s requise.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TenaColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(TenaSpacing.xl),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: TenaColors.goldGradient),
                      borderRadius: TenaRadius.xl,
                      border: Border.all(color: TenaColors.goldMuted),
                      boxShadow: TenaShadows.gold,
                    ),
                    child: Icon(
                      Icons.lock_outline_rounded,
                      color: TenaColors.goldLight,
                      size: 34,
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.lg),
                  Text(
                    'KALIX',
                    style: TextStyle(
                      color: TenaColors.goldLight,
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 4,
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.sm),
                  Text(
                    'Application verrouillée',
                    style: TextStyle(
                      color: TenaColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.xxl),
                  if (_loading)
                    const CircularProgressIndicator(strokeWidth: 2)
                  else if (_storageError) ...[
                    Text(
                      'Le stockage sécurisé du système est inaccessible. Par '
                      'sécurité, KALIX reste verrouillé. Tes données ne sont '
                      'pas supprimées.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: TenaColors.textSecondary),
                    ),
                    const SizedBox(height: TenaSpacing.md),
                    OutlinedButton(
                      onPressed: _load,
                      child: const Text('Réessayer'),
                    ),
                  ] else ...[
                    if (_hasPin) ...[
                      TextField(
                        controller: _pinController,
                        focusNode: _pinFocus,
                        autofocus: true,
                        enabled: !_busy,
                        obscureText: true,
                        keyboardType: _password
                            ? TextInputType.visiblePassword
                            : TextInputType.number,
                        textAlign: TextAlign.center,
                        maxLength: _password
                            ? SecurityService.maxSecretLength
                            : SecurityService.maxPinLength,
                        inputFormatters: [
                          if (!_password)
                            FilteringTextInputFormatter.digitsOnly,
                        ],
                        style: TextStyle(
                          fontSize: 22,
                          letterSpacing: _password ? 1 : 10,
                          color: TenaColors.textPrimary,
                        ),
                        decoration: InputDecoration(
                          hintText: _password ? 'Mot de passe' : 'PIN',
                          counterText: '',
                          border: OutlineInputBorder(),
                        ),
                        onSubmitted: (_) => _unlockWithPin(),
                      ),
                      const SizedBox(height: TenaSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _busy ? null : _unlockWithPin,
                          child: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Text('Déverrouiller'),
                        ),
                      ),
                    ],
                    if (_biometricsEnabled) ...[
                      const SizedBox(height: TenaSpacing.md),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _unlockWithBiometric,
                          icon: const Icon(Icons.fingerprint),
                          label: Text(_biometricLabel),
                        ),
                      ),
                    ],
                    const SizedBox(height: TenaSpacing.sm),
                    TextButton(
                      onPressed: _busy ? null : _unlockWithBackupCode,
                      child: const Text('Utiliser un code de secours'),
                    ),
                    if (!_hasPin && !_biometricsEnabled) ...[
                      Text(
                        'Aucun déverrouillage configuré.',
                        style: TextStyle(color: TenaColors.textSecondary),
                      ),
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: TenaSpacing.md),
                      Text(
                        _error!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: TenaColors.danger),
                      ),
                    ],
                    const SizedBox(height: TenaSpacing.xl),
                    Text(
                      '${_password ? 'Le mot de passe' : 'Le PIN'} est vérifié '
                      'sur cet appareil uniquement. '
                      'Aucune donnée n’est envoyée sur Internet.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: TenaColors.textTertiary,
                        fontSize: 11.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

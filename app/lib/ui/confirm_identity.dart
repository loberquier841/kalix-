import 'package:flutter/material.dart';

import '../services/security_service.dart';
import '../services/unlock_log_service.dart';

/// Redemande la biométrie ou le PIN avant une action sensible (export,
/// déconnexion d'une banque), même si l'application est déjà ouverte.
///
/// Sans verrou configuré, l'action passe. État de sécurité illisible : refus.
Future<bool> confirmIdentity(
  BuildContext context,
  String reason, {
  SecurityService? security,
}) async {
  final sec = security ?? SecurityService();
  try {
    if (!await sec.hasPin()) return true;
    if (await sec.biometricsEnabled() &&
        await sec.canUseBiometrics() &&
        await sec.authenticateBiometric()) {
      return true;
    }
    final until = await sec.getPinLockoutUntil();
    if (until != null && DateTime.now().isBefore(until)) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Trop de tentatives. Réessaie dans un instant.')));
      }
      return false;
    }
    if (!context.mounted) return false;
    final password = await sec.usesPassword();
    if (!context.mounted) return false;
    var pin = '';
    final entered = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(reason),
        content: TextField(
          autofocus: true,
          obscureText: true,
          keyboardType: password
              ? TextInputType.visiblePassword
              : TextInputType.number,
          decoration:
              InputDecoration(labelText: password ? 'Mot de passe' : 'PIN'),
          onChanged: (v) => pin = v,
          onSubmitted: (_) => Navigator.pop(ctx, true),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler')),
          FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Confirmer')),
        ],
      ),
    );
    if (entered != true) return false;
    final ok = await sec.verifyPin(pin);
    await UnlockLogService.record(UnlockMethod.pin, success: ok);
    if (ok) {
      await sec.resetFailedPinAttempts();
      return true;
    }
    await sec.recordFailedPinAttempt();
    if (context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Code incorrect.')));
    }
    return false;
  } catch (_) {
    return false;
  }
}

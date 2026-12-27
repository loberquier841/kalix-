import 'package:shared_preferences/shared_preferences.dart';

import 'notification_service.dart';
import 'kalix_cloud_service.dart';

/// Signale, dans Notifications, un appareil jamais vu sur le compte KALIX.
///
/// Le serveur ne prévient pas les appareils : la liste est relue tant que
/// l'application est ouverte et connectée au compte. Une application fermée
/// ne reçoit donc l'alerte qu'à sa prochaine connexion.
class NewDeviceAlert {
  const NewDeviceAlert._();

  static const _key = 'kalix_known_cloud_devices';

  static Future<void> announce(List<CloudDevice> devices) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final known = prefs.getStringList(_key);
      await prefs.setStringList(_key, [for (final d in devices) d.id]);
      if (known == null) return;
      final muted = await NotificationService.mutedKinds();
      if (muted.contains(NotificationKind.security)) return;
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
      // L'alerte est un plus : elle ne doit rien bloquer.
    }
  }

  /// Sans session ouverte, ne fait rien (aucun appel réseau).
  static Future<void> check(KalixCloudService service) async {
    if (service.session == null) return;
    try {
      await announce(await service.devices());
    } catch (_) {
      // Hors ligne : on réessaiera.
    }
  }
}

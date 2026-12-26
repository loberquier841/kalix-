import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';
import '../services/app_scope.dart';
import '../services/alert_service.dart';
import '../services/notification_service.dart';
import '../theme/tena_theme.dart';

/// Centre de notifications locales (LOT 9) — données réelles, aucune fausse alerte.
class NotificationsPage extends StatefulWidget {
  const NotificationsPage({super.key});
  @override
  State<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends State<NotificationsPage> {
  List<BudgetNotification> _items = const [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _refresh(); }

  Future<void> _refresh() async {
    setState(() => _loading = true);
    final userId = AppScope.activeUserId;
    try {
      await AlertService.evaluate(userId: userId);
    } catch (_) {}
    final list = await NotificationService.getNotifications(userId: userId);
    if (!mounted) return;
    setState(() { _items = list; _loading = false; });
  }

  Future<void> _openSettings() async {
    final userId = AppScope.activeUserId;
    final muted = await NotificationService.mutedKinds(userId: userId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Alertes à recevoir'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final kind in NotificationKind.values)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(kind.label),
                  value: !muted.contains(kind),
                  onChanged: (enabled) async {
                    await NotificationService.setKindEnabled(kind, enabled,
                        userId: userId);
                    setDialogState(() =>
                        enabled ? muted.remove(kind) : muted.add(kind));
                  },
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Fermer'),
            ),
          ],
        ),
      ),
    );
    if (mounted) await _refresh();
  }

  Future<void> _clearAll() async {
    await NotificationService.markAllRead(userId: AppScope.activeUserId);
    await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Notifications')),
      body: Padding(padding: const EdgeInsets.all(TenaSpacing.lg), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Alertes locales calculées depuis tes données réelles.', style: const TextStyle(color: TenaColors.textSecondary, fontSize: 12))),
          TextButton(onPressed: _clearAll, child: const Text('Tout effacer')),
          IconButton(tooltip: 'Régler les alertes', icon: const Icon(Icons.tune), onPressed: _openSettings),
          IconButton(tooltip: 'Actualiser', icon: const Icon(Icons.refresh), onPressed: _refresh),
        ]),
        const SizedBox(height: 12),
        Expanded(child: _loading ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty ? const Center(child: Text('Aucune notification pour le moment.', style: TextStyle(color: TenaColors.textSecondary)))
          : ListView.separated(itemCount: _items.length, separatorBuilder: (_, __) => const SizedBox(height: 8), itemBuilder: (c,i){
            final n = _items[i];
            final color = n.severity == NotificationSeverity.critical ? TenaColors.danger : (n.severity == NotificationSeverity.warning ? TenaColors.gold : TenaColors.info);
            return Card(child: ListTile(
              leading: Icon(Icons.notifications_active_outlined, color: color),
              title: Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700)),
              subtitle: Text('${PrivacyService.mask(n.message)}\n${n.createdAt.toLocal().toString().substring(0,16)}', style: const TextStyle(fontSize: 12)),
              isThreeLine: true,
              trailing: IconButton(tooltip: 'Supprimer', icon: const Icon(Icons.close), onPressed: () async { await NotificationService.remove(n.id, userId: AppScope.activeUserId); await _refresh(); }),
            ));
          })),
      ])),
    );
  }
}

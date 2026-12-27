import 'package:flutter/material.dart';
import '../services/health_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Centre de Santé KALIX — diagnostic en direct de la base, des sauvegardes et du stockage.
class HealthCenterPage extends StatefulWidget {
  const HealthCenterPage({super.key});

  @override
  State<HealthCenterPage> createState() => _HealthCenterPageState();
}

class _HealthCenterPageState extends State<HealthCenterPage> {
  HealthCheckReport? _report;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _runCheck();
  }

  Future<void> _runCheck() async {
    setState(() => _loading = true);
    final report = await HealthService.instance.checkHealth();
    if (!mounted) return;
    setState(() {
      _report = report;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Centre de Santé KALIX'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Relancer le diagnostic',
            onPressed: _runCheck,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _report == null
              ? const Center(child: Text('Impossible d’effectuer le diagnostic.'))
              : ListView(
                  padding: const EdgeInsets.all(TenaSpacing.lg),
                  children: [
                    TenaCard(
                      highlighted: _report!.allGood,
                      padding: const EdgeInsets.all(TenaSpacing.lg),
                      child: Row(
                        children: [
                          Icon(
                            _report!.allGood ? Icons.check_circle : Icons.warning_amber,
                            color: _report!.allGood ? TenaColors.success : TenaColors.danger,
                            size: 36,
                          ),
                          const SizedBox(width: TenaSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _report!.allGood
                                      ? 'Système KALIX 100% Opérationnel'
                                      : 'Attention requise sur le système',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  _report!.databaseMessage,
                                  style: TextStyle(color: TenaColors.textSecondary, fontSize: 13),
                                ),
                                for (final issue in _report!.issues) ...[
                                  const SizedBox(height: 4),
                                  Text(issue,
                                      style: const TextStyle(
                                          color: TenaColors.danger,
                                          fontSize: 13)),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: TenaSpacing.md),
                    TenaCard(
                      padding: const EdgeInsets.all(TenaSpacing.md),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('Statistiques du coffre local',
                              style: TextStyle(fontWeight: FontWeight.bold)),
                          const Divider(),
                          ListTile(
                            leading: Icon(Icons.receipt_long, color: TenaColors.gold),
                            title: const Text('Transactions enregistrées'),
                            trailing: Text('${_report!.totalTransactions}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                          ListTile(
                            leading: Icon(Icons.account_balance, color: TenaColors.gold),
                            title: const Text('Comptes financiers'),
                            trailing: Text('${_report!.totalAccounts}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                          ListTile(
                            leading: Icon(Icons.backup, color: TenaColors.gold),
                            title: const Text('Sauvegardes locales valides'),
                            trailing: Text('${_report!.totalBackups}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
    );
  }
}

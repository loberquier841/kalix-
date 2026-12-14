import 'package:flutter/material.dart';

import '../models/banking/bank_import.dart';
import '../services/app_scope.dart';
import '../services/database_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Historique des relevés importés (catalogue KALIX-F04401–04450).
///
/// La table `bank_imports` est alimentée depuis le 2026-12-14 par
/// `ImportCsvPage` ; avant cette date elle restait toujours vide, quel que
/// soit le nombre d'imports réellement effectués.
class ImportHistoryPage extends StatefulWidget {
  const ImportHistoryPage({super.key});

  @override
  State<ImportHistoryPage> createState() => _ImportHistoryPageState();
}

class _ImportHistoryPageState extends State<ImportHistoryPage> {
  final _db = DatabaseService.instance;
  bool _loading = true;
  List<BankImportRecord> _records = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final rows =
        await _db.getBankImportRecords(userId: AppScope.activeUserId);
    rows.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (!mounted) return;
    setState(() {
      _records = rows;
      _loading = false;
    });
  }

  Future<void> _undo(BankImportRecord record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Annuler cet import ?'),
        content: Text(
          'Les ${record.transactionIds.length} transaction(s) créées par '
          'cet import seront supprimées (récupérables depuis la corbeille). '
          'Rien d\'autre ne sera touché.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Non'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Annuler l\'import'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _db.undoBankImportRecord(record.id, userId: AppScope.activeUserId);
    if (!mounted) return;
    tenaShowSnack(context, 'Import annulé.');
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Historique des imports')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _records.isEmpty
              ? const TenaEmptyState(
                  icon: Icons.history_rounded,
                  title: 'Aucun import pour le moment',
                  message:
                      'Les relevés que vous importez (CSV, OFX, QIF, CAMT, '
                      'Excel) apparaîtront ici.',
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(TenaSpacing.lg),
                    children: [
                      for (final record in _records)
                        Padding(
                          padding:
                              const EdgeInsets.only(bottom: TenaSpacing.sm),
                          child: _ImportRecordTile(
                            record: record,
                            onUndo: record.status.canUndo
                                ? () => _undo(record)
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
    );
  }
}

class _ImportRecordTile extends StatelessWidget {
  final BankImportRecord record;
  final VoidCallback? onUndo;

  const _ImportRecordTile({required this.record, this.onUndo});

  Color _statusColor() {
    switch (record.status) {
      case BankImportStatus.completed:
        return TenaColors.success;
      case BankImportStatus.failed:
        return TenaColors.danger;
      case BankImportStatus.undone:
        return TenaColors.textTertiary;
      case BankImportStatus.previewed:
        return TenaColors.gold;
    }
  }

  @override
  Widget build(BuildContext context) {
    return TenaCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  record.fileName,
                  style: TenaLabels.body
                      .copyWith(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_formatDate(record.createdAt)} · ${record.format.label}'
                  ' · ${record.importedRows} importée(s)'
                  '${record.duplicateRows > 0 ? ' · ${record.duplicateRows} doublon(s)' : ''}',
                  style: TenaLabels.body
                      .copyWith(fontSize: 11, color: TenaColors.textTertiary),
                ),
                const SizedBox(height: 2),
                Text(
                  record.status.label,
                  style: TenaLabels.body.copyWith(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: _statusColor(),
                  ),
                ),
              ],
            ),
          ),
          if (onUndo != null)
            TextButton(
              onPressed: onUndo,
              child: const Text('Annuler'),
            ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

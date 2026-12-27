import '../services/banking/reconciliation.dart';
import '../services/banking/bank_label.dart';
import '../ui/user_error.dart';
import 'package:flutter/material.dart';

import '../models/banking/bank_transaction.dart';
import '../models/transaction.dart' as model;
import '../services/database_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Revue des opérations importées depuis un connecteur bancaire
/// (GoCardless, Powens…).
///
/// Ces opérations sont stockées dans `bank_transactions` dès l'import, mais
/// restent distinctes des transactions TENΛ tant qu'elles n'ont pas été
/// acceptées ici : sans cette page, un import réussi restait invisible
/// (aucun écran ne lisait cette table).
class BankTransactionsReviewPage extends StatefulWidget {
  final String accountId;
  final String accountName;

  const BankTransactionsReviewPage({
    super.key,
    required this.accountId,
    required this.accountName,
  });

  @override
  State<BankTransactionsReviewPage> createState() =>
      _BankTransactionsReviewPageState();
}

class _BankTransactionsReviewPageState
    extends State<BankTransactionsReviewPage> {
  final _db = DatabaseService.instance;
  bool _loading = true;
  String? _error;
  List<BankTransaction> _transactions = const [];
  bool _busyId = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Lignes affichées : un long historique se charge à la demande.
  static const int _pageSize = 50;
  int _shown = _pageSize;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await _db.getBankTransactions(accountId: widget.accountId);
      rows.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
      final entries = await _db.getTransactions();
      final linked = {
        for (final r in rows)
          if (r.linkedTransactionId != null) r.linkedTransactionId!,
      };
      _matches.clear();
      for (final r in rows.where((r) => r.linkedTransactionId == null)) {
        final m = matchingEntry(r, entries, alreadyLinked: linked);
        if (m == null) continue;
        _matches[r.id] = m;
        linked.add(m.id);
      }
      if (!mounted) return;
      setState(() {
        _transactions = rows;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = 'Chargement impossible : ${userError(error)}';
        _loading = false;
      });
    }
  }

  /// Saisies manuelles proposées au rapprochement, par ligne de banque.
  final Map<String, model.Transaction> _matches = {};

  Future<void> _link(BankTransaction tx, model.Transaction entry) async {
    await _db.updateBankTransaction(tx.copyWith(
      status: BankTransactionStatus.reconciled,
      linkedTransactionId: entry.id,
    ));
    if (!mounted) return;
    tenaShowSnack(context, 'Rapprochée avec ta saisie, sans doublon.');
    await _load();
  }

  /// Crée la transaction TENΛ correspondante puis marque la ligne de relevé
  /// comme rapprochée, sans jamais la compter deux fois (le lien est
  /// conservé via [BankTransaction.linkedTransactionId]).
  Future<void> _accept(BankTransaction tx) async {
    if (_busyId) return;
    setState(() => _busyId = true);
    try {
      final transaction = model.Transaction(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        amountCents: tx.amountCents,
        category: tx.category.isNotEmpty ? tx.category : 'Non classée',
        description: tx.label,
        date: tx.transactionDate,
        type: tx.type.budgetType,
        accountId: tx.accountId,
        isReconciled: true,
        notes: tx.notes,
      );
      await _db.insertTransaction(transaction);
      await _db.updateBankTransaction(
        tx.copyWith(
          status: BankTransactionStatus.reconciled,
          linkedTransactionId: transaction.id,
        ),
      );
      if (!mounted) return;
      tenaShowSnack(context, 'Opération ajoutée à tes transactions.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      tenaShowSnack(context, 'Impossible d’accepter cette opération : ${userError(error)}',
          error: true);
    } finally {
      if (mounted) setState(() => _busyId = false);
    }
  }

  /// Permet de renommer le libellé affiché/utilisé lors de l'acceptation,
  /// sans perdre le libellé d'origine de la banque (`originalLabel`),
  /// jamais modifiable, conservé pour référence (KALIX-F03801–03850).
  Future<void> _editLabel(BankTransaction tx) async {
    final controller = TextEditingController(text: tx.label);
    final newLabel = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renommer l’opération'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Libellé',
            helperText: tx.originalLabel != null && tx.originalLabel != tx.label
                ? 'Libellé d’origine (banque) : ${tx.originalLabel}'
                : null,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text.trim()),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (newLabel == null || newLabel.isEmpty || newLabel == tx.label) return;
    await _db.updateBankTransaction(
      tx.copyWith(
        label: newLabel,
        originalLabel: tx.originalLabel ?? tx.label,
      ),
    );
    if (!mounted) return;
    await _load();
  }

  Future<void> _ignore(BankTransaction tx) async {
    if (_busyId) return;
    setState(() => _busyId = true);
    try {
      await _db.deleteBankTransaction(tx.id);
      if (!mounted) return;
      tenaShowSnack(context, 'Opération ignorée.');
      await _load();
    } catch (error) {
      if (!mounted) return;
      tenaShowSnack(context, 'Impossible d’ignorer cette opération : ${userError(error)}',
          error: true);
    } finally {
      if (mounted) setState(() => _busyId = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final pending =
        _transactions.where((t) => t.linkedTransactionId == null).toList();
    final accepted =
        _transactions.where((t) => t.linkedTransactionId != null).toList();

    final visiblePending = pending.take(_shown).toList();
    final visibleAccepted =
        accepted.take(_shown - visiblePending.length).toList();
    final hidden = _transactions.length -
        visiblePending.length -
        visibleAccepted.length;

    return Scaffold(
      appBar: AppBar(
        title: Text('Opérations importées — ${widget.accountName}'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Text(_error!,
                      style: const TextStyle(color: TenaColors.danger)))
              : _transactions.isEmpty
                  ? const TenaEmptyState(
                      icon: Icons.receipt_long_outlined,
                      title: 'Aucune opération importée',
                      message:
                          'Synchronise une connexion bancaire pour voir ses '
                          'opérations apparaître ici.',
                    )
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                        padding: const EdgeInsets.all(TenaSpacing.lg),
                        children: [
                          if (pending.isNotEmpty) ...[
                            const TenaSectionTitle(
                              title: 'À valider',
                            ),
                            const SizedBox(height: TenaSpacing.sm),
                            for (final tx in visiblePending)
                              Padding(
                                padding:
                                    const EdgeInsets.only(bottom: TenaSpacing.sm),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    _BankTransactionTile(
                                      tx: tx,
                                      busy: _busyId,
                                      onAccept: () => _accept(tx),
                                      onIgnore: () => _ignore(tx),
                                      onEditLabel: () => _editLabel(tx),
                                    ),
                                    if (_matches[tx.id] != null &&
                                        tx.status !=
                                            BankTransactionStatus.cancelled)
                                      TextButton.icon(
                                        onPressed: () =>
                                            _link(tx, _matches[tx.id]!),
                                        icon: const Icon(Icons.link, size: 16),
                                        label: Text(
                                            'Déjà saisie (« ${_matches[tx.id]!.description} ») : rapprocher'),
                                      ),
                                  ],
                                ),
                              ),
                            const SizedBox(height: TenaSpacing.lg),
                          ],
                          if (visibleAccepted.isNotEmpty) ...[
                            const TenaSectionTitle(
                              title: 'Déjà acceptées',
                            ),
                            const SizedBox(height: TenaSpacing.sm),
                            for (final tx in visibleAccepted)
                              Padding(
                                padding:
                                    const EdgeInsets.only(bottom: TenaSpacing.sm),
                                child: _BankTransactionTile(tx: tx, busy: true),
                              ),
                          ],
                          if (hidden > 0)
                            TextButton(
                              onPressed: () =>
                                  setState(() => _shown += _pageSize),
                              child: Text('Voir plus ($hidden restantes)'),
                            ),
                        ],
                      ),
                    ),
    );
  }
}

class _BankTransactionTile extends StatelessWidget {
  final BankTransaction tx;
  final bool busy;
  final VoidCallback? onAccept;
  final VoidCallback? onIgnore;
  final VoidCallback? onEditLabel;

  const _BankTransactionTile({
    required this.tx,
    required this.busy,
    this.onAccept,
    this.onIgnore,
    this.onEditLabel,
  });

  @override
  Widget build(BuildContext context) {
    final accepted = tx.linkedTransactionId != null;
    final color = tx.isExpense ? TenaColors.danger : TenaColors.success;
    final sign = tx.isExpense ? '-' : '+';
    final amount = (tx.absoluteAmountCents / 100).toStringAsFixed(2);

    return TenaCard(
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  merchantName(tx.label) ?? tx.label,
                  style: TenaLabels.body
                      .copyWith(fontWeight: FontWeight.w600, fontSize: 13.5),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_formatDate(tx.transactionDate)} · ${tx.type.label}'
                  ' · ${tx.status.label}'
                  '${accepted ? ' · Acceptée' : ''}',
                  style: TenaLabels.body.copyWith(
                    fontSize: 11,
                    color: tx.status == BankTransactionStatus.pending
                        ? TenaColors.gold
                        : TenaColors.textTertiary,
                  ),
                ),
                if (merchantName(tx.label) != null) ...[
                  const SizedBox(height: 2),
                  Text(tx.label,
                      style: TenaLabels.body.copyWith(
                          fontSize: 11, color: TenaColors.textTertiary)),
                ],
                if (tx.category != 'Non classée') ...[
                  const SizedBox(height: 2),
                  Text('Catégorie proposée : ${tx.category}',
                      style: TenaLabels.body.copyWith(
                          fontSize: 11, color: TenaColors.textSecondary)),
                ],
                if (tx.originalLabel != null && tx.originalLabel != tx.label) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Libellé banque : ${tx.originalLabel}',
                    style: TenaLabels.body.copyWith(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: TenaColors.textTertiary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Text(
            '$sign$amount ${tx.currency}',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
            ),
          ),
          // Une opération annulée par la banque ne s'ajoute pas au budget.
          if (!accepted && tx.status != BankTransactionStatus.cancelled) ...[
            const SizedBox(width: TenaSpacing.sm),
            IconButton(
              tooltip: 'Renommer',
              icon: const Icon(Icons.edit_outlined, size: 20),
              onPressed: busy ? null : onEditLabel,
            ),
            IconButton(
              tooltip: 'Ignorer',
              icon: const Icon(Icons.close, size: 20),
              onPressed: busy ? null : onIgnore,
            ),
            IconButton(
              tooltip: 'Accepter',
              icon: const Icon(Icons.check_circle_outline,
                  size: 20, color: TenaColors.success),
              onPressed: busy ? null : onAccept,
            ),
          ],
        ],
      ),
    );
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

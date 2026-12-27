import '../services/coin_service.dart';
import '../models/date_text.dart';
import '../models/loan_terms.dart';
import '../widgets/loan_dialog.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';

import '../models/finance_entry.dart';
import '../models/money.dart';
import '../services/app_scope.dart';
import '../services/finance360_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';

/// Gestion du patrimoine déclaratif : comptes, actifs et passifs saisis
/// manuellement. Aucune connexion bancaire n'est simulée.
class PatrimoinePage extends StatefulWidget {
  const PatrimoinePage({super.key});

  @override
  State<PatrimoinePage> createState() => _PatrimoinePageState();
}

class _PatrimoinePageState extends State<PatrimoinePage> {
  Finance360Snapshot? _snapshot;
  bool _loading = true;
  bool _showArchived = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// Valeur des cryptomonnaies suivies, comptée dans les actifs.
  int _coinsCents = 0;

  Future<void> _load() async {
    final snapshot = await Finance360Service.load(
      DateTime.now(),
      userId: AppScope.activeUserId,
    );

    var coins = 0;
    try {
      final held = await CoinService.load();
      coins = CoinService.valueCents(
          held, await CoinService.prices(held.map((c) => c.id)));
    } catch (_) {
      // Cours ou liste illisibles : le reste du patrimoine s'affiche.
    }

    if (!mounted) return;

    setState(() {
      _coinsCents = coins;
      _snapshot = snapshot;
      _loading = false;
    });
  }

  Future<void> _addEntry() async {
    final entry = await showDialog<FinanceEntry>(
      context: context,
      builder: (_) => const _FinanceEntryDialog(),
    );

    if (entry == null) return;

    await Finance360Service.save(entry, userId: AppScope.activeUserId);
    await _load();

    if (mounted) tenaShowSnack(context, 'Entrée ajoutée au patrimoine.');
  }

  Future<void> _editEntry(FinanceEntry entry) async {
    final updated = await showDialog<FinanceEntry>(
      context: context,
      builder: (_) => _FinanceEntryDialog(entry: entry),
    );

    if (updated == null) return;

    await Finance360Service.save(updated, userId: AppScope.activeUserId);
    await _load();

    if (mounted) tenaShowSnack(context, 'Entrée mise à jour.');
  }

  Future<void> _archive(FinanceEntry entry) async {
    await Finance360Service.archive(entry.id, userId: AppScope.activeUserId);
    await _load();

    if (mounted) tenaShowSnack(context, 'Entrée archivée (aucune donnée supprimée).');
  }

  Future<void> _restore(FinanceEntry entry) async {
    await Finance360Service.restore(entry.id, userId: AppScope.activeUserId);
    await _load();

    if (mounted) tenaShowSnack(context, 'Entrée restaurée.');
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    final snapshot = _snapshot!;
    final visible = snapshot.entries
        .where((e) => _showArchived || !e.archived)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Patrimoine'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: _showArchived ? 'Masquer les archivées' : 'Afficher les archivées',
            icon: Icon(_showArchived ? Icons.visibility_off_outlined : Icons.visibility_outlined),
            onPressed: () => setState(() => _showArchived = !_showArchived),
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton(
        onPressed: _addEntry,
        tooltip: 'Ajouter une entrée',
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        children: [
          TenaSectionTitle(
            title: 'Vue d’ensemble',
            subtitle: 'Comptes, actifs et passifs déclarés localement. Aucune banque connectée.',
            icon: Icons.account_balance_outlined,
          ),
          const SizedBox(height: TenaSpacing.lg),
          LayoutBuilder(
            builder: (context, constraints) {
              final wide = constraints.maxWidth >= 760;

              final cards = [
                TenaStatCard(
                  label: 'Actifs',
                  value: PrivacyService.mask(Money.fromCents(snapshot.assetsCents + _coinsCents).format(symbol: true, group: true)),
                  icon: Icons.savings_outlined,
                  valueColor: TenaColors.success,
                ),
                TenaStatCard(
                  label: 'Passifs',
                  value: PrivacyService.mask(Money.fromCents(snapshot.liabilitiesCents).format(symbol: true, group: true)),
                  icon: Icons.credit_card_outlined,
                  valueColor: TenaColors.danger,
                ),
                TenaStatCard(
                  label: 'Patrimoine net',
                  value: PrivacyService.mask(Money.fromCents(snapshot.netWorthCents + _coinsCents).format(symbol: true, group: true)),
                  icon: Icons.balance_rounded,
                  valueColor: snapshot.netWorthCents + _coinsCents >= 0
                      ? TenaColors.goldLight
                      : TenaColors.danger,
                  hint: '${_coinsCents > 0 ? 'Crypto comprise. ' : ''}'
                      'Épargne objectifs : '
                      '${PrivacyService.mask(Money.fromCents(snapshot.savingsGoalsCents).format(symbol: true))}',
                ),
              ];

              if (wide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < cards.length; i++) ...[
                      if (i > 0) const SizedBox(width: TenaSpacing.md),
                      Expanded(child: cards[i]),
                    ],
                  ],
                );
              }

              return Column(
                children: [
                  for (var i = 0; i < cards.length; i++) ...[
                    if (i > 0) const SizedBox(height: TenaSpacing.md),
                    cards[i],
                  ],
                ],
              );
            },
          ),
          const SizedBox(height: TenaSpacing.xxl),
          if (visible.isEmpty)
            TenaEmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Aucune entrée de patrimoine',
              message:
                  'Ajoute un compte courant, une épargne, un bien ou un crédit pour suivre ton patrimoine net. '
                  'Les données restent sur cet appareil.',
              actionLabel: 'Ajouter une entrée',
              onAction: _addEntry,
            )
          else
            for (final kind in FinanceEntryKind.values) ...[
              if (visible.any((e) => e.kind == kind)) ...[
                TenaSectionTitle(
                  title: _kindLabel(kind),
                  icon: _kindIcon(kind),
                ),
                const SizedBox(height: TenaSpacing.sm),
                for (final entry in visible.where((e) => e.kind == kind))
                  Padding(
                    padding: const EdgeInsets.only(bottom: TenaSpacing.sm),
                    child: _EntryTile(
                      entry: entry,
                      onTap: () => _editEntry(entry),
                      onSave: (changed) async {
                        await Finance360Service.save(changed,
                            userId: AppScope.activeUserId);
                        await _load();
                      },
                      onArchive: entry.archived ? null : () => _archive(entry),
                      onRestore: entry.archived ? () => _restore(entry) : null,
                    ),
                  ),
                const SizedBox(height: TenaSpacing.lg),
              ],
            ],
        ],
      ),
    );
  }

  static String _kindLabel(FinanceEntryKind kind) => switch (kind) {
        FinanceEntryKind.account => 'Comptes',
        FinanceEntryKind.asset => 'Actifs',
        FinanceEntryKind.liability => 'Passifs',
      };

  static IconData _kindIcon(FinanceEntryKind kind) => switch (kind) {
        FinanceEntryKind.account => Icons.account_balance_wallet_outlined,
        FinanceEntryKind.asset => Icons.home_work_outlined,
        FinanceEntryKind.liability => Icons.request_quote_outlined,
      };
}

class _EntryTile extends StatelessWidget {
  final FinanceEntry entry;
  final VoidCallback onTap;
  final VoidCallback? onArchive;
  final VoidCallback? onRestore;
  final Future<void> Function(FinanceEntry)? onSave;

  const _EntryTile({
    this.onSave,
    required this.entry,
    required this.onTap,
    this.onArchive,
    this.onRestore,
  });

  Future<void> _addRepayment(BuildContext context) async {
    var typed = '';
    final cents = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Remboursement'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Restant dû : ${Money.fromCents(entry.outstandingCents).format(symbol: true, group: true)}'),
              for (final r in entry.repayments.reversed.take(6))
                Text(
                  '${DateText.day(r.date)} : ${Money.fromCents(r.cents).format(symbol: true, group: true)}',
                  style: TextStyle(
                      fontSize: 12, color: TenaColors.textSecondary),
                ),
              TextField(
                autofocus: true,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration:
                    const InputDecoration(labelText: 'Montant remboursé'),
                onChanged: (v) => typed = v,
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(context, Money.tryParseToCents(typed)),
            child: const Text('Enregistrer'),
          ),
        ],
      ),
    );
    if (cents == null || cents <= 0 || cents > entry.outstandingCents) return;
    final updated = entry.copyWith(
      repayments: [...entry.repayments, Repayment(DateTime.now(), cents)],
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    );
    await onSave?.call(
        updated.copyWith(amountCents: updated.outstandingCents));
  }

  Future<void> _editLoan(BuildContext context) async {
    final terms = await showDialog<LoanTerms>(
      context: context,
      builder: (_) => LoanDialog(initial: entry.loan),
    );
    if (terms == null) return;
    // Le restant dû affiché suit le tableau.
    await onSave?.call(entry.copyWith(
      loan: terms,
      amountCents: terms.remainingAt(DateTime.now()),
      updatedAt: DateTime.now().toUtc().toIso8601String(),
    ));
  }

  @override
  Widget build(BuildContext context) {
    final isLiability = entry.kind == FinanceEntryKind.liability;
    final amountColor = isLiability ? TenaColors.danger : TenaColors.textPrimary;

    return TenaCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(
        horizontal: TenaSpacing.lg,
        vertical: TenaSpacing.md,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        entry.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                          color: TenaColors.textPrimary,
                        ),
                      ),
                    ),
                    if (entry.archived) ...[
                      const SizedBox(width: TenaSpacing.sm),
                      Text(
                        'archivée',
                        style: TextStyle(fontSize: 11, color: TenaColors.textTertiary),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    _subtypeLabel(entry.subtype),
                    if (entry.institution != null && entry.institution!.isNotEmpty)
                      entry.institution!,
                  ].join(' · '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: TenaColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: TenaSpacing.md),
          Text(
            PrivacyService.mask(Money.fromCents(entry.amountCents).format(symbol: true, group: true)),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
              color: amountColor,
            ),
          ),
          if (entry.tracksRepayments && !entry.archived)
            IconButton(
              tooltip: 'Noter un remboursement',
              icon: const Icon(Icons.payments_outlined, size: 19),
              onPressed: () => _addRepayment(context),
            ),
          if (isLiability &&
              !entry.archived &&
              (entry.subtype == 'loan' || entry.subtype == 'credit'))
            IconButton(
              tooltip: 'Échéancier',
              icon: const Icon(Icons.calendar_month_outlined, size: 19),
              onPressed: () => _editLoan(context),
            ),
          if (onArchive != null)
            IconButton(
              tooltip: 'Archiver',
              icon: const Icon(Icons.archive_outlined, size: 19),
              onPressed: onArchive,
            ),
          if (onRestore != null)
            IconButton(
              tooltip: 'Restaurer',
              icon: const Icon(Icons.unarchive_outlined, size: 19),
              onPressed: onRestore,
            ),
        ],
      ),
    );
  }

  static String _subtypeLabel(String subtype) => switch (subtype) {
        'current' => 'Compte courant',
        'savings' => 'Épargne',
        'cash' => 'Espèces',
        'investment' => 'Placement',
        'real_estate' => 'Immobilier',
        'vehicle' => 'Véhicule',
        'loan' => 'Prêt',
        'credit' => 'Crédit',
        'debt' => 'Dette personnelle',
        'receivable' => 'Argent prêté',
        _ => 'Autre',
      };
}

class _FinanceEntryDialog extends StatefulWidget {
  final FinanceEntry? entry;

  const _FinanceEntryDialog({this.entry});

  @override
  State<_FinanceEntryDialog> createState() => _FinanceEntryDialogState();
}

class _FinanceEntryDialogState extends State<_FinanceEntryDialog> {
  late FinanceEntryKind _kind;
  late String _subtype;
  late final TextEditingController _name;
  late final TextEditingController _institution;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  String? _error;

  @override
  void initState() {
    super.initState();
    final entry = widget.entry;
    _kind = entry?.kind ?? FinanceEntryKind.account;
    _subtype = entry?.subtype ?? 'current';
    _name = TextEditingController(text: entry?.name ?? '');
    _institution = TextEditingController(text: entry?.institution ?? '');
    _amount = TextEditingController(
      text: entry == null
          ? ''
          : Money.fromCents(entry.amountCents).format(group: true),
    );
    _notes = TextEditingController(text: entry?.notes ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _institution.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  List<(String, String)> get _subtypes => switch (_kind) {
        FinanceEntryKind.account => const [
            ('current', 'Compte courant'),
            ('savings', 'Épargne'),
            ('cash', 'Espèces'),
            ('other', 'Autre compte'),
          ],
        FinanceEntryKind.asset => const [
            ('real_estate', 'Immobilier'),
            ('investment', 'Placement'),
            ('vehicle', 'Véhicule'),
            ('receivable', 'Argent prêté à quelqu’un'),
            ('other', 'Autre actif'),
          ],
        FinanceEntryKind.liability => const [
            ('loan', 'Prêt'),
            ('credit', 'Crédit'),
            ('debt', 'Dette envers quelqu’un'),
            ('other', 'Autre dette'),
          ],
      };

  void _changeKind(FinanceEntryKind kind) {
    setState(() {
      _kind = kind;
      _subtype = _subtypes.first.$1;
    });
  }

  void _submit() {
    final name = _name.text.trim();
    final cents = Money.tryParseToCents(_amount.text);

    if (name.isEmpty) {
      setState(() => _error = 'Donne un nom à cette entrée.');
      return;
    }
    if (cents == null || cents < 0) {
      setState(() => _error = 'Montant invalide. Utilise par exemple 1 250,50.');
      return;
    }

    final now = DateTime.now().toUtc().toIso8601String();
    final existing = widget.entry;

    Navigator.of(context).pop(
      FinanceEntry(
        id: existing?.id ?? 'fe_${DateTime.now().microsecondsSinceEpoch}',
        kind: _kind,
        subtype: _subtype,
        name: name,
        institution: _institution.text.trim().isEmpty ? null : _institution.text.trim(),
        amountCents: cents,
        // Dette ou créance : le montant saisi à la main redevient le départ
        // tant qu'aucun remboursement n'est noté.
        initialAmountCents: (existing?.repayments.isEmpty ?? true)
            ? cents
            : existing!.initialAmountCents,
        repayments: existing?.repayments ?? const [],
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        archived: existing?.archived ?? false,
        loan: existing?.loan,
        createdAt: existing?.createdAt ?? now,
        updatedAt: now,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.entry == null ? 'Nouvelle entrée' : 'Modifier l’entrée'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            DropdownButtonFormField<FinanceEntryKind>(
              initialValue: _kind,
              decoration: const InputDecoration(labelText: 'Type'),
              items: const [
                DropdownMenuItem(value: FinanceEntryKind.account, child: Text('Compte')),
                DropdownMenuItem(value: FinanceEntryKind.asset, child: Text('Actif')),
                DropdownMenuItem(value: FinanceEntryKind.liability, child: Text('Passif')),
              ],
              onChanged: (value) {
                if (value != null) _changeKind(value);
              },
            ),
            const SizedBox(height: TenaSpacing.md),
            DropdownButtonFormField<String>(
              key: ValueKey(_kind),
              initialValue: _subtype,
              decoration: const InputDecoration(labelText: 'Catégorie'),
              items: [
                for (final option in _subtypes)
                  DropdownMenuItem(value: option.$1, child: Text(option.$2)),
              ],
              onChanged: (value) => setState(() => _subtype = value ?? _subtype),
            ),
            const SizedBox(height: TenaSpacing.md),
            TextField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Nom'),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: TenaSpacing.md),
            TextField(
              controller: _institution,
              decoration: const InputDecoration(
                labelText: 'Établissement (optionnel)',
              ),
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: TenaSpacing.md),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: _kind == FinanceEntryKind.liability
                    ? 'Restant dû'
                    : 'Montant',
                suffixText: '${Money.symbol}',
              ),
            ),
            const SizedBox(height: TenaSpacing.md),
            TextField(
              controller: _notes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Notes (optionnel)'),
            ),
            if (_error != null) ...[
              const SizedBox(height: TenaSpacing.md),
              Text(
                _error!,
                style: TextStyle(color: TenaColors.danger, fontSize: 12.5),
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

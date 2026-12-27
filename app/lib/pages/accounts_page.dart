import '../services/premium_gate.dart';
import '../models/date_text.dart';
import '../models/money.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account.dart';
import '../services/account_service.dart';
import '../services/app_scope.dart';
import '../theme/tena_theme.dart';

/// Page de gestion des comptes financiers locaux (LOT 12).
///
/// Affiche la liste des comptes, leurs soldes, et permet la création/ modification
/// de comptes. Toutes les opérations sont locales, hors ligne, avec SQLite.
class AccountsPage extends StatefulWidget {
  const AccountsPage({super.key});

  static String formatCents(int cents, String currency) {
    final amount = NumberFormat('#,##0.00', 'fr_FR').format(cents / 100);
    if (PrivacyService.instance.masked) return PrivacyService.hidden;
    return currency == 'EUR' ? '$amount ${Money.symbol}' : '$amount $currency';
  }

  @override
  State<AccountsPage> createState() => _AccountsPageState();
}

class _AccountsPageState extends State<AccountsPage> {
  List<Account> _accounts = [];
  List<AccountBalance> _balances = [];
  bool _loading = true;
  String _search = '';
  bool _showArchived = false;

  /// Comptes réellement affichés, filtrés par la recherche locale.
  List<Account> get _visibleAccounts {
    final query = _search.trim().toLowerCase();
    if (query.isEmpty) return _accounts;
    return _accounts
        .where((account) =>
            account.name.toLowerCase().contains(query) ||
            account.type.label.toLowerCase().contains(query) ||
            account.currency.toLowerCase().contains(query))
        .toList();
  }

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final accounts =
        await AccountService.getAccounts(includeArchived: _showArchived);
    final balances =
        await AccountService.getBalances(includeArchived: _showArchived);
    setState(() {
      _accounts = accounts;
      _balances = balances;
      _loading = false;
    });
  }

  Future<void> _archiveAccount(Account account) async {
    await AccountService.archive(account.id, userId: AppScope.activeUserId);
    await _loadData();
  }

  Future<void> _restoreAccount(Account account) async {
    await AccountService.restore(account.id, userId: AppScope.activeUserId);
    await _loadData();
  }

  Future<void> _refresh() async {
    await _loadData();
  }


  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final accounts = _visibleAccounts;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Comptes'),
        actions: [
          IconButton(
            tooltip: _showArchived
                ? 'Masquer les comptes archivés'
                : 'Afficher les comptes archivés',
            icon: Icon(
              _showArchived
                  ? Icons.visibility_off_outlined
                  : Icons.visibility_outlined,
            ),
            onPressed: () async {
              setState(() => _showArchived = !_showArchived);
              await _loadData();
            },
          ),
          IconButton(
            icon: const Icon(Icons.add),
            tooltip: 'Nouveau compte',
            onPressed: _showAddAccountDialog,
          ),
        ],
      ),
      body: Column(
        children: [
          // Filtre de recherche
          Padding(
            padding: const EdgeInsets.all(TenaSpacing.md),
            child: TextField(
              onChanged: (value) {
                setState(() {
                  _search = value.trim().toLowerCase();
                });
              },
              decoration: InputDecoration(
                hintText: 'Rechercher un compte...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
          // Résumé des soldes, tous établissements confondus.
          if (_balances.isNotEmpty)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: TenaSpacing.md),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Total des comptes : ${totalsByCurrency(_balances).entries.map((e) => AccountsPage.formatCents(e.value, e.key)).join(' + ')}',
                  style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: TenaColors.textPrimary),
                ),
              ),
            ),
          Expanded(
            child: accounts.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(TenaSpacing.lg),
                      child: Text(
                        _accounts.isEmpty
                            ? 'Aucun compte pour le moment. Crée ton premier '
                                'compte avec le bouton + : le solde sera '
                                'calculé à partir des mouvements réels.'
                            : 'Aucun compte ne correspond à cette recherche.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: TenaColors.textSecondary),
                      ),
                    ),
                  )
                : ListView.builder(
              padding: EdgeInsets.all(TenaSpacing.md),
              itemCount: accounts.length,
              itemBuilder: (context, index) {
                final account = accounts[index];
                final balance = _balances.isNotEmpty
                    ? _balances.firstWhere(
                        (b) => b.account.id == account.id,
                        orElse: () => _defaultAccountBalance(),
                      )
                    : _defaultAccountBalance();

                final accountColor = account.type.isDebt
                    ? TenaColors.danger
                    : TenaColors.gold;

                return Card(
                  margin: EdgeInsets.only(bottom: TenaSpacing.md),
                  child: InkWell(
                    onTap: () => _showAddAccountDialog(existing: account),
                    child: Padding(
                    padding: EdgeInsets.all(TenaSpacing.md),
                    child: Row(
                      children: [
                        // Icone de type de compte
                        CircleAvatar(
                          backgroundColor: accountColor.withValues(alpha: 0.1),
                          child: Icon(
                            _getIconForType(account.type),
                            color: accountColor,
                            size: 28,
                          ),
                        ),
                        const SizedBox(width: TenaSpacing.md),
                        // Infos du compte
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                account.name,
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.w600,
                                  color: TenaColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: TenaSpacing.xs),
                              Text(
                                account.coHolder.isEmpty
                                    ? '${account.type.label} • ${account.currency}'
                                    : '${account.type.label} avec ${account.coHolder} • ${account.currency}',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: TenaColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Solde
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              AccountsPage.formatCents(
                                  balance.balanceCents, account.currency),
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                                color: balance.balanceCents >= 0
                                    ? TenaColors.success
                                    : TenaColors.danger,
                              ),
                            ),
                            if (reservedOn(account.id, _balances) != 0)
                              Text(
                                'Hors enveloppes : ${AccountsPage.formatCents(balance.balanceCents - reservedOn(account.id, _balances), account.currency)}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: TenaColors.textSecondary,
                                ),
                              ),
                            const SizedBox(height: TenaSpacing.xs),
                            Text(
                              'Solde initial: ${AccountsPage.formatCents(balance.account.initialBalanceCents, account.currency)}',
                              style: TextStyle(
                                fontSize: 11,
                                color: TenaColors.textTertiary,
                              ),
                            ),
                          ],
                        ),
                        IconButton(
                          tooltip: account.isArchived
                              ? 'Restaurer ce compte'
                              : 'Archiver ce compte',
                          icon: Icon(
                            account.isArchived
                                ? Icons.unarchive_outlined
                                : Icons.archive_outlined,
                            size: 20,
                          ),
                          onPressed: () => account.isArchived
                              ? _restoreAccount(account)
                              : _archiveAccount(account),
                        ),
                      ],
                    ),
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  IconData _getIconForType(AccountType type) {
    switch (type) {
      case AccountType.checking:
        return Icons.account_tree_outlined;
      case AccountType.savings:
        return Icons.account_balance_outlined;
      case AccountType.joint:
        return Icons.account_balance_outlined;
      case AccountType.business:
        return Icons.business_outlined;
      case AccountType.cash:
        return Icons.money_off_outlined;
      case AccountType.creditCard:
        return Icons.credit_card_outlined;
      case AccountType.investment:
        return Icons.trending_up_outlined;
      case AccountType.loan:
        return Icons.remove_circle_outlined;
      case AccountType.termDeposit:
        return Icons.hourglass_bottom_outlined;
      case AccountType.payment:
        return Icons.contactless_outlined;
      case AccountType.virtual:
        return Icons.savings_outlined;
    }
  }

  AccountBalance _defaultAccountBalance() {
    return AccountBalance(
      account: Account(
        id: '',
        name: '',
        type: AccountType.checking,
        currency: 'EUR',
        initialBalanceCents: 0,
        notes: '',
        isArchived: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      balanceCents: 0,
      incomeCents: 0,
      expenseCents: 0,
      transferInCents: 0,
      transferOutCents: 0,
      transactionCount: 0,
    );
  }

  /// Aligne le solde sur celui de la banque sans créer de fausse dépense.
  Future<void> _showAdjustDialog(Account account) async {
    final current = await AccountService.getBalance(account.id,
        userId: AppScope.activeUserId);
    if (!mounted || current == null) return;
    var typed = '';
    final target = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Ajuster le solde'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Solde dans KALIX : '
                  '${AccountsPage.formatCents(current.balanceCents, account.currency)}'),
              TextField(
                keyboardType: const TextInputType.numberWithOptions(
                    signed: true, decimal: true),
                decoration: const InputDecoration(labelText: 'Solde réel'),
                onChanged: (v) => typed = v,
              ),
              for (final a in account.adjustments.reversed.take(5))
                Text(
                  'Ajustement du ${DateText.day(a.date)} : '
                  '${AccountsPage.formatCents(a.cents, account.currency)}',
                  style: TextStyle(
                      fontSize: 12, color: TenaColors.textSecondary),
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
            onPressed: () => Navigator.pop(context, _parseCents(typed)),
            child: const Text('Ajuster'),
          ),
        ],
      ),
    );
    if (target == null || target == current.balanceCents) return;
    await AccountService.update(
      account.copyWith(
        adjustments: [
          ...account.adjustments,
          BalanceAdjustment(DateTime.now(), target - current.balanceCents),
        ],
        updatedAt: DateTime.now(),
      ),
      userId: AppScope.activeUserId,
    );
    _refresh();
  }

  /// Affiche la boîte de dialogue d'ajout/édition de compte
  Future<void> _showAddAccountDialog({Account? existing}) async {
    if (existing == null && !PremiumGate.allows(PremiumFeature.unlimitedAccounts)) return;
    final nameController = TextEditingController(text: existing?.name ?? '');
    final notesController = TextEditingController(text: existing?.notes ?? '');
    String currency = existing?.currency ?? 'EUR';
    int initialBalance = existing?.initialBalanceCents ?? 0;
    AccountType type = existing?.type ?? AccountType.checking;
    DateTime? maturity = existing?.maturityDate;
    bool locked = existing?.lockedUntilMaturity ?? false;
    String parentId = existing?.parentId ?? '';
    final coHolderController =
        TextEditingController(text: existing?.coHolder ?? '');
    final overdraftController = TextEditingController(
      text: (existing?.overdraftCents ?? 0) == 0
          ? ''
          : (existing!.overdraftCents / 100).toStringAsFixed(2).replaceAll('.', ','),
    );
    final rateController = TextEditingController(
      text: existing?.interestRateBps == null
          ? ''
          : (existing!.interestRateBps! / 100).toString().replaceAll('.', ','),
    );

    return showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
        title: existing != null
            ? Text('Modifier le compte "${existing.name}"')
            : const Text('Nouveau compte'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              // Type de compte
              DropdownButtonFormField<AccountType>(
                initialValue: type,
                decoration: const InputDecoration(
                  labelText: 'Type de compte',
                  border: OutlineInputBorder(),
                ),
                items: AccountType.values.map((AccountType t) {
                  return DropdownMenuItem<AccountType>(
                    value: t,
                    child: Text(t.label),
                  );
                }).toList(),
                onChanged: (AccountType? newValue) {
                  if (newValue != null) {
                    setDialogState(() => type = newValue);
                  }
                },
              ),
              const SizedBox(height: TenaSpacing.md),

              // Nom du compte
              TextField(
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Nom du compte',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: TenaSpacing.md),

              // Devise
              DropdownButtonFormField<String>(
                initialValue: currency,
                decoration: const InputDecoration(
                  labelText: 'Devise',
                  border: OutlineInputBorder(),
                ),
                items: ['EUR', 'CHF', 'USD'].map((String currencyItem) {
                  return DropdownMenuItem<String>(
                    value: currencyItem,
                    child: Text(currencyItem),
                  );
                }).toList(),
                onChanged: (String? newValue) {
                  if (newValue != null) {
                    setDialogState(() => currency = newValue);
                  }
                },
              ),
              const SizedBox(height: TenaSpacing.md),

              // Solde initial
              ListTile(
                title: const Text('Solde initial'),
                trailing: Text(
                  AccountsPage.formatCents(initialBalance, currency),
                  style: const TextStyle(fontFamily: 'monospace'),
                ),
                onTap: () async {
                  final result = await showDialog<int>(
                    context: context,
                    builder: (context) => _InitialBalanceDialog(initialBalance),
                  );
                  if (result != null) {
                    setDialogState(() => initialBalance = result);
                  }
                },
              ),
              const SizedBox(height: TenaSpacing.md),

              if (type == AccountType.joint) ...[
                TextField(
                  controller: coHolderController,
                  decoration: const InputDecoration(
                    labelText: 'Co-titulaire (facultatif)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: TenaSpacing.md),
              ],
              if (type == AccountType.virtual) ...[
                DropdownButtonFormField<String>(
                  initialValue: _accounts.any((a) =>
                          a.id == parentId && a.type != AccountType.virtual)
                      ? parentId
                      : null,
                  decoration: const InputDecoration(
                    labelText: 'Sur quel compte est l’argent (facultatif)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final a in _accounts)
                      if (a.type != AccountType.virtual &&
                          !a.isDebt &&
                          a.id != existing?.id)
                        DropdownMenuItem(value: a.id, child: Text(a.name)),
                  ],
                  onChanged: (v) => setDialogState(() => parentId = v ?? ''),
                ),
                const SizedBox(height: TenaSpacing.md),
              ],
              if (!type.isDebt &&
                  type != AccountType.termDeposit &&
                  type != AccountType.virtual) ...[
                TextField(
                  controller: overdraftController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Découvert autorisé (facultatif)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: TenaSpacing.md),
              ],
              if (type == AccountType.termDeposit) ...[
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Retraits bloqués avant l’échéance'),
                  subtitle: const Text('KALIX avertit, sans rien bloquer.'),
                  value: locked,
                  onChanged: (v) => setDialogState(() => locked = v),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.event_outlined),
                  title: const Text('Échéance'),
                  subtitle: Text(maturity == null
                      ? 'Non renseignée'
                      : DateText.day(maturity!)),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: maturity ?? DateTime.now(),
                      firstDate: DateTime(2000),
                      lastDate: DateTime(2100),
                    );
                    if (picked != null) setDialogState(() => maturity = picked);
                  },
                ),
                TextField(
                  controller: rateController,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Taux annuel',
                    suffixText: '%',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: TenaSpacing.md),
              ],

              // Notes
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Notes',
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
                maxLines: 2,
              ),
            ],
          ),
        ),
        actions: [
          if (existing != null)
            TextButton(
              onPressed: () async {
                Navigator.pop(context);
                await _showAdjustDialog(existing);
              },
              child: const Text('Ajuster le solde'),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () async {
              final cleanName = nameController.text.trim();
              if (cleanName.isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Le nom du compte est requis.')),
                );
                return;
              }
              final isTerm = type == AccountType.termDeposit;
              final rate = double.tryParse(
                  rateController.text.trim().replaceAll(',', '.'));
              if (isTerm &&
                  rateController.text.trim().isNotEmpty &&
                  (rate == null || rate < 0 || rate > 100)) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Le taux doit être entre 0 et 100 %.')),
                );
                return;
              }
              final overdraftText =
                  overdraftController.text.trim().replaceAll(',', '.');
              final overdraft =
                  overdraftText.isEmpty ? 0.0 : double.tryParse(overdraftText);
              if (overdraft == null || overdraft < 0 || overdraft > 1e9) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Découvert non valide.')),
                );
                return;
              }
              final overdraftCents =
                  type.isDebt || isTerm || type == AccountType.virtual
                  ? 0
                  : (overdraft * 100).round();
              final coHolder = type == AccountType.joint
                  ? coHolderController.text.trim()
                  : '';
              final maturityDate = isTerm ? maturity : null;
              final rateBps =
                  isTerm && rate != null ? (rate * 100).round() : null;
              if (existing != null) {
                await AccountService.update(
                  existing.withTermDetails(maturityDate, rateBps).copyWith(
                    name: cleanName,
                    type: type,
                    currency: currency,
                    initialBalanceCents: initialBalance,
                    notes: notesController.text.trim(),
                    updatedAt: DateTime.now(),
                    coHolder: coHolder,
                    overdraftCents: overdraftCents,
                    lockedUntilMaturity: isTerm && locked,
                    parentId: type == AccountType.virtual ? parentId : '',
                  ),
                  userId: AppScope.activeUserId,
                );
              } else {
                await AccountService.create(
                  name: cleanName,
                  type: type,
                  currency: currency,
                  initialBalanceCents: initialBalance,
                  notes: notesController.text.trim(),
                  maturityDate: maturityDate,
                  interestRateBps: rateBps,
                  coHolder: coHolder,
                  overdraftCents: overdraftCents,
                  lockedUntilMaturity: isTerm && locked,
                  parentId: type == AccountType.virtual ? parentId : '',
                  userId: AppScope.activeUserId,
                );
              }
              if (!context.mounted) return;
              Navigator.pop(context);
              _refresh();
            },
            child: Text(existing != null ? 'Enregistrer' : 'Créer'),
          ),
        ],
        ),
      ),
    );
  }
}

/// Saisie en euros (« 1 250,50 ») vers des centimes, ou `null`.
int? _parseCents(String text) {
  final n = double.tryParse(text
      .replaceAll(RegExp(r'[\s\u00a0\u202f€]'), '')
      .replaceAll(',', '.'));
  return n == null || !n.isFinite || n.abs() > 1e11 ? null : (n * 100).round();
}

/// Boîte de dialogue pour le solde initial
class _InitialBalanceDialog extends StatefulWidget {
  final int initialBalance;

  const _InitialBalanceDialog(this.initialBalance);

  @override
  State<_InitialBalanceDialog> createState() => _InitialBalanceDialogState();
}

class _InitialBalanceDialogState extends State<_InitialBalanceDialog> {
  late int _balance;
  final _controller = TextEditingController();

  @override
  void initState() {
    super.initState();
    _balance = widget.initialBalance;
    _controller.text = widget.initialBalance == 0
        ? ''
        : (widget.initialBalance / 100).toStringAsFixed(2).replaceAll('.', ',');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Solde initial'),
      content: TextField(
        controller: _controller,
        keyboardType: const TextInputType.numberWithOptions(
            signed: true, decimal: true),
        decoration: const InputDecoration(
          hintText: 'Exemple : 1 250,50',
        ),
        onChanged: (value) {
          setState(() {
            if (value.trim().isEmpty) _balance = 0;
            _balance = _parseCents(value) ?? _balance;
          });
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, widget.initialBalance),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _balance),
          child: const Text('OK'),
        ),
      ],
    );
  }
}
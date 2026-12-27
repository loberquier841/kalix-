import '../services/category_learning.dart';
import '../services/privacy_service.dart';
import '../models/date_text.dart';
import '../services/transaction_tools.dart';
import '../services/system_bridge.dart';
import '../ui/user_error.dart';
import '../models/money.dart';
import '../ui/sensitive_clipboard.dart';
import '../ui/confirm_identity.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'import_csv_page.dart';
import 'transaction_documents_page.dart';

import '../models/account.dart';
import '../models/category.dart';
import '../models/transaction.dart';
import '../services/spending_cap_service.dart';
import '../services/account_service.dart';
import '../services/app_scope.dart';
import '../services/csv_file_service.dart';
import '../services/database_service.dart';
import '../services/category_service.dart';
import '../services/recurring_rule_service.dart';
import '../services/transaction_filter_service.dart';
import '../services/transaction_rule_service.dart';
import '../theme/tena_theme.dart';

/// Critère de tri de la liste des transactions. La direction (plus récent
/// d'abord ou non) est gérée séparément par `_newestFirst`, qui s'applique
/// aussi bien aux montants (plus grand d'abord) qu'aux dates ou catégories.
enum TransactionSortField {
  date('Date'),
  amount('Montant'),
  category('Catégorie');

  const TransactionSortField(this.label);
  final String label;
}

class TransactionsPage extends StatefulWidget {
  /// Requête transmise par la recherche globale de la coque applicative.
  final String? initialQuery;

  const TransactionsPage({super.key, this.initialQuery});

  @override
  State<TransactionsPage> createState() => _TransactionsPageState();
}

class _TransactionsPageState extends State<TransactionsPage> {
  final DatabaseService _database = DatabaseService.instance;
  final TextEditingController _searchController = TextEditingController();

  List<Transaction> _transactions = [];
  bool _loading = true;
  String _search = '';
  TransactionType? _filterType;
  bool _newestFirst = true;
  TransactionSortField _sortField = TransactionSortField.date;

  /// Affiche aussi les transactions supprimées (suppression logique).
  bool _showDeleted = false;

  // Filtres avancés.
  DateTime? _startDate;
  DateTime? _endDate;
  double? _minAmount;
  double? _maxAmount;
  List<String> _selectedCategories = [];
  List<String> _selectedAccountIds = [];
  List<String> _selectedTags = [];

  // Données pour les filtres.
  List<Category> _categories = [];
  List<Account> _accounts = [];

  @override
  void initState() {
    super.initState();
    final initialQuery = widget.initialQuery?.trim() ?? '';
    if (initialQuery.isNotEmpty) {
      _searchController.text = initialQuery;
      _search = initialQuery.toLowerCase();
    }
    _searchController.addListener(() {
      setState(() {
        _search = _searchController.text.trim().toLowerCase();
      });
    });
    _loadTransactions();
    _loadFilterData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFilterData() async {
    final cats = await CategoryService.getCategoryObjects(userId: AppScope.activeUserId);
    final accs = await _database.getAccounts(userId: AppScope.activeUserId);
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _accounts = accs;
    });
  }

  Future<void> _loadTransactions() async {
    // Génération idempotente des échéances dues à l'ouverture du module
    // Transactions : aucune occurrence n'est créée en double (IDs déterministes).
    try {
      await RecurringRuleService.instance.generateDue(userId: AppScope.activeUserId);
    } catch (_) {
      // La génération ne doit pas bloquer l'affichage des transactions.
    }
    final transactions = await _database.getTransactions(
      includeDeleted: _showDeleted,
      userId: AppScope.activeUserId,
    );

    if (!mounted) return;

    setState(() {
      _transactions = transactions;
      _loading = false;
    });
  }

  List<Transaction> get _filteredTransactions {
    final result = _filter.apply(_transactions).toList();

    result.sort((a, b) {
      final comparison = switch (_sortField) {
        TransactionSortField.date => a.date.compareTo(b.date),
        TransactionSortField.amount =>
          a.amountCents.abs().compareTo(b.amountCents.abs()),
        TransactionSortField.category => a.category.compareTo(b.category),
      };
      return _newestFirst ? -comparison : comparison;
    });

    return result;
  }

  TransactionFilter get _filter {
    return TransactionFilter(
      search: _search,
      type: _filterType,
      categories: _selectedCategories,
      accountIds: _selectedAccountIds,
      tags: _selectedTags,
      startDate: _startDate,
      endDate: _endDate,
      minAmount: _minAmount,
      maxAmount: _maxAmount,
    );
  }

  int get _advancedFilterCount {
    var count = 0;
    if (_filterType != null) count++;
    if (_startDate != null || _endDate != null) count++;
    if (_minAmount != null || _maxAmount != null) count++;
    if (_selectedCategories.isNotEmpty) count++;
    if (_selectedAccountIds.isNotEmpty) count++;
    if (_selectedTags.isNotEmpty) count++;
    return count;
  }

  void _clearAdvancedFilters() {
    setState(() {
      _filterType = null;
      _startDate = null;
      _endDate = null;
      _minAmount = null;
      _maxAmount = null;
      _selectedCategories = [];
      _selectedTags = [];
      _selectedAccountIds = [];
    });
  }

  Future<void> _openAdvancedFilters() async {
    final result = await showDialog<_AdvancedFilters>(
      context: context,
      builder: (context) => _AdvancedFiltersDialog(
        initialType: _filterType,
        initialStartDate: _startDate,
        initialEndDate: _endDate,
        initialMinAmount: _minAmount,
        initialMaxAmount: _maxAmount,
        initialCategories: _selectedCategories,
        initialAccountIds: _selectedAccountIds,
        initialTags: _selectedTags,
        availableTags: ({
          for (final t in _transactions) ...t.tags,
          ..._selectedTags,
        }.toList()
          ..sort()),
        availableCategories: _categories,
        availableAccounts: _accounts,
      ),
    );

    if (result == null || !mounted) return;

    setState(() {
      _filterType = result.type;
      _startDate = result.startDate;
      _endDate = result.endDate;
      _minAmount = result.minAmount;
      _maxAmount = result.maxAmount;
      _selectedCategories = result.categories;
      _selectedAccountIds = result.accountIds;
      _selectedTags = result.tags;
    });
  }

  double get _income {
    return _filteredTransactions
        .where((t) => t.type == TransactionType.income)
        .fold(0, (sum, t) => sum + t.amount);
  }

  double get _expenses {
    return _filteredTransactions
        .where((t) => t.type == TransactionType.expense)
        .fold(0, (sum, t) => sum + t.amount);
  }

  double get _balance => _income - _expenses;

  String _money(double value) => tenaMoney(value);

  String _typeLabel(TransactionType type) {
    return switch (type) {
      TransactionType.income => 'Revenus',
      TransactionType.expense => 'Dépenses',
      TransactionType.transfer => 'Transferts',
      TransactionType.refund => 'Remboursements',
    };
  }

  String _shortDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  String _periodLabel() {
    if (_startDate != null && _endDate != null) {
      return '${_shortDate(_startDate!)} – ${_shortDate(_endDate!)}';
    }
    if (_startDate != null) return 'depuis le ${_shortDate(_startDate!)}';
    return 'jusqu’au ${_shortDate(_endDate!)}';
  }

  String _amountRangeLabel() {
    if (_minAmount != null && _maxAmount != null) {
      return '${_money(_minAmount!)} – ${_money(_maxAmount!)}';
    }
    if (_minAmount != null) return '≥ ${_money(_minAmount!)}';
    return '≤ ${_money(_maxAmount!)}';
  }

  Future<void> _showExportImportMenu() async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.download),
              title: const Text('Exporter CSV'),
              subtitle: const Text(
                'Enregistrer toutes les transactions dans un fichier CSV',
              ),
              onTap: () {
                Navigator.pop(context, 'export');
              },
            ),
            ListTile(
              leading: const Icon(Icons.upload),
              title: const Text('Importer CSV'),
              subtitle: const Text('Importer des transactions depuis un fichier CSV'),
              onTap: () {
                Navigator.pop(context, 'import');
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (choice == 'export') {
      await _exportCsv();
    } else if (choice == 'import') {
      await _navigateToImport();
    }
  }

  Future<void> _exportCsv() async {
    if (!await confirmIdentity(context, 'Confirmer l’export')) return;
    try {
      final csvData = await _database.exportTransactionsToCsv(
        includeDeleted: _showDeleted,
        userId: AppScope.activeUserId,
      );
      if (!mounted) return;

      final suggestedName = CsvFileService.suggestedFileName(DateTime.now());

      // Sur téléphone : menu de partage (enregistrer, envoyer).
      if (await SystemBridge.shareText(suggestedName, csvData)) return;
      if (!mounted) return;

      // Sur ordinateur, l'export écrit un vrai fichier choisi par la personne.
      try {
        final path = await CsvFileService.saveCsvText(
          content: csvData,
          suggestedName: suggestedName,
        );

        if (!mounted) return;

        if (path == null) {
          // Annulation explicite : ne pas copier silencieusement ailleurs.
          return;
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('CSV enregistré : $path'),
            duration: const Duration(seconds: 5),
            action: SnackBarAction(
              label: 'OK',
              onPressed: () {},
            ),
          ),
        );
        return;
      } catch (_) {
        // Plateforme sans dialogue d'enregistrement (certaines versions
        // mobiles) : le presse-papiers reste un repli utilisable, annoncé
        // comme tel à la personne.
      }

      await copySensitive(csvData);
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Fichier non enregistrable sur cette plateforme. '
            'CSV (${csvData.length} caractères) copié dans le presse-papiers (vidé dans 45 s).',
          ),
          duration: const Duration(seconds: 5),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Erreur export : ${userError(e)}')),
      );
    }
  }

  Future<void> _navigateToImport() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ImportCsvPage()),
    );
    if (result == true) {
      await _loadTransactions();
    }
  }

  Future<void> _addTransaction() async {
    var result = await showDialog<Transaction>(
      context: context,
      builder: (context) => const _TransactionDialog(),
    );

    // Plafond bloquant : le formulaire revient rempli, pour corriger.
    while (result != null) {
      final blocked =
          await SpendingCapService.check(result, userId: AppScope.activeUserId);
      if (!mounted) return;
      if (blocked == null) break;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(blocked)));
      final draft = result;
      result = await showDialog<Transaction>(
        context: context,
        builder: (context) => _TransactionDialog(draft: draft),
      );
    }

    if (result == null) return;

    await _database.insertTransaction(result, userId: AppScope.activeUserId);
    await _loadTransactions();
    await _loadFilterData();
  }

  Future<void> _onMenuAction(String value, Transaction transaction) async {
    switch (value) {
      case 'docs':
        await Navigator.push(
          context,
          MaterialPageRoute(
              builder: (_) =>
                  TransactionDocumentsPage(transaction: transaction)),
        );
      case 'edit':
        await _editTransaction(transaction);
      case 'delete':
        await _deleteTransaction(transaction);
      case 'restore':
        _restoreTransaction(transaction);
      case 'purge':
        _confirmPurge(transaction);
      case 'refund':
        _refundTransaction(transaction);
      case 'duplicate':
        _duplicateTransaction(transaction);
      case 'history':
        await _showHistory(transaction);
      case 'split':
        await _split(transaction);
      case 'merge':
        await _merge(transaction);
    }
  }

  Future<void> _showRowMenu(Offset position, Transaction transaction) async {
    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final value = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
          position & Size.zero, Offset.zero & overlay.size),
      items: _menuItems(transaction),
    );
    if (value != null && mounted) await _onMenuAction(value, transaction);
  }

  Future<void> _editTransaction(Transaction transaction) async {
    final result = await showDialog<Transaction>(
      context: context,
      builder: (context) => _TransactionDialog(transaction: transaction),
    );

    if (result == null) return;

    final expenseId = result.refundOf;
    if (expenseId != null && result.type == TransactionType.refund) {
      final all = await _database.getTransactions(userId: AppScope.activeUserId);
      final expense = all.where((t) => t.id == expenseId).firstOrNull;
      if (expense != null &&
          result.amountCents.abs() +
                  await _refundedCents(expenseId, except: result.id) >
              expense.amountCents.abs()) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Le total remboursé dépasserait la dépense. Modification annulée.')),
        );
        return;
      }
    }

    final blocked =
        await SpendingCapService.check(result, userId: AppScope.activeUserId);
    if (blocked != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(blocked)));
      return;
    }

    await _database.updateTransaction(result, userId: AppScope.activeUserId);
    if (result.category != transaction.category) {
      await learnFromCorrection(result, userId: AppScope.activeUserId);
    }
    await _learnCategoryCorrection(original: transaction, corrected: result);
    await _loadTransactions();
    await _loadFilterData();
  }

  /// Apprentissage local (KALIX-F06801–06850) : quand l'utilisateur corrige
  /// manuellement la catégorie d'une transaction, une règle est mémorisée
  /// pour que les prochaines opérations similaires soient catégorisées
  /// automatiquement. Aucune donnée ne quitte l'appareil.
  Future<void> _learnCategoryCorrection({
    required Transaction original,
    required Transaction corrected,
  }) async {
    if (corrected.category.isEmpty) return;
    if (corrected.category == original.category) return;
    if (corrected.description.trim().isEmpty) return;

    final rule = TransactionRuleService.learnFromCorrection(corrected, corrected.category);
    if (rule.keywords.isEmpty || rule.keywords.every((k) => k.trim().isEmpty)) return;

    await _database.insertCategoryRule(rule, userId: AppScope.activeUserId);
  }

  Future<void> _deleteTransaction(Transaction transaction) async {
    if (transaction.isDeleted) {
      await _confirmPurge(transaction);
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Supprimer la transaction ?'),
          content: Text(
            '« '
            '${transaction.description.isEmpty ? transaction.category : transaction.description}'
            ' » sera déplacée dans les transactions supprimées. Tu pourras la '
            'restaurer à tout moment : aucune donnée n’est perdue.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await _database.deleteTransaction(transaction.id, userId: AppScope.activeUserId);
    await _loadTransactions();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Transaction supprimée.'),
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(
          label: 'Annuler',
          onPressed: () {
            if (mounted) _restoreTransaction(transaction);
          },
        ),
      ),
    );
  }

  Future<void> _restoreTransaction(Transaction transaction) async {
    await _database.restoreTransaction(transaction.id, userId: AppScope.activeUserId);
    await _loadTransactions();

    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transaction restaurée.')),
    );
  }

  /// Suppression définitive : elle est réservée à l'effacement explicite
  /// demandé par l'utilisateur et n'est jamais proposée par défaut.
  Future<void> _confirmPurge(Transaction transaction) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Supprimer définitivement ?'),
          content: const Text(
            'Cette transaction sera effacée de la base. Cette action est '
            'irréversible.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Supprimer définitivement'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await _database.purgeTransaction(transaction.id, userId: AppScope.activeUserId);
    await _loadTransactions();
  }

  /// Actions proposées pour une transaction, qui dépendent de son état :
  /// une transaction supprimée peut être restaurée ou effacée, plus jamais
  /// modifiée.
  List<PopupMenuEntry<String>> _menuItems(Transaction transaction) {
    if (transaction.isDeleted) {
      return const [
        PopupMenuItem(
          value: 'restore',
          child: ListTile(
            leading: Icon(Icons.restore),
            title: Text('Restaurer'),
          ),
        ),
        PopupMenuItem(
          value: 'purge',
          child: ListTile(
            leading: Icon(Icons.delete_forever),
            title: Text('Supprimer définitivement'),
          ),
        ),
      ];
    }

    return [
      const PopupMenuItem(
        value: 'docs',
        child: ListTile(
          leading: Icon(Icons.attach_file),
          title: Text('Justificatifs'),
        ),
      ),
      const PopupMenuItem(
        value: 'edit',
        child: ListTile(
          leading: Icon(Icons.edit),
          title: Text('Modifier'),
        ),
      ),
      if (transaction.type == TransactionType.expense)
        const PopupMenuItem(
          value: 'refund',
          child: ListTile(
            leading: Icon(Icons.replay),
            title: Text('Rembourser'),
          ),
        ),
      const PopupMenuItem(
        value: 'history',
        child: ListTile(
          leading: Icon(Icons.history),
          title: Text('Historique'),
        ),
      ),
      if (transaction.type != TransactionType.transfer &&
          transaction.amountCents.abs() > 1)
        const PopupMenuItem(
          value: 'split',
          child: ListTile(
            leading: Icon(Icons.call_split),
            title: Text('Séparer en deux'),
          ),
        ),
      if (probableDuplicates(transaction, _transactions).isNotEmpty)
        const PopupMenuItem(
          value: 'merge',
          child: ListTile(
            leading: Icon(Icons.merge),
            title: Text('Fusionner un doublon'),
          ),
        ),
      const PopupMenuItem(
        value: 'duplicate',
        child: ListTile(
          leading: Icon(Icons.copy_outlined),
          title: Text('Dupliquer'),
        ),
      ),
      const PopupMenuItem(
        value: 'delete',
        child: ListTile(
          leading: Icon(Icons.delete_outline),
          title: Text('Supprimer'),
        ),
      ),
    ];
  }

  /// Ouvre un remboursement prérempli depuis [expense] : même compte, même
  /// catégorie, montant entier modifiable à la baisse pour un remboursement
  /// partiel. Rien n'est enregistré tant que l'utilisateur ne valide pas.
  Future<void> _refundTransaction(Transaction expense) async {
    final label =
        expense.description.isEmpty ? expense.category : expense.description;
    final remaining = expense.amountCents.abs() -
        await _refundedCents(expense.id);
    if (!mounted) return;
    if (remaining <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Cette dépense est déjà entièrement remboursée.')),
      );
      return;
    }
    final result = await showDialog<Transaction>(
      context: context,
      builder: (context) => _TransactionDialog(
        draft: Transaction(
          id: '',
          refundOf: expense.id,
          amountCents: remaining,
          category: expense.category,
          description: 'Remboursement : $label',
          date: DateTime.now(),
          type: TransactionType.refund,
          accountId: expense.accountId,
          tags: expense.tags,
        ),
      ),
    );
    if (result == null) return;

    await _database.insertTransaction(result, userId: AppScope.activeUserId);
    await _loadTransactions();
  }

  Future<int> _refundedCents(String expenseId, {String? except}) async {
    final all = await _database.getTransactions(userId: AppScope.activeUserId);
    return all
        .where((t) =>
            t.type == TransactionType.refund &&
            t.refundOf == expenseId &&
            t.id != except)
        .fold<int>(0, (sum, t) => sum + t.amountCents.abs());
  }

  Future<void> _showHistory(Transaction transaction) async {
    final lines = await _database.getTransactionHistory(transaction.id,
        userId: AppScope.activeUserId);
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Historique des modifications'),
        contentPadding: const EdgeInsets.all(20),
        children: [
          if (lines.isEmpty) const Text('Aucune modification.'),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(
                  '${DateText.day(line.at.toLocal())}\n${PrivacyService.mask(line.changes)}'),
            ),
        ],
      ),
    );
  }

  /// Répartit une opération en deux, par exemple entre deux catégories.
  Future<void> _split(Transaction source) async {
    var amount = '';
    var category = source.category;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Séparer en deux'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Total : ${_money(source.amountCents.abs() / 100)}'),
            TextField(
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  labelText: 'Montant de la seconde partie'),
              onChanged: (v) => amount = v,
            ),
            TextFormField(
              initialValue: category,
              decoration: const InputDecoration(
                  labelText: 'Catégorie de la seconde partie'),
              onChanged: (v) => category = v,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Séparer'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final parts = splitTransaction(
      source,
      partCents: Money.tryParseToCents(amount) ?? 0,
      partCategory:
          category.trim().isEmpty ? source.category : category.trim(),
      newId: DateTime.now().microsecondsSinceEpoch.toString(),
    );
    if (parts == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Le montant doit être inférieur au total.')));
      return;
    }
    await _database.insertTransaction(parts.$2,
        userId: AppScope.activeUserId);
    await _database.updateTransaction(parts.$1,
        userId: AppScope.activeUserId);
    await _loadTransactions();
  }

  /// Garde [kept] et met le doublon choisi à la corbeille (restaurable).
  Future<void> _merge(Transaction kept) async {
    final candidates = probableDuplicates(kept, _transactions);
    final other = await showDialog<Transaction>(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Quelle ligne est le doublon ?'),
        children: [
          for (final t in candidates)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(context, t),
              child: Text(
                  '${t.description.isEmpty ? t.category : t.description} • ${_date(t)}'),
            ),
        ],
      ),
    );
    if (other == null) return;
    await _database.updateTransaction(mergedTransaction(kept, other),
        userId: AppScope.activeUserId);
    await _database.deleteTransaction(other.id,
        userId: AppScope.activeUserId);
    await _loadTransactions();
  }

  /// Crée une copie indépendante de [transaction], datée d'aujourd'hui.
  ///
  /// Un nouvel identifiant est généré : la copie n'a aucun lien avec
  /// l'original (modifier ou supprimer l'une n'affecte jamais l'autre).
  Future<void> _duplicateTransaction(Transaction transaction) async {
    final copy = Transaction(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      amountCents: transaction.amountCents,
      category: transaction.category,
      description: transaction.description,
      date: DateTime.now(),
      type: transaction.type,
      accountId: transaction.accountId,
      transferAccountId: transaction.transferAccountId,
      notes: transaction.notes,
      tags: transaction.tags,
    );
    final blocked =
        await SpendingCapService.check(copy, userId: AppScope.activeUserId);
    if (blocked != null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(blocked)));
      return;
    }
    await _database.insertTransaction(copy, userId: AppScope.activeUserId);
    await _loadTransactions();

    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Transaction dupliquée.')),
    );
  }

  /// Ligne secondaire de la liste : catégorie, date, note et état.
  String _subtitle(Transaction transaction) {
    var base = '${transaction.category} • ${_date(transaction)}';
    final left = remainingAfterRefunds(transaction, _transactions);
    if (left != null) {
      base += left <= 0 ? ' • remboursée' : ' • reste ${_money(left / 100)}';
    }

    if (transaction.isDeleted) return '$base • supprimée';

    if (transaction.notes.isNotEmpty) return '$base • ${transaction.notes}';

    return base;
  }

  String _date(Transaction transaction) {
    final date = transaction.date;

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  static bool _isNarrow(BuildContext context) =>
      MediaQuery.sizeOf(context).width < 720;

  Widget _summaryRow(BuildContext context, List<Widget> cards) {
    if (!_isNarrow(context)) {
      return Wrap(spacing: 12, runSpacing: 12, children: cards);
    }
    // Empilées, les trois cartes ne laissaient plus de place à la liste.
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: cards),
    );
  }

  /// [children] : le champ de recherche, puis les boutons de filtre et de tri.
  Widget _toolbar(BuildContext context, List<Widget> children) {
    final search = children.first;
    final actions = children.skip(1).toList();
    if (_isNarrow(context)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          search,
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: search),
        for (final action in actions) ...[const SizedBox(width: 8), action],
      ],
    );
  }

  /// Texte très agrandi : l'en-tête ne tient plus au-dessus de la liste,
  /// toute la page défile alors d'un bloc.
  Widget _listArea(bool large, Widget child) =>
      large ? child : Expanded(child: child);

  Widget _pageScroll(bool large, Widget child) =>
      large ? SingleChildScrollView(child: child) : child;

  @override
  Widget build(BuildContext context) {
    final visibleTransactions = _filteredTransactions;
    final large = MediaQuery.textScalerOf(context).scale(14) > 19;

    return Scaffold(
      // À gauche : le bouton « Ajouter » de l'application occupe la droite.
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showExportImportMenu,
        icon: const Icon(Icons.import_export),
        label: const Text('Export / Import'),
        tooltip: 'Exporter ou importer des transactions (CSV)',
      ),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: _pageScroll(large, Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Transactions',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text('Gère tes revenus et tes dépenses.'),
                    ],
                  ),
                ),
                FilledButton.icon(
                  onPressed: _addTransaction,
                  icon: const Icon(Icons.add),
                  label: const Text('Ajouter'),
                ),
              ],
            ),

            const SizedBox(height: 20),

            _summaryRow(context, [
                _SummaryCard(
                  title: 'Revenus',
                  value: _money(_income),
                  icon: Icons.arrow_downward,
                ),
                _SummaryCard(
                  title: 'Dépenses',
                  value: _money(_expenses),
                  icon: Icons.arrow_upward,
                ),
                _SummaryCard(
                  title: 'Solde',
                  value: _money(_balance),
                  icon: Icons.account_balance_wallet_outlined,
                ),
            ]),

            const SizedBox(height: 20),

            _toolbar(context, [
                TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Rechercher une transaction...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _search.isNotEmpty
                          ? IconButton(
                              onPressed: _searchController.clear,
                              icon: const Icon(Icons.clear),
                            )
                          : null,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                Badge(
                  isLabelVisible: _advancedFilterCount > 0,
                  label: Text('$_advancedFilterCount'),
                  child: OutlinedButton.icon(
                    onPressed: _openAdvancedFilters,
                    icon: const Icon(Icons.tune),
                    label: const Text('Filtres'),
                  ),
                ),
                FilterChip(
                  label: const Text('Supprimées'),
                  avatar: const Icon(Icons.restore, size: 18),
                  selected: _showDeleted,
                  onSelected: (selected) {
                    setState(() {
                      _showDeleted = selected;
                    });

                    _loadTransactions();
                  },
                ),
                PopupMenuButton<TransactionSortField>(
                  tooltip: 'Trier par',
                  initialValue: _sortField,
                  onSelected: (field) => setState(() => _sortField = field),
                  itemBuilder: (context) => TransactionSortField.values
                      .map((field) => PopupMenuItem(
                            value: field,
                            child: Text(field.label),
                          ))
                      .toList(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.sort),
                        const SizedBox(width: 4),
                        Text(_sortField.label),
                      ],
                    ),
                  ),
                ),
                IconButton(
                  tooltip: _newestFirst
                      ? 'Plus anciennes d’abord'
                      : 'Plus récentes d’abord',
                  onPressed: () {
                    setState(() {
                      _newestFirst = !_newestFirst;
                    });
                  },
                  icon: Icon(
                    _newestFirst ? Icons.arrow_downward : Icons.arrow_upward,
                  ),
                ),
            ]),

            if (_advancedFilterCount > 0) ...[
              const SizedBox(height: TenaSpacing.md),
              Wrap(
                spacing: TenaSpacing.sm,
                runSpacing: TenaSpacing.sm,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (_filterType != null)
                    InputChip(
                      avatar: const Icon(Icons.swap_vert, size: 18),
                      label: Text(_typeLabel(_filterType!)),
                      onDeleted: () => setState(() => _filterType = null),
                    ),
                  if (_selectedCategories.isNotEmpty)
                    InputChip(
                      avatar: const Icon(Icons.category, size: 18),
                      label: Text('Catégories : ${_selectedCategories.length}'),
                      onDeleted: () => setState(() => _selectedCategories = []),
                    ),
                  if (_selectedTags.isNotEmpty)
                    InputChip(
                      label: Text('Étiquettes : ${_selectedTags.join(', ')}'),
                      onDeleted: () => setState(() => _selectedTags = []),
                    ),
                  if (_selectedAccountIds.isNotEmpty)
                    InputChip(
                      avatar: const Icon(Icons.account_balance, size: 18),
                      label: Text('Comptes : ${_selectedAccountIds.length}'),
                      onDeleted: () => setState(() => _selectedAccountIds = []),
                    ),
                  if (_startDate != null || _endDate != null)
                    InputChip(
                      avatar: const Icon(Icons.date_range, size: 18),
                      label: Text(
                        'Période : ${_periodLabel()}',
                      ),
                      onDeleted: () => setState(() {
                        _startDate = null;
                        _endDate = null;
                      }),
                    ),
                  if (_minAmount != null || _maxAmount != null)
                    InputChip(
                      avatar: const Icon(Icons.payments_outlined, size: 18),
                      label: Text('Montant : ${_amountRangeLabel()}'),
                      onDeleted: () => setState(() {
                        _minAmount = null;
                        _maxAmount = null;
                      }),
                    ),
                  TextButton.icon(
                    onPressed: _clearAdvancedFilters,
                    icon: const Icon(Icons.filter_alt_off, size: 18),
                    label: const Text('Tout effacer'),
                  ),
                ],
              ),
            ],

            const SizedBox(height: 16),

            _listArea(
              large,
              _loading
                  ? const Center(child: CircularProgressIndicator())
                  : visibleTransactions.isEmpty
                  ? Center(
                      child: Text(
                        _transactions.isEmpty
                            ? 'Aucune transaction pour le moment.'
                            : 'Aucune transaction ne correspond aux filtres.',
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: large,
                      physics: large
                          ? const NeverScrollableScrollPhysics()
                          : null,
                      itemCount: visibleTransactions.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final transaction = visibleTransactions[index];

                        final isIncome = transaction.type ==
                                TransactionType.income ||
                            transaction.type == TransactionType.refund;

                        // Trié par date : un titre ouvre chaque journée.
                        final newDay =
                            _sortField == TransactionSortField.date &&
                                (index == 0 ||
                                    DateText.day(visibleTransactions[index - 1]
                                            .date) !=
                                        DateText.day(transaction.date));

                        final row = GestureDetector(
                          // Clic droit : le même menu que les trois points.
                          onSecondaryTapUp: (details) => _showRowMenu(
                              details.globalPosition, transaction),
                          child: Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              child: Icon(
                                isIncome
                                    ? Icons.arrow_downward
                                    : Icons.arrow_upward,
                              ),
                            ),
                            title: Text(
                              transaction.description.isEmpty
                                  ? transaction.category
                                  : transaction.description,
                            ),
                            subtitle: Text(
                              _subtitle(transaction),
                              style: TextStyle(
                                fontStyle: transaction.isDeleted
                                    ? FontStyle.italic
                                    : FontStyle.normal,
                                color: transaction.isDeleted
                                    ? Theme.of(context)
                                          .colorScheme
                                          .outline
                                    : null,
                              ),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  '${isIncome ? '+' : '-'}'
                                  '${_money(transaction.amount)}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isIncome
                                        ? Colors.greenAccent
                                        : Colors.redAccent,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                PopupMenuButton<String>(
                                  onSelected: (value) =>
                                      _onMenuAction(value, transaction),
                                  itemBuilder: (context) =>
                                      _menuItems(transaction),
                                ),
                              ],
                            ),
                          ),
                        ),
                        );
                        if (!newDay) return row;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
                              child: Text(
                                DateText.day(transaction.date),
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700),
                              ),
                            ),
                            row,
                          ],
                        );
                      },
                    ),
            ),
          ],
        )),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 210,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(title, style: TextStyle(color: Colors.grey.shade400)),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TransactionDialog extends StatefulWidget {
  final Transaction? transaction;

  /// Valeurs de départ d'une nouvelle transaction (remboursement d'une
  /// dépense). Son montant est aussi le maximum accepté.
  final Transaction? draft;

  const _TransactionDialog({this.transaction, this.draft});

  @override
  State<_TransactionDialog> createState() => _TransactionDialogState();
}

class _TransactionDialogState extends State<_TransactionDialog> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _amountController;
  late final TextEditingController _descriptionController;
  late final TextEditingController _notesController;
  late final TextEditingController _tagsController;

  late TransactionType _type;
  late DateTime _date;

  List<Category> _categories = [];
  Category? _selectedCategory;

  List<Account> _accounts = [];
  String? _selectedAccountId;
  String? _transferAccountId;
  bool _isReconciled = false;

  bool get _editing => widget.transaction != null;

  @override
  void initState() {
    super.initState();

    final transaction = widget.transaction ?? widget.draft;

    _amountController = TextEditingController(
      text: transaction?.amount.toString().replaceAll('.', ',') ?? '',
    );

    _selectedCategory = transaction?.category != null
        ? Category(id: '', name: transaction!.category, userId: 'primary', createdAt: DateTime.now(), updatedAt: DateTime.now())
        : null;

    _descriptionController = TextEditingController(
      text: transaction?.description ?? '',
    );

    _notesController = TextEditingController(text: transaction?.notes ?? '');
    _tagsController =
        TextEditingController(text: transaction?.tags.join(', ') ?? '');

    _type = transaction?.type ?? TransactionType.expense;
    _date = transaction?.date ?? DateTime.now();
    _isReconciled = transaction?.isReconciled ?? false;

    _loadCategories();
    _loadAccounts();
  }

  Future<void> _loadCategories() async {
    final cats = await CategoryService.getCategoryObjects(userId: AppScope.activeUserId);

    if (!mounted) return;

    setState(() {
      _categories = cats;

      final selected = _selectedCategory;
      if (selected != null) {
        // La catégorie d'une transaction existante arrive par son nom : on
        // reprend l'objet chargé, qui porte le vrai id et les règles
        // (plafond, note obligatoire).
        final loaded =
            _categories.where((c) => c.name == selected.name).firstOrNull;
        if (loaded == null) {
          _categories = [selected, ..._categories];
        } else {
          _selectedCategory = loaded;
        }
      }

      if (_selectedCategory == null && _categories.isNotEmpty) {
        _selectedCategory = _categories.first;
      }
    });
  }

  Future<void> _loadAccounts() async {
    final initial = widget.transaction ?? widget.draft;
    final all = await AccountService.getAccounts(includeArchived: true);
    if (!mounted) return;
    setState(() {
      // Les comptes archivés ne sont proposés que s'ils sont déjà celui de la
      // transaction : sinon la liste ne contiendrait pas sa propre valeur.
      _accounts = [
        for (final account in all)
          if (!account.isArchived ||
              account.id == initial?.accountId ||
              account.id == initial?.transferAccountId)
            account,
      ];
      _selectedAccountId = initial?.accountId ?? 'default';
      _transferAccountId = initial?.transferAccountId;
    });
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    _notesController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      _date = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _date.hour,
        _date.minute,
      );
    });
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;

    final amount = double.parse(_amountController.text.replaceAll(',', '.'));
    final notes = _notesController.text.trim();

    // Les règles de validation d'une catégorie (montant min/max, note
    // obligatoire, types autorisés) n'étaient appliquées que dans la feuille
    // de saisie rapide : ce dialogue (seul chemin pour modifier une
    // transaction existante) les ignorait entièrement, rendant les règles
    // contournables selon l'écran utilisé.
    final validationError = _selectedCategory?.validationRules
        ?.validateTransaction(
          amountCents: (amount * 100).round(),
          type: _type,
          notes: notes,
        );
    if (validationError != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(validationError)));
      return;
    }

    final transaction = Transaction(
      id:
          widget.transaction?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      amountCents: (amount * 100).round(),
      category: _selectedCategory?.name ?? '',
      description: _descriptionController.text.trim(),
      date: _date,
      type: _type,
      accountId: _selectedAccountId ?? 'default',
      transferAccountId:
          _type == TransactionType.transfer ? _transferAccountId : null,
      isReconciled: _isReconciled,
      notes: notes,
      tags: _tagsController.text
          .split(',')
          .map((tag) => tag.trim())
          .where((tag) => tag.isNotEmpty)
          .toSet()
          .toList(),
      // Une transaction supprimée puis restaurée conserve son état d'origine :
      // sans cela, la ré-enregistrement la ferait repasser pour supprimée.
      isDeleted: widget.transaction?.isDeleted ?? false,
      refundOf: _type == TransactionType.refund
          ? (widget.transaction ?? widget.draft)?.refundOf
          : null,
    );

    Navigator.pop(context, transaction);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        _editing ? 'Modifier la transaction' : 'Nouvelle transaction',
      ),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SegmentedButton<TransactionType>(
                segments: const [
                  ButtonSegment(
                    value: TransactionType.expense,
                    label: Text('Dépense'),
                    icon: Icon(Icons.arrow_upward),
                  ),
                  ButtonSegment(
                    value: TransactionType.income,
                    label: Text('Revenu'),
                    icon: Icon(Icons.arrow_downward),
                  ),
                  ButtonSegment(
                    value: TransactionType.transfer,
                    label: Text('Transfert'),
                    icon: Icon(Icons.swap_horiz),
                  ),
                  ButtonSegment(
                    value: TransactionType.refund,
                    label: Text('Remboursement'),
                    icon: Icon(Icons.replay),
                  ),
                ],
                selected: {_type},
                onSelectionChanged: (selection) {
                  setState(() {
                    _type = selection.first;
                  });
                },
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _amountController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: 'Montant',
                  suffixText: '${Money.symbol}',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final amount = double.tryParse(
                    value?.replaceAll(',', '.') ?? '',
                  );

                  if (amount == null || amount <= 0) {
                    return 'Entre un montant valide.';
                  }

                  final draft = widget.draft;
                  if (draft != null &&
                      _type == TransactionType.refund &&
                      (amount * 100).round() > draft.amountCents) {
                    return 'Le remboursement ne peut pas dépasser la dépense.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 12),

              DropdownButtonFormField<Category>(
                isExpanded: true,
                initialValue: _selectedCategory,
                decoration: const InputDecoration(
                  labelText: 'Catégorie',
                  border: OutlineInputBorder(),
                ),
                items: _categories
                    .map(
                      (category) => DropdownMenuItem<Category>(
                        value: category,
                        child: Row(
                          children: [
                            Icon(category.icon, color: category.colorValue, size: 20),
                            const SizedBox(width: 8),
                            Flexible(
                              child: Text(category.name,
                                  overflow: TextOverflow.ellipsis),
                            ),
                          ],
                        ),
                      ),
                    )
                    .toList(),
                onChanged: (value) {
                  setState(() {
                    _selectedCategory = value;
                  });
                },
                validator: (value) {
                  if (value == null || value.name.trim().isEmpty) {
                    return 'Choisis une catégorie.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 12),

              // Sélection du compte
              DropdownButtonFormField<String>(
                isExpanded: true,
                value: _selectedAccountId,
                decoration: const InputDecoration(
                  labelText: 'Compte',
                  border: OutlineInputBorder(),
                ),
                items: _accounts.map((Account account) {
                  return DropdownMenuItem<String>(
                    value: account.id,
                    child: Text(account.name, overflow: TextOverflow.ellipsis),
                  );
                }).toList(),
                onChanged: (String? value) {
                  setState(() => _selectedAccountId = value);
                },
                validator: (value) {
                  if (value == null || value.isEmpty) {
                    return 'Sélectionne un compte.';
                  }
                  return null;
                },
              ),

              const SizedBox(height: 12),

              // Compte destinataire (pour les transferts)
              if (_type == TransactionType.transfer) ...[
                DropdownButtonFormField<String>(
                  isExpanded: true,
                  value: _transferAccountId,
                  decoration: const InputDecoration(
                    labelText: 'Compte destinataire',
                    border: OutlineInputBorder(),
                  ),
                  items: _accounts.map((Account account) {
                    return DropdownMenuItem<String>(
                      value: account.id,
                      child: Text(account.name, overflow: TextOverflow.ellipsis),
                    );
                  }).toList(),
                  onChanged: (String? value) {
                    setState(() => _transferAccountId = value);
                  },
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Sélectionne un compte destinataire.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
              ],

              // Rapprochement
              ListTile(
                title: const Text('Rapprochement'),
                leading: const Icon(Icons.check_circle_outline),
                trailing: Checkbox(
                  value: _isReconciled,
                  onChanged: (bool? value) {
                    setState(() {
                      _isReconciled = value ?? false;
                    });
                  },
                ),
                subtitle: const Text('La ligne a été vérifiée avec le relevé réel.'),
              ),

              const SizedBox(height: 12),

              TextFormField(
                controller: _descriptionController,
                decoration: const InputDecoration(
                  labelText: 'Description',
                  hintText: 'Optionnel',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 12),

              TextFormField(
                controller: _notesController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Note',
                  hintText: 'Facture, référence, commentaire...',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 12),

              TextFormField(
                controller: _tagsController,
                decoration: const InputDecoration(
                  labelText: 'Étiquettes',
                  hintText: 'vacances, pro (séparées par des virgules)',
                  helperText:
                      '« remboursement attendu » : tu es prévenu s’il n’arrive pas',
                  helperMaxLines: 2,
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 12),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.calendar_today),
                title: const Text('Date'),
                subtitle: Text(
                  '${_date.day.toString().padLeft(2, '0')}/'
                  '${_date.month.toString().padLeft(2, '0')}/'
                  '${_date.year}',
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: _chooseDate,
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => _save(),
          child: Text(_editing ? 'Enregistrer' : 'Ajouter'),
        ),
      ],
    );
  }
}

/// Critères renvoyés par la boîte de dialogue des filtres avancés.
class _AdvancedFilters {
  final TransactionType? type;
  final DateTime? startDate;
  final DateTime? endDate;
  final double? minAmount;
  final double? maxAmount;
  final List<String> categories;
  final List<String> accountIds;
  final List<String> tags;

  const _AdvancedFilters({
    this.type,
    this.startDate,
    this.endDate,
    this.minAmount,
    this.maxAmount,
    this.categories = const [],
    this.accountIds = const [],
    this.tags = const [],
  });
}

class _AdvancedFiltersDialog extends StatefulWidget {
  final TransactionType? initialType;
  final DateTime? initialStartDate;
  final DateTime? initialEndDate;
  final double? initialMinAmount;
  final double? initialMaxAmount;
  final List<String> initialCategories;
  final List<String> initialAccountIds;
  final List<String> initialTags;
  final List<String> availableTags;
  final List<Category> availableCategories;
  final List<Account> availableAccounts;

  const _AdvancedFiltersDialog({
    required this.initialType,
    required this.initialStartDate,
    required this.initialEndDate,
    required this.initialMinAmount,
    required this.initialMaxAmount,
    required this.initialCategories,
    required this.initialAccountIds,
    required this.initialTags,
    required this.availableTags,
    required this.availableCategories,
    required this.availableAccounts,
  });

  @override
  State<_AdvancedFiltersDialog> createState() =>
      _AdvancedFiltersDialogState();
}

class _AdvancedFiltersDialogState extends State<_AdvancedFiltersDialog> {
  final _formKey = GlobalKey<FormState>();

  late TransactionType? _type;
  late DateTime? _startDate;
  late DateTime? _endDate;
  late final TextEditingController _minController;
  late final TextEditingController _maxController;
  late List<String> _selectedCategories;
  late List<String> _selectedAccountIds;
  late List<String> _selectedTags;

  @override
  void initState() {
    super.initState();

    _type = widget.initialType;
    _selectedTags = List.from(widget.initialTags);
    _startDate = widget.initialStartDate;
    _endDate = widget.initialEndDate;
    _selectedCategories = List.from(widget.initialCategories);
    _selectedAccountIds = List.from(widget.initialAccountIds);

    _minController = TextEditingController(
      text: _amountText(widget.initialMinAmount),
    );
    _maxController = TextEditingController(
      text: _amountText(widget.initialMaxAmount),
    );
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  static String _amountText(double? value) {
    if (value == null) return '';
    return value.toStringAsFixed(2).replaceAll('.', ',');
  }

  static String _shortDate(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  static double? _parseAmount(String value) {
    final normalized = value.trim().replaceAll(' ', '').replaceAll(',', '.');
    if (normalized.isEmpty) return null;
    return double.tryParse(normalized);
  }

  Future<void> _pickDate({required bool start}) async {
    final initial = (start ? _startDate : _endDate) ?? DateTime.now();

    final selected = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      final day = DateTime(selected.year, selected.month, selected.day);
      if (start) {
        _startDate = day;
      } else {
        _endDate = day;
      }
    });
  }

  void _reset() {
    Navigator.pop(context, const _AdvancedFilters());
  }

  void _apply() {
    if (!_formKey.currentState!.validate()) return;

    final minText = _minController.text.trim();
    final maxText = _maxController.text.trim();

    final min = _parseAmount(minText);
    final max = _parseAmount(maxText);

    if (minText.isNotEmpty && min == null) return;
    if (maxText.isNotEmpty && max == null) return;

    if (min != null && max != null && min > max) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Le montant minimum dépasse le montant maximum.'),
        ),
      );
      return;
    }

    if (_startDate != null &&
        _endDate != null &&
        _startDate!.isAfter(_endDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('La date de début dépasse la date de fin.'),
        ),
      );
      return;
    }

    Navigator.pop(
      context,
      _AdvancedFilters(
        type: _type,
        startDate: _startDate,
        endDate: _endDate,
        minAmount: min,
        maxAmount: max,
        categories: _selectedCategories,
        accountIds: _selectedAccountIds,
        tags: _selectedTags,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Filtres avancés'),
      content: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Type',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: TenaSpacing.sm),
              Wrap(
                spacing: TenaSpacing.sm,
                runSpacing: TenaSpacing.sm,
                children: [
                  ChoiceChip(
                    label: const Text('Tous'),
                    selected: _type == null,
                    onSelected: (_) => setState(() => _type = null),
                  ),
                  ChoiceChip(
                    label: const Text('Dépenses'),
                    selected: _type == TransactionType.expense,
                    onSelected: (_) =>
                        setState(() => _type = TransactionType.expense),
                  ),
                  ChoiceChip(
                    label: const Text('Revenus'),
                    selected: _type == TransactionType.income,
                    onSelected: (_) =>
                        setState(() => _type = TransactionType.income),
                  ),
                  ChoiceChip(
                    label: const Text('Transferts'),
                    selected: _type == TransactionType.transfer,
                    onSelected: (_) =>
                        setState(() => _type = TransactionType.transfer),
                  ),
                  ChoiceChip(
                    label: const Text('Remboursements'),
                    selected: _type == TransactionType.refund,
                    onSelected: (_) =>
                        setState(() => _type = TransactionType.refund),
                  ),
                ],
              ),
              const SizedBox(height: TenaSpacing.lg),
              const Text(
                'Catégories',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: TenaSpacing.sm),
              Wrap(
                spacing: TenaSpacing.sm,
                runSpacing: TenaSpacing.sm,
                children: widget.availableCategories.map((cat) {
                  final selected = _selectedCategories.contains(cat.name);
                  return FilterChip(
                    avatar: Icon(cat.icon, color: cat.colorValue, size: 18),
                    label: Text(cat.name),
                    selected: selected,
                    onSelected: (sel) {
                      setState(() {
                        if (sel) {
                          _selectedCategories.add(cat.name);
                        } else {
                          _selectedCategories.remove(cat.name);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: TenaSpacing.lg),
              const Text(
                'Comptes',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: TenaSpacing.sm),
              Wrap(
                spacing: TenaSpacing.sm,
                runSpacing: TenaSpacing.sm,
                children: widget.availableAccounts.map((acc) {
                  final selected = _selectedAccountIds.contains(acc.id);
                  return FilterChip(
                    avatar: const Icon(Icons.account_balance, size: 18),
                    label: Text(acc.name),
                    selected: selected,
                    onSelected: (sel) {
                      setState(() {
                        if (sel) {
                          _selectedAccountIds.add(acc.id);
                        } else {
                          _selectedAccountIds.remove(acc.id);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              if (widget.availableTags.isNotEmpty) ...[
                const SizedBox(height: TenaSpacing.lg),
                const Text(
                  'Étiquettes',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: TenaSpacing.sm),
                Wrap(
                  spacing: TenaSpacing.sm,
                  runSpacing: TenaSpacing.sm,
                  children: [
                    for (final tag in widget.availableTags)
                      FilterChip(
                        label: Text(tag),
                        selected: _selectedTags.contains(tag),
                        onSelected: (sel) => setState(() {
                          sel ? _selectedTags.add(tag) : _selectedTags.remove(tag);
                        }),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: TenaSpacing.lg),
              const Text(
                'Période',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: TenaSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: true),
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(
                        _startDate == null
                            ? 'Du'
                            : _shortDate(_startDate!),
                      ),
                    ),
                  ),
                  const SizedBox(width: TenaSpacing.sm),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _pickDate(start: false),
                      icon: const Icon(Icons.event, size: 18),
                      label: Text(
                        _endDate == null ? 'Au' : _shortDate(_endDate!),
                      ),
                    ),
                  ),
                ],
              ),
              if (_startDate != null || _endDate != null)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: () => setState(() {
                      _startDate = null;
                      _endDate = null;
                    }),
                    child: const Text('Effacer la période'),
                  ),
                ),
              const SizedBox(height: TenaSpacing.sm),
              const Text(
                'Montant',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: TenaSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _minController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Minimum',
                        suffixText: '${Money.symbol}',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final parsed = _parseAmount(value);
                        if (parsed == null || parsed < 0) {
                          return 'Montant invalide.';
                        }
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: TenaSpacing.md),
                  Expanded(
                    child: TextFormField(
                      controller: _maxController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Maximum',
                        suffixText: '${Money.symbol}',
                        border: OutlineInputBorder(),
                      ),
                      validator: (value) {
                        if (value == null || value.trim().isEmpty) return null;
                        final parsed = _parseAmount(value);
                        if (parsed == null || parsed < 0) {
                          return 'Montant invalide.';
                        }
                        return null;
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _reset,
          child: const Text('Réinitialiser'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _apply,
          child: const Text('Appliquer'),
        ),
      ],
    );
  }
}
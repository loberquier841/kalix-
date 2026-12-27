import '../services/banking/kalix_bank.dart';
import 'cloud_account_page.dart';
import '../services/premium_gate.dart';
import '../services/app_scope.dart';
import '../models/date_text.dart';
import '../ui/user_error.dart';
import '../ui/confirm_identity.dart';
import 'package:kalix/services/privacy_service.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/account.dart';
import '../models/banking/bank_connection.dart';
import '../models/money.dart';
import '../models/transaction.dart';
import '../services/account_service.dart';
import '../services/banking/remote_bank_connector.dart';
import '../services/banking/remote_bank_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';
import 'accounts_page.dart';
import 'bank_transactions_review_page.dart';

/// Gestion locale des comptes financiers.
///
/// Aucune connexion bancaire automatique n'est disponible : les comptes et
/// opérations sont gérés localement et les soldes sont recalculés à partir
/// des mouvements réels.
class BankingPage extends StatefulWidget {
  const BankingPage({super.key});

  @override
  State<BankingPage> createState() => _BankingPageState();
}

class _BankingPageState extends State<BankingPage> {
  final _searchController = TextEditingController();

  List<AccountBalance> _balances = const [];
  bool _loading = true;
  bool _showArchived = false;
  String? _error;
  final String _query = '';
  AccountType? _typeFilter;

  RemoteBankService? _bankService;
  bool _bankConfigured = false;
  bool _bankBusy = false;
  String? _bankError;
  List<BankInstitutionInfo> _institutions = const [];
  List<BankConnection> _connections = const [];
  String _bankCountry = 'FR';

  /// Pays pris en charge par GoCardless et déjà couverts par le site KALIX.
  static const List<MapEntry<String, String>> _bankCountries = [
    MapEntry('FR', 'France'),
    MapEntry('BE', 'Belgique'),
    MapEntry('DE', 'Allemagne'),
    MapEntry('ES', 'Espagne'),
    MapEntry('IT', 'Italie'),
    MapEntry('NL', 'Pays-Bas'),
    MapEntry('PT', 'Portugal'),
    MapEntry('AT', 'Autriche'),
    MapEntry('IE', 'Irlande'),
    MapEntry('LU', 'Luxembourg'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
    _loadBanking();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _bankService?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final balances = await AccountService.getBalances(
        includeArchived: _showArchived,
      );
      if (!mounted || !context.mounted) return;
      setState(() {
        _balances = balances;
        _error = null;
        _loading = false;
      });
    } catch (error) {
      if (!mounted || !context.mounted) return;
      setState(() {
        _error = 'Lecture des comptes impossible : ${userError(error)}';
        _loading = false;
      });
    }
  }

  Future<void> _loadBanking() async {
    if (!mounted || !context.mounted) return;
    setState(() => _bankBusy = true);
    RemoteBankService? next;
    try {
      next = await KalixBank.service(CloudAccountPage.service);
      final connections = await next.getConnections();
      if (!mounted) {
        next.dispose();
        return;
      }
      _bankService?.dispose();
      _bankService = next;
      _bankConfigured = true;
      _connections = connections;
      _bankError = null;
      if (connections.isNotEmpty && _institutions.isEmpty) {
        // Chargement silencieux : seul le nom de la banque en profite, une
        // erreur ici ne doit pas gêner l'affichage des connexions.
        next.listInstitutions(country: _bankCountry).then((list) {
          if (mounted) setState(() => _institutions = list);
        }).catchError((_) {});
      }
    } on RemoteBankServiceException catch (error) {
      next?.dispose();
      if (!mounted || !context.mounted) return;
      _bankService = null;
      _bankConfigured = false;
      _connections = const [];
      _bankError = error.code == 'CONNECTOR_NOT_CONFIGURED'
          ? null
          : error.message;
    } catch (error) {
      next?.dispose();
      if (!mounted || !context.mounted) return;
      _bankError = 'État bancaire indisponible : ${userError(error)}';
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
  }

  Future<void> _configureBanking() async {
    final url = await showDialog<String>(
      context: context,
      builder: (_) => const _BankConnectorDialog(),
    );
    if (url == null || url.trim().isEmpty) return;
    setState(() => _bankBusy = true);
    try {
      final service = await RemoteBankService.configureAndCreate(url: url);
      if (!mounted) {
        service.dispose();
        return;
      }
      _bankService?.dispose();
      _bankService = service;
      _bankConfigured = true;
      _bankError = null;
      _institutions = await service.listInstitutions(country: _bankCountry);
      if (!mounted || !context.mounted) return;
      tenaShowSnack(
        context,
        'Connecteur configuré : ${_institutions.length} établissement(s) $_bankCountry.',
      );
    } on BankConnectorException catch (error) {
      if (!mounted || !context.mounted) return;
      _bankError = error.message;
      tenaShowSnack(context, error.message, error: true);
    } on RemoteBankServiceException catch (error) {
      if (!mounted || !context.mounted) return;
      _bankError = error.message;
      tenaShowSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted || !context.mounted) return;
      _bankError = 'Configuration impossible : ${userError(error)}';
      tenaShowSnack(context, _bankError!, error: true);
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
  }

  Future<void> _loadInstitutions() async {
    final service = _bankService;
    if (service == null) {
      tenaShowSnack(context, 'La connexion bancaire n’est pas encore activée.', error: true);
      return;
    }
    setState(() => _bankBusy = true);
    try {
      final institutions = await service.listInstitutions(country: _bankCountry);
      if (!mounted || !context.mounted) return;
      setState(() {
        _institutions = institutions;
        _bankError =
            institutions.isEmpty ? 'Aucun établissement renvoyé.' : null;
      });
    } on BankConnectorException catch (error) {
      if (!mounted || !context.mounted) return;
      setState(() => _bankError = error.message);
      tenaShowSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted || !context.mounted) return;
      setState(() => _bankError = 'Liste indisponible : ${userError(error)}');
      tenaShowSnack(context, _bankError!, error: true);
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
  }

  Future<void> _startSession() async {
    final service = _bankService;
    if (service == null) {
      tenaShowSnack(context, 'La connexion bancaire n’est pas encore activée.', error: true);
      return;
    }
    if (_institutions.isEmpty) await _loadInstitutions();
    if (!mounted) return;
    // Liste vide : la banque se choisit sur la page officielle.
    final picker = _institutions.isEmpty;

    final draft = await showDialog<_BankAuthorizationDraft>(
      context: context,
      builder: (_) => _BankAuthorizationDialog(
          institutions: picker
              ? const [
                  BankInstitutionInfo(
                      id: 'page-officielle',
                      name: 'Choisir sur la page officielle',
                      countryCode: 'FR')
                ]
              : _institutions),
    );
    if (draft == null || !draft.consent) return;

    setState(() => _bankBusy = true);
    BankConnection connection;
    try {
      connection = await service.beginSession(
        institutionId: draft.institutionId,
        reference: 'KALIX-${DateTime.now().millisecondsSinceEpoch}',
      );
      if (!mounted || !context.mounted) return;
      await _loadBanking();
    } on BankConnectorException catch (error) {
      if (!mounted || !context.mounted) return;
      _bankError = error.message;
      tenaShowSnack(context, error.message, error: true);
      return;
    } catch (error) {
      if (!mounted || !context.mounted) return;
      _bankError = 'Connexion impossible : ${userError(error)}';
      tenaShowSnack(context, _bankError!, error: true);
      return;
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
    await _showSessionDialog(connection);
  }

  Future<void> _showSessionDialog(BankConnection initial) async {
    var connection = initial;
    final service = _bankService;
    if (service == null) return;
    while (mounted) {
      final action = await showDialog<_BankSessionAction>(
        context: context,
        builder: (_) => _BankSessionDialog(connection: connection),
      );
      if (!mounted || !context.mounted) return;
      if (action == null || action == _BankSessionAction.close) return;
      if (action == _BankSessionAction.open) {
        final link = connection.settings['link'] as String?;
        if (link == null || link.isEmpty) {
          tenaShowSnack(
            context,
            'Aucun lien d’autorisation fourni par le connecteur.',
            error: true,
          );
          continue;
        }
        await _launch(link);
        continue;
      }
      try {
        connection = await service.refreshSession(connection.id);
        await _loadBanking();
        if (!mounted || !context.mounted) return;
        if (connection.status == BankConnectionStatus.connected) {
          tenaShowSnack(context, 'Autorisation bancaire confirmée.');
          return;
        }
        _bankError = 'Autorisation en attente (${connection.status.name}).';
      } on BankConnectorException catch (error) {
        if (!mounted || !context.mounted) return;
        _bankError = error.message;
        tenaShowSnack(context, error.message, error: true);
      } catch (error) {
        if (!mounted || !context.mounted) return;
        _bankError = 'Vérification impossible : ${userError(error)}';
        tenaShowSnack(context, _bankError!, error: true);
      }
    }
  }

  Future<void> _launch(String link) async {
    final uri = Uri.tryParse(link);
    if (uri == null) {
      tenaShowSnack(context, 'Lien d’autorisation invalide.', error: true);
      return;
    }
    try {
      final canLaunch = await canLaunchUrl(uri);
      if (!mounted || !context.mounted) return;
      if (canLaunch) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      } else {
        tenaShowSnack(
          context,
          'Impossible d’ouvrir le navigateur. Ouvre le lien manuellement.',
          error: true,
        );
      }
    } catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, 'Ouverture impossible : ${userError(error)}', error: true);
    }
  }

  Future<void> _refreshConnection(BankConnection connection) async {
    final service = _bankService;
    if (service == null) return;
    setState(() => _bankBusy = true);
    try {
      final updated = await service.refreshSession(connection.id);
      if (!mounted || !context.mounted) return;
      await _loadBanking();
      if (!mounted || !context.mounted) return;
      tenaShowSnack(
        context,
        'Statut bancaire : ${updated.status.label}',
        error: updated.status == BankConnectionStatus.error,
      );
    } on BankConnectorException catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, 'Actualisation impossible : ${userError(error)}', error: true);
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
  }

  Future<void> _syncConnection(BankConnection connection, {bool pickAccount = false}) async {
    final service = _bankService;
    if (service == null) return;
    if (_balances.isEmpty) {
      tenaShowSnack(
        context,
        'Crée d’abord un compte local pour recevoir les opérations.',
        error: true,
      );
      return;
    }
    String? accountId = connection.linkedAccountId;
    final stillExists = accountId != null &&
        _balances.any((b) => b.account.id == accountId);
    if (pickAccount || !stillExists) {
      final account = await showDialog<AccountBalance>(
        context: context,
        builder: (_) => _AccountPickerDialog(accounts: _balances),
      );
      if (account == null) return;
      accountId = account.account.id;
      connection = await service.linkAccount(
        connectionId: connection.id,
        accountId: accountId,
      );
    }
    setState(() => _bankBusy = true);
    try {
      final result = await service.importTransactions(
        connectionId: connection.id,
        localAccountId: accountId,
      );
      if (!mounted || !context.mounted) return;
      await _load();
      await _loadBanking();
      if (!mounted || !context.mounted) return;
      tenaShowSnack(
        context,
        '${result.imported} opération(s) importée(s), '
        '${result.duplicates} doublon(s) ignoré(s).',
        error: result.errors.isNotEmpty,
      );
    } on BankConnectorException catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, error.message, error: true);
    } on RemoteBankServiceException catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(
          context,
          'Impossible de joindre la banque pour le moment : ${userError(error)} '
          'Les soldes affichés peuvent être anciens ; réessaie plus tard.',
          error: true);
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
  }

  Future<void> _showOverview(BankConnection connection) async {
    final service = _bankService;
    if (service == null) return;
    final remoteId = connection.externalAccountId.isNotEmpty
        ? connection.externalAccountId
        : connection.settings['accountIds'] is List &&
                (connection.settings['accountIds'] as List).isNotEmpty
            ? '${(connection.settings['accountIds'] as List).first}'
            : '';
    if (remoteId.isEmpty) {
      tenaShowSnack(context, 'Aucun compte distant disponible.', error: true);
      return;
    }
    setState(() => _bankBusy = true);
    try {
      final overview = await service.getOverview(remoteId);
      final linked = connection.linkedAccountId;
      final local = linked == null
          ? null
          : await AccountService.getBalance(linked,
              userId: AppScope.activeUserId);
      if (!mounted || !context.mounted) return;
      await showDialog<void>(
        context: context,
        builder: (_) => _BankOverviewDialog(
            overview: overview, localCents: local?.balanceCents),
      );
    } on BankConnectorException catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, 'Détails indisponibles : ${userError(error)}', error: true);
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
  }

  void _openImportedTransactions(BankConnection connection) {
    final accountId = connection.linkedAccountId;
    if (accountId == null) {
      tenaShowSnack(context, 'Aucun compte local lié pour le moment.', error: true);
      return;
    }
    final match = _balances.where((b) => b.account.id == accountId);
    final accountName = match.isNotEmpty ? match.first.account.name : accountId;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => BankTransactionsReviewPage(
          accountId: accountId,
          accountName: accountName,
        ),
      ),
    );
  }

  Future<void> _disconnect(BankConnection connection) async {
    final deleteData = await showDialog<bool>(
      context: context,
      builder: (_) => _BankDisconnectDialog(connection: connection),
    );
    if (deleteData == null) return;
    if (!mounted ||
        !await confirmIdentity(context, 'Confirmer la déconnexion')) {
      return;
    }
    final service = _bankService;
    if (service == null) return;
    setState(() => _bankBusy = true);
    try {
      final purged = await service.disconnect(
        connectionId: connection.id,
        deleteImportedData: deleteData,
      );
      if (!mounted || !context.mounted) return;
      await _loadBanking();
      if (deleteData) await _load();
      if (!mounted || !context.mounted) return;
      tenaShowSnack(
        context,
        deleteData
            ? 'Connexion révoquée et $purged opération(s) supprimée(s).'
            : 'Connexion révoquée. Les opérations importées sont conservées.',
      );
    } on BankConnectorException catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, 'Révocation impossible : ${userError(error)}', error: true);
    } finally {
      if (mounted && context.mounted) setState(() => _bankBusy = false);
    }
  }

  Future<void> _addAccount() async {
    if (!PremiumGate.allows(PremiumFeature.multiBank)) return;
    final draft = await showDialog<_AccountDraft>(
      context: context,
      builder: (_) => const _AccountEditorDialog(),
    );
    if (draft == null) return;

    try {
      await AccountService.create(
        name: draft.name,
        type: draft.type,
        currency: draft.currency,
        initialBalanceCents: draft.initialBalanceCents,
        notes: draft.notes,
      );
      await _load();
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, 'Compte « ${draft.name} » créé.');
    } on AccountException catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, error.message, error: true);
    } catch (error) {
      if (!mounted || !context.mounted) return;
      tenaShowSnack(context, 'Création impossible : ${userError(error)}', error: true);
    }
  }

  Future<void> _openAccount(AccountBalance balance) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _AccountDetailSheet(balance: balance),
    );
  }

  List<AccountBalance> get _visibleBalances {
    final query = _query.trim().toLowerCase();
    return _balances.where((balance) {
      if (_typeFilter != null && balance.account.type != _typeFilter) {
        return false;
      }
      if (query.isEmpty) return true;
      final haystack = [
        balance.account.name,
        balance.account.type.label,
        balance.account.currency,
        balance.account.notes,
      ].join(' ').toLowerCase();
      return haystack.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comptes'),
        centerTitle: true,
        actions: [
          IconButton(
            tooltip: 'Gérer les comptes (modifier, archiver)',
            icon: const Icon(Icons.edit_note_outlined),
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AccountsPage()),
              );
              if (mounted) await _load();
            },
          ),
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
              await _load();
            },
          ),
          IconButton(
            tooltip: 'Actualiser',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.startFloat,
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _addAccount,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nouveau compte'),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(TenaSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 36, color: TenaColors.danger),
              const SizedBox(height: TenaSpacing.md),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: TenaColors.textSecondary),
              ),
              const SizedBox(height: TenaSpacing.lg),
              FilledButton(
                onPressed: _load,
                child: const Text('Réessayer'),
              ),
            ],
          ),
        ),
      );
    }

    final visible = _visibleBalances;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(
          TenaSpacing.lg,
          TenaSpacing.lg,
          TenaSpacing.lg,
          96,
        ),
        children: [
          Container(
            padding: const EdgeInsets.all(TenaSpacing.md),
            decoration: BoxDecoration(
              color: TenaColors.info.withValues(alpha: 0.08),
              borderRadius: TenaRadius.md,
              border: Border.all(color: TenaColors.info.withValues(alpha: 0.25)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline, size: 18, color: TenaColors.info),
                SizedBox(width: TenaSpacing.md),
                Expanded(
                  child: Text(
                    'Aucune connexion bancaire automatique n’est activée par '
                    'défaut : tes comptes restent sur cet appareil. Pour ajouter les '
                    'opérations de ta banque, le plus simple est d’importer '
                    'un relevé depuis Transactions.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: TenaColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: TenaSpacing.lg),
          if (visible.isEmpty)
            TenaEmptyState(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Aucun compte',
              message:
                  'Crée un compte pour suivre tes soldes réels. Les montants '
                  'sont stockés en centimes entiers, localement.',
              actionLabel: 'Créer un compte',
              onAction: _addAccount,
            )
          else
            for (final balance in visible)
              Padding(
                padding: const EdgeInsets.only(bottom: TenaSpacing.sm),
                child: TenaCard(
                  padding: EdgeInsets.zero,
                  onTap: () => _openAccount(balance),
                  child: Padding(
                    padding: const EdgeInsets.all(TenaSpacing.lg),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            balance.account.name,
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: TenaColors.textPrimary,
                            ),
                          ),
                        ),
                        Text(
                          _formatCents(
                            balance.balanceCents,
                            balance.account.currency,
                          ),
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: TenaColors.goldLight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          const SizedBox(height: TenaSpacing.xl),
          _connectorsSection(),
        ],
      ),
    );
  }

  Widget _connectorsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Connexion à ta banque', style: TenaLabels.title),
        const SizedBox(height: TenaSpacing.sm),
        TenaCard(
          padding: const EdgeInsets.all(TenaSpacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _bankConfigured
                    ? 'Tu choisis ta banque puis tu t’identifies sur son site. '
                        'La connexion est en lecture seule.'
                    : 'La connexion directe n’est pas encore activée. En '
                        'attendant, importe un relevé depuis Transactions.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: TenaColors.textSecondary,
                ),
              ),
              const SizedBox(height: TenaSpacing.md),
              if (_bankConfigured)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: TenaSpacing.sm,
                      runSpacing: TenaSpacing.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _bankCountry,
                            items: [
                              for (final entry in _bankCountries)
                                DropdownMenuItem(
                                  value: entry.key,
                                  child: Text('${entry.key} — ${entry.value}'),
                                ),
                            ],
                            onChanged: _bankBusy
                                ? null
                                : (value) {
                                    if (value == null || value == _bankCountry) return;
                                    setState(() => _bankCountry = value);
                                    _loadInstitutions();
                                  },
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: _bankBusy ? null : _loadInstitutions,
                          icon: const Icon(Icons.account_balance_outlined, size: 18),
                          label: Text('Banques $_bankCountry (${_institutions.length})'),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: _bankBusy ? null : _startSession,
                          icon: const Icon(Icons.add_link_rounded, size: 18),
                          label: const Text('Nouvelle connexion'),
                        ),
                      ],
                    ),
                  ],
                ),
              if (_bankError != null) ...[
                const SizedBox(height: TenaSpacing.sm),
                Text(
                  _bankError!,
                  style: TenaLabels.body.copyWith(
                    fontSize: 11,
                    color: TenaColors.danger,
                  ),
                ),
              ],
              const SizedBox(height: TenaSpacing.md),
              if (_connections.isEmpty)
                Text(
                  'Aucune connexion bancaire active.',
                  style: TenaLabels.body.copyWith(fontSize: 11),
                )
              else
                for (final connection in _connections)
                  Padding(
                    padding: const EdgeInsets.only(bottom: TenaSpacing.sm),
                    child: _connectionTile(connection),
                  ),
            ],
          ),
        ),
      ],
    );
  }

  String _institutionName(String institutionId) {
    for (final info in _institutions) {
      if (info.id == institutionId) return info.name;
    }
    return institutionId;
  }

  String? _linkedAccountName(BankConnection connection) {
    final accountId = connection.linkedAccountId;
    if (accountId == null) return null;
    for (final balance in _balances) {
      if (balance.account.id == accountId) return balance.account.name;
    }
    return null;
  }

  Widget _connectionTile(BankConnection connection) {
    final linked = connection.status == BankConnectionStatus.connected;
    final color = linked
        ? TenaColors.success
        : connection.status == BankConnectionStatus.error
            ? TenaColors.danger
            : TenaColors.warning;
    final linkedAccountName = _linkedAccountName(connection);
    return Container(
      padding: const EdgeInsets.all(TenaSpacing.sm),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.06),
        borderRadius: TenaRadius.md,
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _institutionName(connection.institutionId),
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: TenaColors.textPrimary,
                  ),
                ),
              ),
              Text(
                connection.status.label,
                style: TenaLabels.body.copyWith(fontSize: 11, color: color),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            connection.lastSyncAt == null
                ? 'Aucune synchronisation'
                : 'Dernière synchronisation : ${DateText.day(connection.lastSyncAt!.toLocal())}'
                    '${connection.syncHistory.isEmpty ? '' : ', ${connection.syncHistory.last['imported']} nouvelle(s) opération(s)'}',
            style: TenaLabels.body.copyWith(fontSize: 10.5),
          ),
          if (connection.consentRenewalDate != null)
            Text(
              connection.renewalDueAt(DateTime.now())
                  ? 'Accord bancaire à renouveler : ferme la connexion puis reconnecte la banque.'
                  : 'Accord à renouveler vers le ${DateText.day(connection.consentRenewalDate!.toLocal())}.',
              style: TenaLabels.body.copyWith(
                fontSize: 10.5,
                color: connection.renewalDueAt(DateTime.now())
                    ? TenaColors.danger
                    : TenaColors.textSecondary,
              ),
            ),
          const SizedBox(height: 2),
          Text(
            linkedAccountName == null
                ? 'Aucun compte local lié pour le moment.'
                : 'Lié au compte « $linkedAccountName ».',
            style: TenaLabels.body.copyWith(
              fontSize: 10.5,
              fontStyle: linkedAccountName == null ? FontStyle.italic : FontStyle.normal,
            ),
          ),
          if (connection.lastError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                connection.lastError!,
                style: TenaLabels.body.copyWith(fontSize: 10.5, color: color),
              ),
            ),
          const SizedBox(height: TenaSpacing.xs),
          Wrap(
            spacing: 4,
            children: [
              IconButton(
                tooltip: 'Vérifier l’autorisation',
                icon: const Icon(Icons.check_circle_outline, size: 20),
                onPressed: _bankBusy ? null : () => _refreshConnection(connection),
              ),
              IconButton(
                tooltip: 'Ouvrir le lien d’autorisation',
                icon: const Icon(Icons.open_in_new, size: 20),
                onPressed: _bankBusy ? null : () => _showSessionDialog(connection),
              ),
              IconButton(
                tooltip: 'Synchroniser les opérations',
                icon: const Icon(Icons.sync, size: 20),
                onPressed: linked && !_bankBusy
                    ? () => _syncConnection(connection)
                    : null,
              ),
              IconButton(
                tooltip: 'Changer le compte local lié',
                icon: const Icon(Icons.swap_horiz, size: 20),
                onPressed: linked && !_bankBusy
                    ? () => _syncConnection(connection, pickAccount: true)
                    : null,
              ),
              IconButton(
                tooltip: 'Détails du compte',
                icon: const Icon(Icons.visibility_outlined, size: 20),
                onPressed: linked && !_bankBusy
                    ? () => _showOverview(connection)
                    : null,
              ),
              IconButton(
                tooltip: 'Opérations importées',
                icon: const Icon(Icons.receipt_long_outlined, size: 20),
                onPressed: linked ? () => _openImportedTransactions(connection) : null,
              ),
              IconButton(
                tooltip: 'Déconnecter et révoquer',
                icon: Icon(Icons.link_off, size: 20, color: TenaColors.danger),
                onPressed: _bankBusy ? null : () => _disconnect(connection),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

String _formatCents(int cents, String currency) {
  final amount = Money.fromCents(cents).format(group: true);
  if (PrivacyService.instance.masked) return PrivacyService.hidden;
    return currency == 'EUR' ? '$amount ${Money.symbol}' : '$amount\u00A0$currency';
}

class _AccountDetailSheet extends StatefulWidget {
  final AccountBalance balance;

  const _AccountDetailSheet({required this.balance});

  @override
  State<_AccountDetailSheet> createState() => _AccountDetailSheetState();
}

class _AccountDetailSheetState extends State<_AccountDetailSheet> {
  List<Transaction> _transactions = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final transactions =
          await AccountService.transactionsFor(widget.balance.account.id);
      if (!mounted || !context.mounted) return;
      setState(() {
        _transactions = transactions;
        _loading = false;
      });
    } catch (_) {
      if (!mounted || !context.mounted) return;
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.sizeOf(context).height * 0.7,
      decoration: BoxDecoration(
        color: TenaColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(TenaSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.balance.account.name, style: TenaLabels.title),
            const SizedBox(height: TenaSpacing.md),
            Text(
              'OPÉRATIONS DU COMPTE',
              style: TenaLabels.overline,
            ),
            const SizedBox(height: TenaSpacing.sm),
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _transactions.isEmpty
                      ? Center(
                          child: Text(
                            'Aucune opération rattachée à ce compte. Les '
                            'transactions se créent depuis la page '
                            'Transactions ; leur solde est recalculé ici.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: TenaColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: _transactions.length,
                          itemBuilder: (context, index) {
                            final t = _transactions[index];
                            return Material(
                              color: Colors.transparent,
                              child: ListTile(
                                title: Text(t.description.isEmpty
                                    ? t.category
                                    : t.description),
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountDraft {
  final String name;
  final AccountType type;
  final String currency;
  final int initialBalanceCents;
  final String notes;

  const _AccountDraft({
    required this.name,
    required this.type,
    required this.currency,
    required this.initialBalanceCents,
    required this.notes,
  });
}

class _AccountEditorDialog extends StatefulWidget {
  const _AccountEditorDialog();

  @override
  State<_AccountEditorDialog> createState() => _AccountEditorDialogState();
}

class _AccountEditorDialogState extends State<_AccountEditorDialog> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _balance = TextEditingController();
  final _notes = TextEditingController();
  AccountType _type = AccountType.checking;
  String _currency = 'EUR';

  @override
  void dispose() {
    _name.dispose();
    _balance.dispose();
    _notes.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    final cents = _balance.text.trim().isEmpty
        ? 0
        : Money.tryParseToCents(_balance.text);
    Navigator.of(context).pop(
      _AccountDraft(
        name: _name.text.trim(),
        type: _type,
        currency: _currency,
        initialBalanceCents: cents ?? 0,
        notes: _notes.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nouveau compte'),
      content: SizedBox(
        width: 440,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  autofocus: true,
                  decoration: const InputDecoration(
                    labelText: 'Nom du compte',
                  ),
                  validator: (value) {
                    final clean = (value ?? '').trim();
                    if (clean.isEmpty) {
                      return 'Le nom est obligatoire.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: TenaSpacing.sm),
                DropdownButtonFormField<AccountType>(
                  initialValue: _type,
                  decoration: const InputDecoration(labelText: 'Type de compte'),
                  items: [
                    for (final type in AccountType.values)
                      DropdownMenuItem(
                        value: type,
                        child: Text(type.label),
                      ),
                  ],
                  onChanged: (value) {
                    if (value != null) setState(() => _type = value);
                  },
                ),
                const SizedBox(height: TenaSpacing.md),
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _balance,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                          signed: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Solde initial',
                          hintText: '0,00',
                        ),
                        validator: (value) {
                          final clean = (value ?? '').trim();
                          if (clean.isEmpty) return null;
                          if (Money.tryParseToCents(clean) == null) {
                            return 'Montant illisible.';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: TenaSpacing.md),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _currency,
                        decoration: const InputDecoration(labelText: 'Devise'),
                        items: const [
                          DropdownMenuItem(value: 'EUR', child: Text('EUR')),
                          DropdownMenuItem(value: 'USD', child: Text('USD')),
                          DropdownMenuItem(value: 'GBP', child: Text('GBP')),
                          DropdownMenuItem(value: 'CHF', child: Text('CHF')),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _currency = value);
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: TenaSpacing.md),
                TextFormField(
                  controller: _notes,
                  maxLength: 240,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Notes (facultatif)',
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Créer le compte'),
        ),
      ],
    );
  }
}

class _BankConnectorDialog extends StatefulWidget {
  const _BankConnectorDialog();

  @override
  State<_BankConnectorDialog> createState() => _BankConnectorDialogState();
}

class _BankConnectorDialogState extends State<_BankConnectorDialog> {
  final _formKey = GlobalKey<FormState>();
  final _url = TextEditingController();

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Connecteur bancaire'),
      content: SizedBox(
        width: 460,
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Indique l’URL HTTPS du service bancaire que tu héberges. '
                'Les identifiants du fournisseur restent sur ce service ; '
                'KALIX ne les demande jamais.',
                style: TextStyle(fontSize: 12, color: TenaColors.textSecondary),
              ),
              const SizedBox(height: TenaSpacing.md),
              TextFormField(
                controller: _url,
                autofocus: true,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  labelText: 'URL du connecteur',
                  hintText: 'https://bank.example.com',
                ),
                validator: (value) =>
                    BankConnectorSettings.validateBaseUrl(value),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () {
            if (!_formKey.currentState!.validate()) return;
            Navigator.of(context).pop(_url.text.trim());
          },
          child: const Text('Enregistrer'),
        ),
      ],
    );
  }
}

class _BankAuthorizationDraft {
  final String institutionId;
  final bool consent;

  const _BankAuthorizationDraft({
    required this.institutionId,
    required this.consent,
  });
}

class _BankAuthorizationDialog extends StatefulWidget {
  final List<BankInstitutionInfo> institutions;

  const _BankAuthorizationDialog({required this.institutions});

  @override
  State<_BankAuthorizationDialog> createState() =>
      _BankAuthorizationDialogState();
}

class _BankAuthorizationDialogState extends State<_BankAuthorizationDialog> {
  String? _institutionId;
  String _search = '';
  bool _consent = false;

  @override
  Widget build(BuildContext context) {
    final institutions = widget.institutions;
    return AlertDialog(
      title: const Text('Autorisation bancaire'),
      content: SizedBox(
        width: 480,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              onChanged: (v) => setState(() => _search = v),
              decoration: const InputDecoration(
                labelText: 'Cherche ta banque',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            SizedBox(
              height: 220,
              child: ListView(
                children: [
                  for (final institution in institutions)
                    if (institution.name
                        .toLowerCase()
                        .contains(_search.trim().toLowerCase()))
                      ListTile(
                        dense: true,
                        selected: institution.id == _institutionId,
                        trailing: institution.id == _institutionId
                            ? const Icon(Icons.check_rounded)
                            : null,
                        title: Text(
                          institution.id == 'SANDBOXFINANCE_SFIN0000'
                              ? '${institution.name} (bac à sable)'
                              : institution.name,
                        ),
                        onTap: () => setState(
                            () => _institutionId = institution.id),
                      ),
                ],
              ),
            ),
            const SizedBox(height: TenaSpacing.md),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _consent,
              onChanged: (value) => setState(() => _consent = value ?? false),
              title: const Text(
                'J’autorise l’ouverture d’une session de lecture seule et '
                'l’envoi du nom de ma banque au service de connexion.',
                style: TextStyle(fontSize: 12),
              ),
            ),
            const SizedBox(height: TenaSpacing.sm),
            Text(
              'Tu saisiras tes identifiants bancaires uniquement sur le site '
              'de ta banque. KALIX ne les reçoit jamais.\n\n'
              'Ce qui est lu : tes comptes, leurs soldes et leurs opérations. '
              'Aucun paiement ni virement n’est possible.\n'
              'Durée : ta banque redemande ton accord régulièrement, au plus '
              'tard tous les 180 jours ; la durée exacte dépend d’elle.',
              style: TextStyle(
                fontSize: 11,
                color: TenaColors.textSecondary,
                height: 1.3,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: _consent && _institutionId != null
              ? () => Navigator.of(context).pop(
                    _BankAuthorizationDraft(
                      institutionId: _institutionId!,
                      consent: true,
                    ),
                  )
              : null,
          child: const Text('Continuer'),
        ),
      ],
    );
  }
}

enum _BankSessionAction { open, check, close }

class _BankSessionDialog extends StatelessWidget {
  final BankConnection connection;

  const _BankSessionDialog({required this.connection});

  @override
  Widget build(BuildContext context) {
    final link = connection.settings['link'] as String? ?? '';
    return AlertDialog(
      title: const Text('Autorisation en attente'),
      content: SizedBox(
        width: 520,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Statut de la requisition : ${connection.status.label}',
              style: TenaLabels.body,
            ),
            const SizedBox(height: TenaSpacing.sm),
            if (link.isNotEmpty)
              SelectableText(
                link,
                style: const TextStyle(
                  fontSize: 11,
                  color: TenaColors.info,
                ),
              )
            else
              Text(
                'Le connecteur n’a pas fourni de lien d’autorisation.',
                style: TextStyle(fontSize: 12, color: TenaColors.danger),
              ),
            const SizedBox(height: TenaSpacing.md),
            Text(
              'Après avoir autorisé l’accès dans ta banque, reviens ici '
              'pour vérifier le statut. Aucune opération n’est importée '
              'automatiquement.',
              style: TextStyle(
                fontSize: 11,
                color: TenaColors.textSecondary,
                height: 1.35,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(_BankSessionAction.close),
          child: const Text('Fermer'),
        ),
        if (link.isNotEmpty)
          OutlinedButton(
            onPressed: () => Navigator.of(context).pop(_BankSessionAction.open),
            child: const Text('Ouvrir le lien'),
          ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_BankSessionAction.check),
          child: const Text('Vérifier'),
        ),
      ],
    );
  }
}

class _AccountPickerDialog extends StatelessWidget {
  final List<AccountBalance> accounts;

  const _AccountPickerDialog({required this.accounts});

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Compte de destination'),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final balance in accounts)
              ListTile(
                title: Text(balance.account.name),
                subtitle: Text(_formatCents(
                  balance.balanceCents,
                  balance.account.currency,
                )),
                onTap: () => Navigator.of(context).pop(balance),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
      ],
    );
  }
}

class _BankOverviewDialog extends StatelessWidget {
  final BankAccountOverview overview;

  final int? localCents;

  const _BankOverviewDialog({required this.overview, this.localCents});

  static String _balanceName(String type) => switch (type) {
        'closingBooked' => 'Comptabilisé',
        'interimBooked' => 'Comptabilisé (en cours)',
        'expected' => 'Prévu',
        'closingAvailable' || 'interimAvailable' => 'Disponible',
        _ => type,
      };

  @override
  Widget build(BuildContext context) {
    final details = overview.details;
    final primary = overview.primaryBalance;
    return AlertDialog(
      title: Text(details.displayLabel),
      content: SizedBox(
        width: 460,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (primary != null)
              Text(
                _formatCents(primary.amountCents, primary.currency),
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: TenaColors.goldLight,
                ),
              ),
            if (primary != null && localCents != null) ...[
              const SizedBox(height: TenaSpacing.sm),
              Text(
                localCents == primary.amountCents
                    ? 'Même solde dans KALIX.'
                    : 'Dans KALIX : ${_formatCents(localCents!, primary.currency)}, '
                        'écart de ${_formatCents(primary.amountCents - localCents!, primary.currency)}. '
                        'Des opérations restent peut-être à accepter ; sinon, '
                        '« Ajuster le solde » dans la fiche du compte.',
                style: TenaLabels.body.copyWith(fontSize: 12),
              ),
            ],
            const SizedBox(height: TenaSpacing.md),
            _detailRow('Devise', details.currency ?? '—'),
            _detailRow('IBAN', details.iban ?? '—'),
            _detailRow('Titulaire', details.ownerName ?? '—'),
            _detailRow('Produit', details.product ?? '—'),
            _detailRow('Statut', details.status ?? '—'),
            const SizedBox(height: TenaSpacing.md),
            Text('Soldes (${overview.balances.length})', style: TenaLabels.title),
            for (final balance in overview.balances)
              _detailRow(
                _balanceName(balance.balanceType),
                _formatCents(balance.amountCents, balance.currency),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Fermer'),
        ),
      ],
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 120,
            child: Text(
              label,
              style: TenaLabels.body.copyWith(fontSize: 11),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TenaLabels.body.copyWith(fontSize: 11),
            ),
          ),
        ],
      ),
    );
  }
}

class _BankDisconnectDialog extends StatefulWidget {
  final BankConnection connection;

  const _BankDisconnectDialog({required this.connection});

  @override
  State<_BankDisconnectDialog> createState() => _BankDisconnectDialogState();
}

class _BankDisconnectDialogState extends State<_BankDisconnectDialog> {
  bool _deleteImported = false;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Révoquer la connexion'),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'La requisition « ${widget.connection.id} » sera supprimée côté '
              'connecteur, ce qui révoque l’accès de lecture.',
              style: TenaLabels.body,
            ),
            const SizedBox(height: TenaSpacing.md),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _deleteImported,
              onChanged: (value) =>
                  setState(() => _deleteImported = value ?? false),
              title: const Text(
                'Supprimer aussi les opérations importées par cette connexion',
                style: TextStyle(fontSize: 12),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(_deleteImported),
          child: const Text('Révoquer'),
        ),
      ],
    );
  }
}

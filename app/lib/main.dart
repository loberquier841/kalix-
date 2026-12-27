import 'widgets/month_recap.dart';
import 'services/auto_setup.dart';
import 'pages/coins_page.dart';
import 'app_info.dart';
import 'package:url_launcher/url_launcher.dart';
import 'services/update_check.dart';
import 'services/usage_stats.dart';
import 'services/cloud_session_store.dart';
import 'services/banking/bank_auto_sync.dart';
import 'dart:ui' show PlatformDispatcher;
import 'pages/family_page.dart';
import 'pages/comparator_page.dart';
import 'services/error_log.dart';
import 'pages/trips_page.dart';
import 'pages/friends_page.dart';
import 'pages/pro_page.dart';
import 'models/nav_index.dart';
import 'widgets/age_gate.dart';
import 'pages/autopilot_page.dart';
import 'services/autopilot_service.dart';
import 'services/system_bridge.dart';
import 'ui/user_error.dart';
import 'services/privacy_service.dart';
import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // LogicalKeyboardKey, HapticFeedback, MethodChannel
import 'package:kalix/services/ai_conversation_service.dart';

import 'dart:io';

import 'pages/wifi_transfer_page.dart';
import 'pages/transactions_page.dart';
import 'pages/import_csv_page.dart';

import 'pages/categories_page.dart';
import 'pages/documents_page.dart';
import 'pages/budget_page.dart';
import 'pages/goals_page.dart';
import 'pages/forecast_page.dart';
import 'pages/patrimoine_page.dart';
import 'pages/recurring_page.dart';
import 'pages/ai_page.dart';
import 'pages/profile_page.dart';
import 'pages/onboarding_page.dart';
import 'pages/app_module_page.dart' show AppModulePage, TenaModuleStatus;
import 'pages/backups_page.dart';
import 'pages/cloud_account_page.dart';
import 'pages/banking_page.dart';
import 'pages/bank_provider_page.dart';
import 'pages/notifications_page.dart';
import 'pages/reports_page.dart';
import 'pages/statistics_page.dart';
import 'pages/lock_screen.dart';
import 'pages/security_page.dart';
import 'widgets/file_drop_zone.dart';
import 'pages/settings_page.dart';
import 'pages/preferences_page.dart';
import 'pages/wallet_page.dart';
import 'pages/health_center_page.dart';

import 'package:file_selector/file_selector.dart';

import 'models/finance_summary.dart';
import 'widgets/finance_chart.dart';

import 'package:fl_chart/fl_chart.dart';

import 'models/transaction.dart';
import 'services/legacy_key_migration.dart';
import 'services/alert_service.dart';
import 'services/auto_backup_service.dart';
import 'services/linked_sync_service.dart';
import 'services/appearance_service.dart';
import 'services/backup_service.dart';
import 'services/app_scope.dart';
import 'services/crypto_service.dart';
import 'services/budget_service.dart';
import 'services/finance_service.dart';
import 'services/goal_service.dart';
import 'services/new_device_alert.dart';
import 'services/notification_service.dart';
import 'services/payment_service.dart';
import 'services/secure_key_store.dart';
import 'services/security_service.dart';
import 'services/recurring_rule_service.dart';
import 'services/statistics_service.dart';
import 'services/user_profile_service.dart';
import 'models/money.dart';
import 'state/period_state.dart';
import 'theme/tena_app_theme.dart';
import 'theme/tena_theme.dart';
import 'widgets/tena_card.dart';
import 'widgets/tena_future_section.dart';
import 'widgets/tena_sidebar.dart';
import 'widgets/transaction_quick_sheet.dart' hide tenaShowSnack;
import 'core/platform_info.dart';
import 'services/cloud_server_settings.dart';

/// Raccourcis clavier macOS - Intents
class _NewTransactionIntent extends Intent {
  const _NewTransactionIntent();
}

class _SearchIntent extends Intent {
  const _SearchIntent();
}

class _PreferencesIntent extends Intent {
  const _PreferencesIntent();
}

class _BackupsIntent extends Intent {
  const _BackupsIntent();
}

class _ExportIntent extends Intent {
  const _ExportIntent();
}

class _ImportIntent extends Intent {
  const _ImportIntent();
}

class _RestoreIntent extends Intent {
  const _RestoreIntent();
}

class _ToggleSidebarIntent extends Intent {
  const _ToggleSidebarIntent();
}

class _CloseWindowIntent extends Intent {
  const _CloseWindowIntent();
}

class _QuitIntent extends Intent {
  const _QuitIntent();
}

class _NavigateIntent extends Intent {
  final int index;
  const _NavigateIntent(this.index);
}

Future<void> main(List<String> args) async {
  // La clé maîtresse vit dans le trousseau du système. Une clé laissée dans
  // les préférences par une ancienne version y est déplacée au premier accès.
  WidgetsFlutterBinding.ensureInitialized();

  // Journal technique local, sans message d'erreur (voir ErrorLog).
  final showError = FlutterError.onError;
  FlutterError.onError = (details) {
    ErrorLog.record(details.exception, details.stack);
    showError?.call(details);
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    ErrorLog.record(error, stack);
    return false;
  };

  CryptoService.useKeyStore(LegacyKeyMigratingStore(SecureStorageKeyStore()));

  // L'état de paiement doit être connu avant le premier rendu : sans lui,
  // l'écran afficherait la page principale puis le paywall (flash).
  // Les quatre chargements sont indépendants (aucun ne dépend du résultat
  // d'un autre) : les lancer en parallèle réduit le temps de démarrage au
  // lieu de les additionner.
  await Future.wait([
    PaymentService.instance.load(),
    AppearanceService.instance.load(),
    CloudServerSettings.load(),
    AiConversationService.migrateLegacyIfNeeded(),
  ]);

  // Linux et Windows : « Ouvrir avec KALIX » passe le fichier en argument.
  launchFile = launchFileFrom(args);

  runApp(const AgeGate(child: TenaBudgetApp()));
}

class TenaBudgetApp extends StatelessWidget {
  const TenaBudgetApp({super.key});

  /// Le thème sombre se construit toujours avec les couleurs sombres.
  static ThemeData _darkTheme() {
    final shown = TenaColors.light;
    TenaColors.light = false;
    final theme = buildTenaDarkTheme();
    TenaColors.light = shown;
    return theme;
  }

  /// Les couleurs de [TenaColors] ne préviennent pas les widgets : au
  /// changement de clair à sombre, tout l'arbre est redessiné, sans perdre
  /// l'état des écrans.
  static void _syncBrightness(BuildContext context) {
    final light = Theme.of(context).brightness == Brightness.light;
    if (light == TenaColors.light) return;
    TenaColors.light = light;
    void redraw(Element element) {
      element.markNeedsBuild();
      element.visitChildren(redraw);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final root = WidgetsBinding.instance.rootElement;
      if (root != null) redraw(root);
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: AppearanceService.instance,
      builder: (context, _) {
        final a = AppearanceService.instance;
        return MaterialApp(
          title: 'KALIX',
          debugShowCheckedModeBanner: false,
          theme: buildTenaLightTheme(),
          darkTheme: _darkTheme(),
          themeMode: a.themeMode,
          builder: (context, child) {
            _syncBrightness(context);
            final media = MediaQuery.of(context);
            // macOS : la vue occupe aussi la barre de titre. On réserve sa
            // hauteur pour que les trois boutons de la fenêtre ne recouvrent
            // ni le logo ni les boutons « retour ».
            final titleBar =
                !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS
                    ? 28.0
                    : 0.0;
            return MediaQuery(
              data: media.copyWith(
                padding: media.padding.copyWith(top: media.padding.top + titleBar),
                // Le réglage de l'app s'ajoute à celui du système.
                textScaler: TextScaler.linear(
                    (media.textScaler.scale(14) / 14 * a.textScale)
                        .clamp(0.8, 2.0)),
                disableAnimations: a.reduceMotion
                    ? true
                    : media.disableAnimations,
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
          home: const TenaHome(),
        );
      },
    );
  }
}

class TenaHome extends StatefulWidget {
  const TenaHome({super.key});

  @override
  State<TenaHome> createState() => _TenaHomeState();
}

class _TenaHomeState extends State<TenaHome> with WidgetsBindingObserver {
  int selectedIndex = 0;
  bool _checkingProfile = true;
  bool _hasProfile = false;
  int _onboardingSeen = OnboardingPage.version;
  bool _sidebarCollapsed = false;
  String _sidebarSearch = '';

  /// Requête de la recherche globale, transmise à TransactionsPage.
  String? _globalSearchQuery;

  /// Verrouillage d'accès : vérifié avant d'afficher la moindre donnée.
  bool _checkingLock = true;
  bool _locked = false;

  /// Période partagée par les pages : le mois sélectionné sur le tableau de
  /// bord s'applique également au module Budget (PeriodState était jusqu'ici
  /// créé mais jamais utilisé).
  final PeriodState _period = PeriodState();

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  /// Seuil au-delà duquel la navigation devient une colonne permanente.
  ///
  /// 1080 px permet au contenu de conserver une largeur de lecture confortable
  /// même avec la barre latérale visible.
  static const double _wideBreakpoint = 1080;

  @override
  void initState() {
    super.initState();
    PrivacyService.instance
      ..addListener(_onSyncedData)
      ..load();
    AppScope.activeUserNotifier.addListener(_onProfileChanged);
    WidgetsBinding.instance.addObserver(this);
    // Alerte « nouvel appareil » tant que l'application est ouverte.
    _deviceTimer = Timer.periodic(const Duration(minutes: 1),
        (_) => unawaited(NewDeviceAlert.check(CloudAccountPage.service)));
    LinkedSync.instance.revision.addListener(_onSyncedData);
    _checkLock();
    _checkProfileStatus();
    // macOS, Android et iOS reçoivent leurs fichiers par ce canal.
    if (PlatformInfo.isMacOS || PlatformInfo.isAndroid || PlatformInfo.isIOS) {
      _setupMacOSChannel();
    }
    _pendingFile = launchFile;
    launchFile = null;
  }

  static const MethodChannel _channel = MethodChannel('tena/macos');

  /// Fichier reçu avant que les données soient accessibles (démarrage ou
  /// verrouillage) : ouvert seulement après le déverrouillage.
  String? _pendingFile;

  Future<void> _fetchLaunchFiles() async {
    try {
      final paths = await _channel.invokeListMethod<String>('ready');
      if (paths != null && paths.isNotEmpty) await _handleOpenFile(paths.first);
    } on MissingPluginException {
      // Hors de l'app macOS (tests).
    }
  }

  void _setupMacOSChannel() {
    _channel.setMethodCallHandler((call) async {
      // Verrouillé : aucun menu n'agit. Un fichier ou un verrouillage passent.
      if ((_locked || _checkingLock) &&
          call.method != 'open_file' &&
          call.method != 'lock') {
        return;
      }
      switch (call.method) {
        case 'navigate':
          final index = call.arguments?['index'] as int?;
          if (index != null && index >= 0 && index < pages.length) {
            _selectPage(index);
            // Notifier le natif du changement de module pour la Touch Bar
            _notifyModuleChanged(index);
          }
          break;
        case 'new_transaction':
          final type = call.arguments?['type'] as String? ?? 'expense';
          final quick = call.arguments?['quick'] as bool? ?? false;
          _openQuickAdd(prefillType: type, quick: quick);
          break;
        case 'import_csv':
          _handleImportCSV();
          break;
        case 'export_csv':
          _handleExportCSV();
          break;
        case 'search':
          final query = call.arguments?['query'] as String?;
          if (query != null) _handleSearch(query);
          break;
        case 'show_search':
          _showSearch();
          break;
        case 'toggle_sidebar':
          setState(() => _sidebarCollapsed = !_sidebarCollapsed);
          break;
        case 'open_file':
          final path = call.arguments?['path'] as String?;
          if (path != null) _handleOpenFile(path);
          break;
        case 'restore_backup':
          _showRestoreDialog();
          break;
        case 'undo':
          // TODO: implémenter annuler/rétablir
          break;
        case 'redo':
          // TODO: implémenter annuler/rétablir
          break;
        case 'sync':
          _triggerSync();
          break;
        case 'quick_backup':
          _triggerQuickBackup();
          break;
        case 'lock':
          _lockIfEnabled();
          break;
      }
    });
    _fetchLaunchFiles();
  }

  void _notifyModuleChanged(int index) {
    // Poster une notification pour la Touch Bar et le sélecteur de module
    // Note: On utilise un channel pour notifier le natif si nécessaire
  }

  Future<void> _handleSearch(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return;
    if (!mounted) return;
    setState(() => _globalSearchQuery = trimmed);
    _selectPage(2); // Transactions page
  }

  Future<void> _triggerSync() async {
    if (!mounted || _locked || !_hasProfile) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const WifiTransferPage()),
    );
  }

  Future<void> _triggerQuickBackup() async {
    // Déclencher une sauvegarde rapide
    if (!mounted) return;
    try {
      await BackupService.createBackupFile(
        userId: AppScope.activeUserId,
        encrypt: true,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sauvegarde créée avec succès')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Erreur sauvegarde: ${userError(e)}'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Future<void> _handleImportCSV() async {
    if (_locked) return;
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ImportCsvPage()),
    );
    if (result == true && mounted) {
      setState(() => _pageGeneration++);
    }
  }

  Future<void> _handleExportCSV() async {
    if (_locked) return;
    // L'export CSV est géré par TransactionsPage, on y navigue
    _selectPage(2); // Transactions page
  }

  Future<void> _showSearch() async {
    final controller = TextEditingController();
    final query = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Recherche globale'),
        content: TextField(
          controller: controller,
          autofocus: true,
          textInputAction: TextInputAction.search,
          decoration: const InputDecoration(
            labelText: 'Libellé, catégorie, montant ou note',
            hintText: 'Ex. :Courses 12,50',
          ),
          onSubmitted: (value) => Navigator.of(ctx).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text),
            child: const Text('Rechercher'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (query != null) await _handleSearch(query);
  }

  Future<void> _handleOpenFile(String path) async {
    // Fichier ouvert depuis le Finder ou déposé dans la fenêtre.
    // App verrouillée : rien ne doit s'ouvrir par-dessus l'écran de verrouillage.
    if (!mounted) return;
    if (_locked || _checkingLock || _checkingProfile || !_hasProfile) {
      _pendingFile = path;
      // Déjà prêt à afficher : build ne repassera peut-être pas tout seul.
      setState(() {});
      return;
    }
    // Widget du téléphone : « ajouter une dépense », après déverrouillage.
    if (path == newExpenseAction) {
      _openQuickAdd(prefillType: 'expense');
      return;
    }
    final kind = droppedFileKind(path);
    if (kind == DroppedFileKind.statement) {
      final result = await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ImportCsvPage(initialFilePath: path)),
      );
      if (result == true && mounted) {
        setState(() => _pageGeneration++);
      }
    } else if (kind == DroppedFileKind.backup) {
      _showRestoreDialog(filePath: path);
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Format de fichier non pris en charge.')),
      );
    }
  }

  void _showRestoreDialog({String? filePath}) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Restaurer une sauvegarde'),
        content: Text(
          filePath != null
              ? 'Restaurer depuis : $filePath\n\nCette action remplacera toutes les données actuelles.'
              : 'Choisis un fichier de sauvegarde à restaurer.\n\nCette action remplacera toutes les données actuelles.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () {
              Navigator.pop(context);
              if (filePath != null) {
                _restoreBackupFile(filePath);
              } else {
                _pickRestoreFile();
              }
            },
            child: const Text('Restaurer'),
          ),
        ],
      ),
    );
  }

  Future<void> _pickRestoreFile() async {
    try {
      final file = await openFile(
        acceptedTypeGroups: const [
          XTypeGroup(
            label: 'Sauvegardes KALIX',
            extensions: ['kalixbackup', 'tenabackup', 'json'],
          ),
        ],
      );
      if (file == null) return;
      await _restoreBackupFile(file.path);
    } catch (error) {
      if (!mounted) return;
      tenaShowSnack(context, 'Sélection impossible : ${userError(error)}', error: true);
    }
  }

  Future<void> _restoreBackupFile(String filePath) async {
    final file = File(filePath);
    if (!await file.exists()) {
      if (!mounted) return;
      tenaShowSnack(context, 'Fichier introuvable.', error: true);
      return;
    }

    String? passphrase;
    var validation = await BackupService.validateBackupFile(file);
    if (!validation.isValid && validation.reason == 'PASSPHRASE_REQUIRED') {
      passphrase = await _promptPassphrase();
      if (passphrase == null) return;
      validation = await BackupService.validateBackupFile(
        file,
        passphrase: passphrase,
      );
    }
    if (!validation.isValid) {
      if (!mounted) return;
      tenaShowSnack(
        context,
        'Sauvegarde invalide : ${validation.reason ?? 'inconnu'}.',
        error: true,
      );
      return;
    }

    final preview = await BackupService.previewRestore(
      file,
      passphrase: passphrase,
      userId: AppScope.activeUserId,
    );
    if (!mounted) return;

    var replaceCollisions = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Aperçu avant restauration'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Transactions: ${preview.summary.transactionCount} • '
                  'Comptes: ${preview.summary.accountCount} • '
                  'Patrimoine: ${preview.summary.financeEntryCount} • '
                  'Objectifs: ${preview.summary.goalCount}',
                ),
                const SizedBox(height: TenaSpacing.md),
                Text(
                  preview.hasCollisions
                      ? '${preview.collisionCount} identifiant(s) existent déjà '
                          'et seront conservés par défaut.'
                      : 'Aucun identifiant en collision avec tes données actuelles.',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                for (final entry in preview.collisions.entries)
                  Padding(
                    padding: const EdgeInsets.only(top: TenaSpacing.xs),
                    child: Text(
                      '• ${entry.key} : ${entry.value.take(5).join(', ')}'
                      '${entry.value.length > 5 ? ' …' : ''}',
                    ),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: replaceCollisions,
                  onChanged: preview.hasCollisions
                      ? (value) => setDialogState(
                          () => replaceCollisions = value ?? false,
                        )
                      : null,
                  title: const Text('Remplacer les éléments en collision'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Annuler'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Restaurer'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !mounted) return;

    final result = await BackupService.restoreFromFileDetailed(
      file,
      passphrase: passphrase,
      userId: AppScope.activeUserId,
      replaceCollisions: replaceCollisions,
    );

    if (!mounted) return;
    if (result.success) {
      setState(() => _pageGeneration++);
      tenaShowSnack(
        context,
        'Restauration réussie : ${result.transactionsRestored} opération(s), '
        '${result.accountsRestored} compte(s), ${result.documentsRestored} justificatif(s).',
      );
    } else {
      tenaShowSnack(
        context,
        result.errorMessage ??
            'Restauration échouée (${result.errorCode ?? 'UNKNOWN'}).',
        error: true,
      );
    }
  }

  Future<String?> _promptPassphrase() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Phrase de passe'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Phrase de passe de la sauvegarde',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    controller.dispose();
    return value;
  }

  /// Détermine si un déverrouillage doit être demandé au démarrage.
  ///
  /// En cas d'erreur de stockage sécurisé, l'application reste verrouillée
  /// (échec fermé, SECURITY.md S1) : l'écran de verrouillage explique le
  /// problème et propose de réessayer. Aucune donnée n'est supprimée.
  Future<void> _checkLock() async {
    var locked = false;

    try {
      locked = await SecurityService().hasLock();
    } catch (_) {
      locked = true;
    }

    if (!mounted) return;

    setState(() {
      _locked = locked;
      _checkingLock = false;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // En quittant l'écran : signaler un budget dépassé depuis la saisie.
    if (state == AppLifecycleState.paused &&
        !_locked &&
        !_checkingLock &&
        _hasProfile) {
      unawaited(SystemBridge.alertsEnabled().then((on) async {
        if (on) await AlertService.evaluate(userId: AppScope.activeUserId);
      }).catchError((_) {}));
    }
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _lockIfEnabled();
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_generateDueRecurringIfReady());
      unawaited(NewDeviceAlert.check(CloudAccountPage.service));
    }
  }

  Timer? _deviceTimer;

  Future<void> _lockIfEnabled() async {
    var enabled = false;

    try {
      enabled = await SecurityService().hasLock();
    } catch (_) {
      enabled = true;
    }

    if (!mounted || !enabled || _locked) return;

    PrivacyService.instance.conceal();
    setState(() => _locked = true);
  }

  Timer? _idleTimer;

  /// Verrouille après un délai sans action (réglable dans Sécurité).
  void _restartIdleTimer() {
    _idleTimer?.cancel();
    _idleTimer = null;
    final delay = PrivacyService.instance.autoLock;
    if (_locked || delay == Duration.zero) return;
    _idleTimer = Timer(delay, () => unawaited(_lockIfEnabled()));
  }

  void _onProfileChanged() => unawaited(PrivacyService.instance.load());

  /// Des données sont arrivées de l'autre appareil : les pages se rechargent.
  void _onSyncedData() {
    if (mounted) setState(() => _pageGeneration++);
  }

  Future<void> _generateDueRecurringIfReady() async {
    if (_checkingProfile || _checkingLock || _locked || !_hasProfile) return;
    try {
      await RecurringRuleService.instance.generateDue(
        userId: AppScope.activeUserId,
      );
      await AutopilotService.runIfEnabled(userId: AppScope.activeUserId);
    } catch (_) {}
    unawaited(_syncBank());
    unawaited(_announceUpdate());
    unawaited(UsageStats.sendIfAllowed());
    unawaited(ErrorLog.sendIfAllowed((text) =>
            CloudAccountPage.service.sendFeedback('bug', text))
        .catchError((_) {}));
    unawaited(_announceAlerts());
    unawaited(_autoBackup());
  }

  Future<void> _announceUpdate() async {
    // Le web est toujours à jour.
    if (PlatformInfo.isWeb) return;
    try {
      final version = await UpdateCheck.daily(tenaAppVersion);
      if (version == null || !mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        persist: false,
        duration: const Duration(seconds: 15),
        content: Text('KALIX $version est disponible.'),
        action: SnackBarAction(
          label: 'Télécharger',
          onPressed: () => unawaited(
              launchUrl(UpdateCheck.releases,
              mode: LaunchMode.externalApplication)),
        ),
      ));
    } catch (_) {}
  }

  /// La banque se met à jour à l'ouverture, sans rien demander.
  Future<void> _syncBank() async {
    try {
      await CloudSessionStore.restore(CloudAccountPage.service);
      if (await BankAutoSync.runIfDue(CloudAccountPage.service) > 0) {
        await AutopilotService.runIfEnabled(userId: AppScope.activeUserId);
        _onSyncedData();
      }
    } catch (_) {
      // Hors ligne : nouvel essai à la prochaine ouverture.
    }
    await _autoSetup();
  }

  /// Budgets tirés de l'historique et résumé du mois, sans rien demander.
  Future<void> _autoSetup() async {
    try {
      final userId = AppScope.activeUserId;
      if (await AutoSetup.budgets(userId: userId) > 0) _onSyncedData();
      if (!mounted || _locked || _checkingLock) return;
      final report = await AutoSetup.recap(userId: userId);
      if (report == null || !mounted) return;
      await showMonthRecap(context, report);
    } catch (_) {
      // Nouvel essai à la prochaine ouverture.
    }
  }

  Future<void> _autoBackup() async {
    try {
      await AutoBackupService.runIfDue(userId: AppScope.activeUserId);
    } catch (_) {
      // Nouvel essai à la prochaine ouverture.
    }
  }

  /// Alertes déjà annoncées depuis le lancement : pas deux fois le même message.
  final Set<String> _announcedAlerts = {};

  Future<void> _announceAlerts() async {
    try {
      final alerts = await AlertService.evaluate(userId: AppScope.activeUserId);
      if (!mounted || _locked || _checkingLock) return;
      final fresh =
          alerts.where((a) => !_announcedAlerts.contains(a.id)).toList();
      if (fresh.isEmpty) return;
      _announcedAlerts.addAll(fresh.map((a) => a.id));
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(fresh.length == 1
            ? fresh.single.title
            : '${fresh.length} alertes sur ton budget'),
        duration: const Duration(seconds: 6),
        persist: false,
        action: SnackBarAction(
          label: 'Voir',
          onPressed: () {
            if (mounted && !_locked) _selectPage(NotificationService.pageNotifications);
          },
        ),
      ));
    } catch (_) {
      // Une alerte qui ne se calcule pas ne doit pas gêner l'ouverture.
    }
  }

  Future<void> _checkProfileStatus() async {
    try {
      final profile = await UserProfileService.getProfile();
      if (!mounted) return;
      // Génération idempotente des échéances dues à l'ouverture de
      // l'application (après déverrouillage/profil prêt).
      if (profile != null) {
        await _generateDueRecurringIfReady();
      }
      setState(() {
        _hasProfile = profile != null;
        final seen = profile?.answers['onboardingVersion'];
        _onboardingSeen = seen is int ? seen : OnboardingPage.version;
        _checkingProfile = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _hasProfile = false;
        _checkingProfile = false;
      });
    }
  }

  final pages = <TenaNavItem>[
    const TenaNavItem(
      title: 'Accueil',
      icon: Icons.dashboard_outlined,
      activeIcon: Icons.dashboard_rounded,
    ),
    const TenaNavItem(
      title: 'Budget',
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
    ),
    const TenaNavItem(title: 'Transactions', icon: Icons.swap_vert_rounded),
    const TenaNavItem(
      title: 'Catégories',
      icon: Icons.category_outlined,
      activeIcon: Icons.category_rounded,
    ),
    const TenaNavItem(
      title: 'Objectifs',
      icon: Icons.track_changes_outlined,
      activeIcon: Icons.track_changes_rounded,
    ),
    const TenaNavItem(
      title: 'Prévisions',
      icon: Icons.insights_outlined,
      activeIcon: Icons.insights_rounded,
    ),
    const TenaNavItem(
      title: 'Patrimoine',
      icon: Icons.account_balance_outlined,
      activeIcon: Icons.account_balance_rounded,
    ),
    const TenaNavItem(
      title: 'IA KALIX (analyse locale)',
      icon: Icons.auto_awesome_outlined,
      activeIcon: Icons.auto_awesome,
    ),
    const TenaNavItem(
      title: 'Rapports',
      icon: Icons.assessment_outlined,
      activeIcon: Icons.assessment_rounded,
    ),
    const TenaNavItem(
      title: 'Statistiques',
      icon: Icons.analytics_outlined,
      activeIcon: Icons.analytics_rounded,
    ),
    const TenaNavItem(
      title: 'Documents',
      icon: Icons.folder_outlined,
      activeIcon: Icons.folder_rounded,
    ),
    const TenaNavItem(
      title: 'Notifications',
      icon: Icons.notifications_none,
      activeIcon: Icons.notifications_rounded,
    ),
    const TenaNavItem(
      title: 'Comparateur',
      icon: Icons.compare_arrows_rounded,
    ),
    const TenaNavItem(
      title: 'Autopilot',
      icon: Icons.bolt_rounded,
    ),
    const TenaNavItem(
      title: 'Compte KALIX',
      icon: Icons.cloud_outlined,
      activeIcon: Icons.cloud_rounded,
    ),
    const TenaNavItem(
      title: 'Sauvegardes',
      icon: Icons.backup_outlined,
      activeIcon: Icons.backup_rounded,
    ),
    const TenaNavItem(title: 'Paramètres', icon: Icons.settings_outlined),
    const TenaNavItem(
      title: 'Préférences',
      icon: Icons.tune_outlined,
      activeIcon: Icons.tune_rounded,
    ),
    const TenaNavItem(title: 'Mon profil', icon: Icons.person_outline_rounded),
    const TenaNavItem(
      title: 'Sécurité',
      icon: Icons.shield_outlined,
      activeIcon: Icons.shield_rounded,
    ),
    const TenaNavItem(
      title: 'Récurrences',
      icon: Icons.repeat_rounded,
      activeIcon: Icons.repeat_on_rounded,
    ),
    const TenaNavItem(
      title: 'Comptes',
      icon: Icons.account_balance_wallet_outlined,
      activeIcon: Icons.account_balance_wallet_rounded,
    ),
    const TenaNavItem(
      title: 'Ma banque',
      icon: Icons.account_balance_outlined,
      activeIcon: Icons.account_balance_rounded,
    ),
    const TenaNavItem(
      title: 'Portefeuille',
      icon: Icons.wallet_outlined,
      activeIcon: Icons.wallet,
    ),
    const TenaNavItem(
      title: 'Centre de Santé',
      icon: Icons.health_and_safety_outlined,
      activeIcon: Icons.health_and_safety,
    ),
    const TenaNavItem(
      title: 'Entre amis',
      icon: Icons.group_outlined,
      activeIcon: Icons.group,
    ),
    const TenaNavItem(
      title: 'Voyage',
      icon: Icons.luggage_outlined,
      activeIcon: Icons.luggage,
    ),
    const TenaNavItem(
      title: 'Pro',
      icon: Icons.work_outline,
      activeIcon: Icons.work,
    ),
    const TenaNavItem(
      title: 'Famille',
      icon: Icons.family_restroom_outlined,
      activeIcon: Icons.family_restroom,
    ),
    const TenaNavItem(
      title: 'Crypto',
      icon: Icons.currency_bitcoin,
      activeIcon: Icons.currency_bitcoin,
    ),
  ];

  @override
  void dispose() {
    _deviceTimer?.cancel();
    _idleTimer?.cancel();
    PrivacyService.instance.removeListener(_onSyncedData);
    AppScope.activeUserNotifier.removeListener(_onProfileChanged);
    WidgetsBinding.instance.removeObserver(this);
    LinkedSync.instance.revision.removeListener(_onSyncedData);
    _period.dispose();
    super.dispose();
  }

  /// Change de page dans la navigation principale.
  ///
  /// L'index est borné pour qu'un appel depuis un widget ne puisse pas
  /// laisser l'interface dans un état incohérent.
  void _goToPage(int index) {
    if (index < 0 || index >= pages.length) return;

    if (index != 2) _globalSearchQuery = null;
    if (index != selectedIndex) {
      unawaited(UsageStats.screen(pages[index].title));
    }
    setState(() => selectedIndex = index);
  }

  void _selectPageTitled(String title) =>
      _selectPage(pages.indexWhere((p) => p.title == title));

  /// Sélectionne un module et referme le tiroir s'il est ouvert.
  void _selectPage(int index) {
    _goToPage(index);

    final scaffold = _scaffoldKey.currentState;

    if (scaffold != null && scaffold.isDrawerOpen) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // La synchronisation ne tourne que lorsque les données sont accessibles.
    LinkedSync.instance
        .setActive(_hasProfile && !_checkingProfile && !_checkingLock && !_locked);
    if (_checkingLock || _checkingProfile) {
      return Scaffold(
        backgroundColor: const Color(0xFF0A0A0C),
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/kalix_prism.png',
                width: 72,
                height: 72,
                excludeFromSemantics: true,
              ),
              SizedBox(height: 16),
              Text(
                'KALIX',
                style: TextStyle(
                  color: Color(0xFFE5C07B),
                  fontSize: 22,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 4,
                ),
              ),
              SizedBox(height: 24),
              CircularProgressIndicator(
                strokeWidth: 2,
                color: Color(0xFFC5A059),
              ),
            ],
          ),
        ),
      );
    }

    if (!_hasProfile) {
      return OnboardingPage(
        onComplete: () {
          setState(() {
            _hasProfile = true;
          });
        },
      );
    }

    if (!_locked && _onboardingSeen < OnboardingPage.version) {
      return OnboardingPage(
        sinceVersion: _onboardingSeen,
        onComplete: () =>
            setState(() => _onboardingSeen = OnboardingPage.version),
      );
    }

    if (_locked) {
      return LockScreen(
        onUnlocked: () async {
          await _generateDueRecurringIfReady();
          if (!mounted) return;
          setState(() {
            _locked = false;
            _pageGeneration++;
          });
        },
      );
    }

    final current = pages[selectedIndex];

    final sidebar = TenaSidebar(
      items: pages,
      selectedIndex: selectedIndex,
      onSelected: _selectPage,
      collapsed: _sidebarCollapsed,
      onToggleCollapsed: () =>
          setState(() => _sidebarCollapsed = !_sidebarCollapsed),
      searchQuery: _sidebarSearch,
      onSearchChanged: (v) => setState(() => _sidebarSearch = v),
    );

    _restartIdleTimer();

    final waiting = _pendingFile;
    if (waiting != null) {
      _pendingFile = null;
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _handleOpenFile(waiting));
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _restartIdleTimer(),
      onPointerSignal: (_) => _restartIdleTimer(),
      child: LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= _wideBreakpoint;
        final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;

        final page = FileDropZone(
          onFile: _handleOpenFile,
          child: KeyedSubtree(
            key: ValueKey('page_$_pageGeneration'),
            child: _buildPage(current),
          ),
        );
        final privacy = PrivacyService.instance;
        final content = !privacy.hideAmounts
            ? page
            : Stack(children: [
                page,
                Positioned(
                  left: 12,
                  bottom: 12,
                  child: FloatingActionButton.small(
                    heroTag: 'kalix_reveal',
                    tooltip: privacy.masked
                        ? 'Afficher les montants'
                        : 'Masquer les montants',
                    onPressed: privacy.toggleReveal,
                    child: Icon(privacy.masked
                        ? Icons.visibility_rounded
                        : Icons.visibility_off_rounded),
                  ),
                ),
              ]);

        final scaffold = Scaffold(
          key: _scaffoldKey,

          // Sur grand écran la navigation est permanente ; sur téléphone elle
          // passe dans le tiroir + une barre inférieure. Le même composant
          // sert les deux cas.
          appBar: isWide
              ? null
              : AppBar(
                  titleSpacing: 0,
                  leading: IconButton(
                    icon: const Icon(Icons.menu_rounded),
                    tooltip: 'Navigation',
                    onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                  ),
                  title: Text(
                    current.title,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  actions: [
                    IconButton(
                      tooltip: 'Notifications',
                      onPressed: () => _selectPage(11),
                      icon: const Icon(Icons.notifications_none),
                    ),
                    const SizedBox(width: TenaSpacing.sm),
                  ],
                ),

          drawer: isWide
              ? null
              : Drawer(
                  width: TenaSidebar.drawerWidth,
                  backgroundColor: const Color(0xFF0D0D10),
                  child: sidebar,
                ),

          body: isWide
              ? Row(
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      curve: Curves.easeOut,
                      width: _sidebarCollapsed
                          ? TenaSidebar.collapsedWidth
                          : TenaSidebar.railWidth,
                      child: sidebar,
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(child: content),
                  ],
                )
              : content,

          // --- Android : navigation inférieure principale ---
          //
          // Sur téléphone, le tiroir reste disponible via « Plus » mais les
          // modules les plus utilisés sont directement accessibles au pouce,
          // sans geste, dans la zone ergonomique du bas d'écran.
          bottomNavigationBar: isMacOS
              ? _macOSBottomBar()
              : (isWide ? null : _phoneBottomNavigationBar(context)),

          // Saisie rapide : le bouton racice le plus courant (ajouter une
          // opération) reste accessible depuis n'importe quel module.
          floatingActionButton: isWide
              ? null
              : FloatingActionButton.extended(
                  heroTag: 'tena_quick_add',
                  backgroundColor: TenaColors.gold,
                  foregroundColor: Colors.black,
                  shape: RoundedRectangleBorder(borderRadius: TenaRadius.lg),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text(
                    'Ajouter',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  onPressed: _openQuickAdd,
                ),
        );

        // Raccourcis clavier macOS
        if (PlatformInfo.isMacOS) {
          return FocusableActionDetector(
            autofocus: true,
            shortcuts: <LogicalKeySet, Intent>{
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyN):
                  _NewTransactionIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyF):
                  _SearchIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.comma):
                  _PreferencesIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyB):
                  _BackupsIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyE):
                  _ExportIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyI):
                  _ImportIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyR):
                  _RestoreIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.meta,
                LogicalKeyboardKey.backslash,
              ): _ToggleSidebarIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyW):
                  _CloseWindowIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.keyQ):
                  _QuitIntent(),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit1):
                  _NavigateIntent(0),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit2):
                  _NavigateIntent(1),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit3):
                  _NavigateIntent(2),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit4):
                  _NavigateIntent(3),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit5):
                  _NavigateIntent(4),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit6):
                  _NavigateIntent(5),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit7):
                  _NavigateIntent(6),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit8):
                  _NavigateIntent(7),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit9):
                  _NavigateIntent(8),
              LogicalKeySet(LogicalKeyboardKey.meta, LogicalKeyboardKey.digit0):
                  _NavigateIntent(10),
            },
            actions: <Type, Action<Intent>>{
              _NewTransactionIntent: CallbackAction<_NewTransactionIntent>(
                onInvoke: (_) => _openQuickAdd(),
              ),
              _SearchIntent: CallbackAction<_SearchIntent>(
                onInvoke: (_) => _showSearch(),
              ),
              _PreferencesIntent: CallbackAction<_PreferencesIntent>(
                onInvoke: (_) => _selectPageTitled('Paramètres'),
              ),
              _BackupsIntent: CallbackAction<_BackupsIntent>(
                onInvoke: (_) => _selectPageTitled('Sauvegardes'),
              ),
              _ExportIntent: CallbackAction<_ExportIntent>(
                onInvoke: (_) => _handleExportCSV(),
              ),
              _ImportIntent: CallbackAction<_ImportIntent>(
                onInvoke: (_) => _handleImportCSV(),
              ),
              _RestoreIntent: CallbackAction<_RestoreIntent>(
                onInvoke: (_) => _showRestoreDialog(),
              ),
              _ToggleSidebarIntent: CallbackAction<_ToggleSidebarIntent>(
                onInvoke: (_) =>
                    setState(() => _sidebarCollapsed = !_sidebarCollapsed),
              ),
              _CloseWindowIntent: CallbackAction<_CloseWindowIntent>(
                onInvoke: (_) => null,
              ), // Handled by macOS
              _QuitIntent: CallbackAction<_QuitIntent>(
                onInvoke: (_) => null,
              ), // Handled by macOS
              _NavigateIntent: CallbackAction<_NavigateIntent>(
                onInvoke: (intent) => _selectPage(intent.index),
              ),
            },
            child: scaffold,
          );
        }

        // Raccourcis clavier Linux (Ctrl au lieu de Meta)
        // NOTE: Éviter les raccourcis système/WM (Ctrl+F, Ctrl+W, Ctrl+Q, Ctrl+,)
        if (PlatformInfo.isLinux) {
          return FocusableActionDetector(
            autofocus: true,
            shortcuts: <LogicalKeySet, Intent>{
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.keyN,
              ): _NewTransactionIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.shift,
                LogicalKeyboardKey.keyF,
              ): _SearchIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.shift,
                LogicalKeyboardKey.comma,
              ): _PreferencesIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.keyB,
              ): _BackupsIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.keyE,
              ): _ExportIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.keyI,
              ): _ImportIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.keyR,
              ): _RestoreIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.backslash,
              ): _ToggleSidebarIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.shift,
                LogicalKeyboardKey.keyW,
              ): _CloseWindowIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.shift,
                LogicalKeyboardKey.keyQ,
              ): _QuitIntent(),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit1,
              ): _NavigateIntent(
                0,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit2,
              ): _NavigateIntent(
                1,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit3,
              ): _NavigateIntent(
                2,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit4,
              ): _NavigateIntent(
                3,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit5,
              ): _NavigateIntent(
                4,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit6,
              ): _NavigateIntent(
                5,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit7,
              ): _NavigateIntent(
                6,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit8,
              ): _NavigateIntent(
                7,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit9,
              ): _NavigateIntent(
                8,
              ),
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.digit0,
              ): _NavigateIntent(
                10,
              ),
              // Recherche globale style VS Code / Spotlight
              LogicalKeySet(
                LogicalKeyboardKey.control,
                LogicalKeyboardKey.keyK,
              ): _SearchIntent(),
            },
            actions: <Type, Action<Intent>>{
              _NewTransactionIntent: CallbackAction<_NewTransactionIntent>(
                onInvoke: (_) => _openQuickAdd(),
              ),
              _SearchIntent: CallbackAction<_SearchIntent>(
                onInvoke: (_) => _showSearch(),
              ),
              _PreferencesIntent: CallbackAction<_PreferencesIntent>(
                onInvoke: (_) => _selectPageTitled('Paramètres'),
              ),
              _BackupsIntent: CallbackAction<_BackupsIntent>(
                onInvoke: (_) => _selectPageTitled('Sauvegardes'),
              ),
              _ExportIntent: CallbackAction<_ExportIntent>(
                onInvoke: (_) => _handleExportCSV(),
              ),
              _ImportIntent: CallbackAction<_ImportIntent>(
                onInvoke: (_) => _handleImportCSV(),
              ),
              _RestoreIntent: CallbackAction<_RestoreIntent>(
                onInvoke: (_) => _showRestoreDialog(),
              ),
              _ToggleSidebarIntent: CallbackAction<_ToggleSidebarIntent>(
                onInvoke: (_) =>
                    setState(() => _sidebarCollapsed = !_sidebarCollapsed),
              ),
              _CloseWindowIntent: CallbackAction<_CloseWindowIntent>(
                onInvoke: (_) => null,
              ), // Handled by window manager
              _QuitIntent: CallbackAction<_QuitIntent>(
                onInvoke: (_) => null,
              ), // Handled by window manager
              _NavigateIntent: CallbackAction<_NavigateIntent>(
                onInvoke: (intent) => _selectPage(intent.index),
              ),
            },
            child: scaffold,
          );
        }

        return scaffold;
      },
    ));
  }

  /// Ouvre la feuille de saisie rapide puis demande aux pages visibles de
  /// recharger leurs données si une transaction a été enregistrée.
  ///
  /// Les pages reçoivent un nouvel identifiant de reconstruction plutôt qu'une
  /// clé : un simple setState recrée chaque page, qui relit la base à son
  /// initState — c'est exactement le comportement attendu après un ajout.
  Future<void> _openQuickAdd({
    String prefillType = 'expense',
    bool quick = false,
  }) async {
    if (_locked) return;

    final type = prefillType == 'income'
        ? TransactionType.income
        : TransactionType.expense;
    final saved = await showTenaQuickTransactionSheet(
      context,
      initialType: type,
      quick: quick,
    );

    if (saved == true && mounted) {
      setState(() => _pageGeneration++);
    }
  }

  /// Génération de page : incrémentée après une modification globale (ajout
  /// rapide) pour recréer la page affichée et rafraîchir ses données.
  int _pageGeneration = 0;

  /// Barre inférieure du téléphone.
  ///
  /// Les destinations couvrent le parcours le plus fréquent : vue d'ensemble,
  /// budget, opérations, épargne. La cinquième case, « Plus », ouvre le tiroir
  /// complet au lieu de dupliquer la liste des modules dans la barre.
  ///
  /// Sur macOS, cette barre n'est pas affichée : la navigation se fait via la
  /// sidebar et les raccourcis clavier.
  Widget _phoneBottomNavigationBar(BuildContext context) {
    // Un module retiré du menu quitte aussi la barre du bas.
    final entries = [
      for (final e in const [
        (0, 'Accueil', Icons.dashboard_outlined, Icons.dashboard_rounded),
        (1, 'Budget', Icons.account_balance_wallet_outlined,
            Icons.account_balance_wallet_rounded),
        (2, 'Opérations', Icons.swap_vert_rounded, Icons.swap_vert_rounded),
        (4, 'Épargne', Icons.track_changes_outlined,
            Icons.track_changes_rounded),
      ])
        if (!AppearanceService.instance.isHidden(navTitles[e.$1])) e
    ];
    final selected = entries.indexWhere((e) => e.$1 == selectedIndex);

    return NavigationBar(
      height: 64,
      selectedIndex: selected < 0 ? entries.length : selected,
      onDestinationSelected: (index) {
        if (index >= entries.length) {
          _scaffoldKey.currentState?.openDrawer();
          return;
        }

        HapticFeedback.selectionClick();
        _selectPage(entries[index].$1);
      },
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      destinations: [
        for (final e in entries)
          NavigationDestination(
            icon: Icon(e.$3),
            selectedIcon: Icon(e.$4),
            label: e.$2,
          ),
        const NavigationDestination(
          icon: Icon(Icons.menu_rounded),
          label: 'Plus',
        ),
      ],
    );
  }

  /// Barre de navigation inférieure macOS.
  ///
  /// Sur macOS, on propose un accès rapide depuis la barre de menus ou
  /// les raccourcis clavier, pas de barre tactile en bas d'écran.
  Widget _macOSBottomBar() {
    return const SizedBox.shrink();
  }

  Widget _buildPage(TenaNavItem page) {
    if (page.title == 'Mon profil') return const ProfilePage();
    if (page.title == 'Compte KALIX') return const CloudAccountPage();
    if (page.title == 'Sauvegardes') return const BackupsPage();
    if (page.title == 'Rapports') return const ReportsPage();
    if (page.title == 'Statistiques') return const StatisticsPage();
    if (page.title == 'Notifications') return const NotificationsPage();
    if (page.title == 'Documents') return const DocumentsPage();
    if (page.title == 'Sécurité') {
      return SecurityPage(
        onLockRequested: () => setState(() => _locked = true),
      );
    }
    if (page.title == 'Paramètres') {
      return SettingsPage(
        onNavigate: _goToPage,
        onLockRequested: () => setState(() => _locked = true),
      );
    }
    if (page.title == 'Préférences') {
      return const PreferencesPage();
    }
    if (page.title == 'Accueil') {
      return DashboardPage(period: _period, onNavigate: _goToPage);
    }
    if (page.title == 'Budget') {
      return BudgetPage(month: _period.selectedMonth);
    }
    if (page.title == 'Transactions') {
      return TransactionsPage(
        key: ValueKey('transactions-${_globalSearchQuery ?? ''}'),
        initialQuery: _globalSearchQuery,
      );
    }
    if (page.title == 'Catégories') {
      return const CategoriesPage();
    }
    if (page.title == 'Récurrences') {
      return const RecurringPage();
    }
    if (page.title == 'Comptes') {
      return const BankingPage();
    }
    if (page.title == 'Crypto') {
      return const CoinsPage();
    }
    if (page.title == 'Famille') {
      return const FamilyPage();
    }
    if (page.title == 'Entre amis') {
      return const FriendsPage();
    }
    if (page.title == 'Comparateur') {
      return const ComparatorPage();
    }
    if (page.title == 'Voyage') {
      return const TripsPage();
    }
    if (page.title == 'Pro') {
      return const ProPage();
    }
    if (page.title == 'Ma banque') {
      return const BankProviderPage();
    }
    if (page.title == 'Objectifs') {
      return const GoalsPage();
    }
    if (page.title == 'Prévisions') {
      return const ForecastPage();
    }
    if (page.title == 'Patrimoine') {
      return const PatrimoinePage();
    }
    if (page.title == 'IA KALIX (analyse locale)') {
      return AiPage(period: _period, onNavigate: _goToPage);
    }

    if (page.title == 'Autopilot') {
      return AutopilotPage(onNavigate: _goToPage);
    }
    if (page.title == 'Portefeuille') {
      return const WalletPage();
    }
    if (page.title == 'Centre de Santé') {
      return const HealthCenterPage();
    }

    // Modules non branchés : état honnête, aucune donnée fictive.
    final summary = switch (page.title) {
      'Rapports' => 'Rapports détaillés prévus. Les totaux réels sont visibles sur Tableau de bord, Budget et Transactions (données locales).',
      'Documents' => 'Coffre documentaire/OCR local prévu. Non branché : aucun document fictif.',
      'Notifications' => 'Alertes locales calculées à partir de données réelles (budget/solde) visibles sur le Tableau de bord. Notifications système dédiées non branchées.',
      'Comparateur' => 'Module prévu, non branché sur des données réelles.',
      _ => 'Module non branché sur des données réelles.',
    };
    return AppModulePage(
      title: page.title,
      icon: page.icon,
      status: TenaModuleStatus.planned,
      summary: summary,
      actions: const [
        (
          label: 'Tableau de bord',
          pageIndex: 0,
          icon: Icons.dashboard_outlined,
        ),
        (label: 'Transactions', pageIndex: 2, icon: Icons.swap_vert_rounded),
        (
          label: 'Budget',
          pageIndex: 1,
          icon: Icons.account_balance_wallet_outlined,
        ),
        (
          label: 'Mon profil',
          pageIndex: 18,
          icon: Icons.person_outline_rounded,
        ),
      ],
      onNavigate: _goToPage,
    );
  }
}

class DashboardPage extends StatefulWidget {
  final PeriodState period;

  /// Navigation vers un autre module, fournie par l'écran hôte.
  final void Function(int index) onNavigate;

  const DashboardPage({
    super.key,
    required this.period,
    required this.onNavigate,
  });

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  late Future<FinanceSummary> _summaryFuture;

  /// Cartes choisies au questionnaire de démarrage (`dashboard.visibleCards`).
  /// `null` tant que le profil n'a pas encore été lu : toutes les cartes sont
  /// alors affichées, pour ne rien masquer avant d'avoir une vraie réponse.
  Set<String>? _visibleCards;
  String _firstName = '';

  @override
  void initState() {
    super.initState();
    widget.period.addListener(_onPeriodChanged);
    _loadMonth();
    _loadDashboardPrefs();
  }

  /// Applique les cartes choisies au questionnaire de démarrage.
  ///
  /// Avant ce correctif, ces réponses étaient enregistrées (`UserProfile`)
  /// mais jamais relues : le tableau de bord affichait toujours les mêmes
  /// cartes, quoi que l'utilisateur ait répondu.
  Future<void> _loadDashboardPrefs() async {
    try {
      final profile = await UserProfileService.getProfile();
      final cards = profile?.dashboard['visibleCards'];
      if (!mounted) return;
      final name = profile?.answers['firstName'];
      if (name is String && name.isNotEmpty) setState(() => _firstName = name);
      if (cards is List) {
        setState(() => _visibleCards = cards.map((e) => '$e').toSet());
      }
    } catch (_) {
      // Une préférence illisible ne doit jamais bloquer le tableau de bord.
    }
  }

  /// `true` si la carte [id] (identifiants de `OnboardingPage._cardsMap`)
  /// doit être affichée. Aucune préférence lue = tout afficher.
  bool _showCard(String id) =>
      _visibleCards == null || _visibleCards!.contains(id);

  void _onPeriodChanged() {
    if (!mounted) return;
    setState(_loadMonth);
  }

  @override
  void dispose() {
    widget.period.removeListener(_onPeriodChanged);
    super.dispose();
  }

  void _loadMonth() {
    _summaryFuture = FinanceService.getSummaryForRange(
      widget.period.start,
      widget.period.end,
      userId: AppScope.activeUserId,
    );

    // Le budget global est injecté dans le tableau de bord : il sert à la
    // carte « Budget global » et aux alertes, et doit donc refléter la
    // dernière valeur enregistrée dans le module Budget.
    BudgetService.getGlobalBudget(userId: AppScope.activeUserId)
        .then((value) {
          if (!mounted) return;

          setState(() => _DashboardBudget.lastKnown = value);
        })
        .catchError((_) {
          // Un budget illisible ne doit pas empêcher l'affichage du tableau de
          // bord : la carte indiquera « Aucun budget défini ».
        });
  }

  void _changeMonth(int amount) {
    // La période est partagée : le module Budget suivra le mois choisi ici.
    if (amount < 0) {
      widget.period.previousMonth();
    } else {
      widget.period.nextMonth();
    }

    setState(_loadMonth);
  }

  String _monthName(DateTime date) {
    const months = [
      'Janvier',
      'Février',
      'Mars',
      'Avril',
      'Mai',
      'Juin',
      'Juillet',
      'Août',
      'Septembre',
      'Octobre',
      'Novembre',
      'Décembre',
    ];

    return months[date.month - 1];
  }

  /// Agrège les transactions par jour calendaire.
  ///
  /// Auparavant, une pointe était créée par transaction : l'axe X
  /// représentait l'ordre des lignes et non les dates, ce qui était trompeur
  /// (deux mouvements le même jour apparaissaient à deux abscisses). Les deux
  /// séries partagent désormais le même axe, avec 0 pour un jour sans mouvement.
  _DailyChart _dailyChart(List<Transaction> transactions) {
    final totals = <DateTime, _DailyTotals>{};

    for (final transaction in transactions) {
      final day = DateTime(
        transaction.date.year,
        transaction.date.month,
        transaction.date.day,
      );

      final current = totals[day] ?? _DailyTotals();

      if (transaction.type == TransactionType.income) {
        current.income += transaction.amount;
      } else if (transaction.type == TransactionType.expense) {
        current.expenses += transaction.amount;
      }
      // TransactionType.transfer is excluded from both income and expenses

      totals[day] = current;
    }

    if (totals.isEmpty) {
      return const _DailyChart(labels: [], income: [], expenses: []);
    }

    final withMovements = totals.keys.toList()..sort();
    // Un écart de plusieurs jours doit rester un écart sur l'axe X : on crée
    // donc explicitement les jours calendaires absents avec un total à zéro.
    final days = <DateTime>[];
    var day = DateTime(
      withMovements.first.year,
      withMovements.first.month,
      withMovements.first.day,
    );
    final last = withMovements.last;
    while (!day.isAfter(last)) {
      days.add(day);
      day = day.add(const Duration(days: 1));
    }

    return _DailyChart(
      labels: [for (final day in days) '${day.day}/${day.month}'],
      income: [
        for (var i = 0; i < days.length; i++)
          FlSpot(i.toDouble(), totals[days[i]]?.income ?? 0),
      ],
      expenses: [
        for (var i = 0; i < days.length; i++)
          FlSpot(i.toDouble(), totals[days[i]]?.expenses ?? 0),
      ],
    );
  }

  Widget _monthSelector(BuildContext context) {
    return TenaCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TenaSpacing.sm,
        vertical: TenaSpacing.sm,
      ),
      child: Row(
        children: [
          _MonthArrow(
            icon: Icons.chevron_left_rounded,
            tooltip: 'Mois précédent',
            onPressed: () => _changeMonth(-1),
          ),
          Expanded(
            child: Column(
              children: [
                Text(
                  'PÉRIODE',
                  style: TenaLabels.overline.copyWith(fontSize: 10),
                ),
                const SizedBox(height: 2),
                Text(
                  '${_monthName(widget.period.selectedMonth)} '
                  '${widget.period.selectedMonth.year}',
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.2,
                  ),
                ),
              ],
            ),
          ),
          _MonthArrow(
            icon: Icons.chevron_right_rounded,
            tooltip: 'Mois suivant',
            onPressed: () => _changeMonth(1),
          ),
        ],
      ),
    );
  }

  /// Carte d'appel à l'assistant IA.
  ///
  /// C'est l'action principale du tableau de bord : elle est traitée comme
  /// un bouton, avec une zone tactile couvrant toute la carte, un liseré doré
  /// et un dégradé discret. La navigation est réellement fonctionnelle : elle
  /// ouvre le module IA.
  Widget _aiCard(BuildContext context) {
    return TenaCard(
      highlighted: true,
      padding: EdgeInsets.zero,
      onTap: () => widget.onNavigate(7),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: TenaRadius.lg,
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: TenaColors.goldGradient,
          ),
        ),
        padding: const EdgeInsets.all(TenaSpacing.xl),
        child: Row(
          children: [
            Container(
              width: 54,
              height: 54,
              decoration: BoxDecoration(
                color: TenaColors.gold.withValues(alpha: 0.12),
                borderRadius: TenaRadius.lg,
                border: Border.all(
                  color: TenaColors.gold.withValues(alpha: 0.3),
                ),
              ),
              padding: const EdgeInsets.all(7),
              child: Image.asset('assets/kalix_prism.png'),
            ),
            const SizedBox(width: TenaSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.auto_awesome,
                        size: 15,
                        color: TenaColors.gold,
                      ),
                      SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          'Demander à KALIX IA',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.2,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Analyse tes dépenses, tes habitudes et tes objectifs.',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: TenaColors.textSecondary,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: TenaSpacing.md),
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: TenaColors.gold,
                borderRadius: TenaRadius.md,
                boxShadow: TenaShadows.gold,
              ),
              child: const Icon(
                Icons.arrow_forward_rounded,
                size: 19,
                color: Colors.black,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Carte principale « solde du mois ».
  ///
  /// C'est le point focal du tableau de bord : elle est volontairement la seule
  /// zone en or de l'écran, ce qui crée un point d'entrée visuel clair au lieu
  /// de saupoudrer la même couleur partout.
  Widget _overviewCard(BuildContext context, FinanceSummary summary) {
    final net = summary.balance;

    final isPositive = net >= 0;

    // Une carte entièrement vide serait un aplat décoratif trompeur : on
    // indique clairement qu'aucune opération n'est enregistrée.
    if (summary.income == 0 && summary.expenses == 0) {
      return TenaCard(
        highlighted: true,
        padding: const EdgeInsets.all(TenaSpacing.xl),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: TenaColors.gold.withValues(alpha: 0.12),
                borderRadius: TenaRadius.md,
              ),
              child: Icon(
                Icons.account_balance_wallet_outlined,
                color: TenaColors.gold,
              ),
            ),
            const SizedBox(width: TenaSpacing.lg),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Aucune opération ce mois-ci',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: TenaColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 4),
                  Text(
                    'Ajoute une transaction depuis l\'onglet Transactions '
                    'pour voir apparaître ton solde et tes graphiques.',
                    style: TextStyle(
                      fontSize: 13,
                      color: TenaColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return TenaCard(
      highlighted: true,
      padding: EdgeInsets.zero,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: TenaRadius.lg,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: TenaColors.goldGradient,
          ),
        ),
        padding: const EdgeInsets.all(TenaSpacing.xl),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // Seuil bas : sur téléphone portrait, les deux indicateurs côte à
            // côte deviennent illisibles bien avant 600 px.
            final compact = constraints.maxWidth < 520;

            final main = Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                        child: Text('SOLDE DU MOIS',
                            style: TenaLabels.overline)),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: TenaSpacing.sm,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color:
                            (isPositive
                                    ? TenaColors.success
                                    : TenaColors.danger)
                                .withValues(alpha: 0.08),
                        borderRadius: TenaRadius.sm,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isPositive
                                ? Icons.arrow_upward_rounded
                                : Icons.arrow_downward_rounded,
                            size: 13,
                            color: isPositive
                                ? TenaColors.success
                                : TenaColors.danger,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            isPositive ? 'Excédent' : 'Découvert',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: isPositive
                                  ? TenaColors.success
                                  : TenaColors.danger,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: TenaSpacing.md),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    tenaMoney(net),
                    style: TextStyle(
                      fontSize: 40,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -1.5,
                      color: isPositive
                          ? TenaColors.goldLight
                          : TenaColors.danger,
                    ),
                  ),
                ),
                const SizedBox(height: TenaSpacing.xs),
                Text(
                  isPositive
                      ? _perDayHint(net) ??
                            'Tu as mis de côté ${tenaMoney(net)} ce mois-ci.'
                      : 'Tes dépenses dépassent tes revenus de '
                            '${tenaMoney(net.abs())}.',
                  style: TextStyle(
                    fontSize: 13,
                    color: TenaColors.textSecondary,
                  ),
                ),
              ],
            );

            final details = Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _OverviewMiniStat(
                  label: 'Revenus',
                  value: tenaMoney(summary.income),
                  icon: Icons.south_west_rounded,
                  color: TenaColors.success,
                ),
                Container(
                  width: 1,
                  height: 34,
                  margin: const EdgeInsets.symmetric(
                    horizontal: TenaSpacing.xl,
                  ),
                  color: TenaColors.border,
                ),
                _OverviewMiniStat(
                  label: 'Dépenses',
                  value: tenaMoney(summary.expenses),
                  icon: Icons.north_east_rounded,
                  color: TenaColors.danger,
                ),
              ],
            );

            if (compact) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  main,
                  const SizedBox(height: TenaSpacing.xl),
                  details,
                ],
              );
            }

            return Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: main),
                const SizedBox(width: TenaSpacing.xl),
                details,
              ],
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<FinanceSummary>(
      future: _summaryFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 48,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Impossible de charger le budget.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  FilledButton.icon(
                    onPressed: () {
                      setState(_loadMonth);
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Réessayer'),
                  ),
                ],
              ),
            ),
          );
        }

        final summary = snapshot.data!;
        final chart = _dailyChart(summary.allTransactions);

        return LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                TenaSpacing.gutter(constraints.maxWidth),
                TenaSpacing.xl,
                TenaSpacing.gutter(constraints.maxWidth),
                TenaSpacing.xxl,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Rangée d'en-tête : titre à gauche, sélecteur de période et
                  // action IA à droite. Sur téléphone, tout se réempile.
                  _dashboardHeader(context, constraints.maxWidth),

                  const SizedBox(height: TenaSpacing.xl),

                  _overviewCard(context, summary),

                  const SizedBox(height: TenaSpacing.lg),

                  _quickActions(),

                  const SizedBox(height: TenaSpacing.xl),

                  // Blocs dans l'ordre choisi (Préférences). Les alertes et la
                  // prévision n'apparaissent que si elles ont été gardées au
                  // questionnaire de démarrage.
                  for (final block in AppearanceService.instance.homeOrder)
                    ...switch (block) {
                      'alerts' when _showCard('alerts') => [
                          _alertsSection(summary),
                          const SizedBox(height: TenaSpacing.xl),
                        ],
                      'stats' => [
                          _statsGrid(context, summary),
                          const SizedBox(height: TenaSpacing.xl),
                        ],
                      'spending' when _showCard('spending') => [
                          _chartSection(context, summary, chart),
                          const SizedBox(height: TenaSpacing.xl),
                        ],
                      'forecast' when _showCard('forecast') => [
                          _forecastSection(summary),
                          const SizedBox(height: TenaSpacing.xl),
                        ],
                      'activity' => [
                          _bottomColumns(context, summary),
                          const SizedBox(height: TenaSpacing.xl),
                        ],
                      'assistant' => [
                        if (!AppearanceService.instance
                            .isHidden('IA KALIX (analyse locale)'))
                          _aiCard(context),
                      ],
                      _ => const <Widget>[],
                    },
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Raccourcis vers les quatre écrans utilisés au quotidien.
  Widget _quickActions() {
    const actions = [
      (label: 'Opérations', icon: Icons.swap_vert_rounded, page: 2),
      (label: 'Budget', icon: Icons.donut_large_rounded, page: 1),
      (label: 'Comptes', icon: Icons.account_balance_outlined, page: 21),
      (label: 'Objectifs', icon: Icons.flag_outlined, page: 4),
    ];
    // Un module retiré du menu disparaît aussi des raccourcis.
    final shown = [
      for (final action in actions)
        if (!AppearanceService.instance.isHidden(navTitles[action.page])) action
    ];
    return Row(
      children: [
        for (final (i, action) in shown.indexed) ...[
          if (i > 0) const SizedBox(width: TenaSpacing.sm),
          Expanded(
            child: Material(
              color: TenaColors.surface,
              shape: RoundedRectangleBorder(
                borderRadius: TenaRadius.lg,
                side: BorderSide(color: TenaColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => widget.onNavigate(action.page),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: TenaSpacing.md,
                    horizontal: TenaSpacing.xs,
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: TenaColors.gold.withValues(alpha: 0.12),
                        ),
                        child: Icon(action.icon,
                            size: 20, color: TenaColors.gold),
                      ),
                      const SizedBox(height: TenaSpacing.sm),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          action.label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: TenaColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Ce qu'il reste par jour d'ici la fin du mois en cours ; `null` pour un
  /// autre mois ou un solde nul ou négatif.
  String? _perDayHint(double net) {
    final now = DateTime.now();
    final month = widget.period.selectedMonth;
    if (net <= 0 || month.year != now.year || month.month != now.month) {
      return null;
    }
    final daysLeft = DateTime(now.year, now.month + 1, 0).day - now.day + 1;
    return 'Soit ${tenaMoney(net / daysLeft)} par jour jusqu’à la fin du mois.';
  }

  /// En-tête du tableau de bord : titre, période et accès rapide.
  ///
  /// Sur macOS, l'en-tête s'adapte à la largeur de la fenêtre :
  /// - Fenêtre étroite : tout en colonne
  /// - Fenêtre large : titre à gauche, contrôles à droite
  Widget _dashboardHeader(BuildContext context, double width) {
    final isCompact = width < 760;
    final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;

    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_firstName.isEmpty ? 'Bonjour' : 'Bonjour $_firstName',
            style: TenaLabels.title),
        const SizedBox(height: TenaSpacing.xs),
        Text('Voici la situation de ton budget.', style: TenaLabels.subtitle),
      ],
    );

    final controls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(child: _monthSelector(context)),
        const SizedBox(width: TenaSpacing.sm),
        Material(
          color: TenaColors.surface,
          borderRadius: TenaRadius.md,
          child: InkWell(
            onTap: () => widget.onNavigate(2),
            borderRadius: TenaRadius.md,
            child: Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: TenaRadius.md,
                border: Border.all(color: TenaColors.border),
              ),
              child: Icon(
                Icons.add_rounded,
                size: 22,
                color: TenaColors.gold,
                semanticLabel: 'Ajouter une opération',
              ),
            ),
          ),
        ),
      ],
    );

    // Sur macOS large, on affiche l'en-tête en ligne ; sinon en colonne
    if (isMacOS && !isCompact) {
      return Row(
        children: [
          Expanded(child: heading),
          const SizedBox(width: TenaSpacing.lg),
          controls,
        ],
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        heading,
        const SizedBox(height: TenaSpacing.md),
        controls,
      ],
    );
  }

  /// Budget global du mois. Revenus et dépenses sont déjà dans la carte du haut.
  Widget _statsGrid(BuildContext context, FinanceSummary summary) {
    final budget = _DashboardBudget.of(summary);
    return TenaStatCard(
      width: double.infinity,
      label: 'Budget global',
      value: budget.hasBudget ? tenaMoney(budget.remaining) : '—',
      icon: Icons.account_balance_wallet_outlined,
      valueColor: budget.overBudget ? TenaColors.danger : TenaColors.goldLight,
      hint: budget.hint,
      hintIsWarning: budget.overBudget,
    );
  }

  /// Zone d'alertes intelligentes.
  ///
  /// Les alertes proviennent de [NotificationRules] et portent donc sur des
  /// faits calculés, jamais sur des textes figés. La zone disparaît
  /// entièrement lorsqu'aucune alerte n'est justifiée.
  Widget _alertsSection(FinanceSummary summary) {
    final budget = _DashboardBudget.of(summary);

    final alerts = <_DashboardAlert>[
      if (budget.overBudget)
        _DashboardAlert(
          title: 'Budget global dépassé',
          message:
              'Tu as dépassé ton budget de ${tenaMoney(-budget.remaining)} '
              'ce mois-ci.',
          severity: NotificationSeverity.critical,
          pageIndex: 1,
        )
      else if (budget.hasBudget && budget.ratio >= 0.9)
        _DashboardAlert(
          title: 'Budget bientôt atteint',
          message:
              'Tu as consommé ${(budget.ratio * 100).round()} % de ton '
              'budget global.',
          severity: NotificationSeverity.warning,
          pageIndex: 1,
        ),
      if (summary.income > 0 && summary.balance < 0)
        _DashboardAlert(
          title: 'Solde négatif',
          message:
              'Tes dépenses dépassent tes revenus de '
              '${tenaMoney(-summary.balance)}.',
          severity: NotificationSeverity.critical,
          pageIndex: 2,
        ),
    ];

    if (alerts.isEmpty) return const SizedBox.shrink();

    return TenaCard(
      padding: const EdgeInsets.all(TenaSpacing.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.notifications_active_outlined,
                size: 16,
                color: TenaColors.gold,
              ),
              const SizedBox(width: TenaSpacing.sm),
              Expanded(
                child: Text('ALERTES', style: TenaLabels.overline),
              ),
              Text(
                '${alerts.length}',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: TenaColors.gold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.md),
          ...alerts.map(
            (alert) => Padding(
              padding: const EdgeInsets.only(bottom: TenaSpacing.sm),
              child: _AlertRow(
                alert: alert,
                onTap: () => widget.onNavigate(alert.pageIndex),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Section graphique, intégrée dans une carte unique.
  ///
  /// Sur macOS large, le graphique s'étend sur toute la largeur disponible ;
  /// sur étroit, il conserve son comportement par défaut.
  Widget _chartSection(
    BuildContext context,
    FinanceSummary summary,
    _DailyChart chart,
  ) {
    final hasData = chart.labels.isNotEmpty;

    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Revenus et dépenses',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              if (hasData)
                Text(
                  '${chart.labels.length} jour'
                  '${chart.labels.length > 1 ? 's' : ''}',
                  style: TextStyle(
                    fontSize: 12,
                    color: TenaColors.textTertiary,
                  ),
                ),
            ],
          ),
          const SizedBox(height: TenaSpacing.lg),
          if (hasData)
            FinanceChart(
              income: chart.income,
              expenses: chart.expenses,
              labels: chart.labels,
            )
          else
            const TenaEmptyState(
              icon: Icons.show_chart_rounded,
              title: 'Pas encore de données',
              message:
                  'Le graphique se remplira dès que tu enregistreras des '
                  'transactions sur ce mois.',
            ),
        ],
      ),
    );
  }

  /// Bas de page : objectifs à gauche, activité récente à droite.
  ///
  /// Sur macOS large (≥ 1200 px), on affiche en ligne ; sinon on empile.
  Widget _bottomColumns(BuildContext context, FinanceSummary summary) {
    final showGoals = _showCard('goals');
    final showActivity = _showCard('recent-transactions');
    if (!showGoals && !showActivity) return const SizedBox.shrink();

    return LayoutBuilder(
      builder: (context, constraints) {
        final isMacOS = Theme.of(context).platform == TargetPlatform.macOS;
        final wideEnough = constraints.maxWidth >= (isMacOS ? 1200 : 860);

        final goals = showGoals ? _goalsSection() : null;

        final activity = showActivity ? _recentSection(summary) : null;

        if (goals == null) return activity!;
        if (activity == null) return goals;

        if (!wideEnough) {
          return Column(
            children: [
              goals,
              const SizedBox(height: TenaSpacing.xl),
              activity,
            ],
          );
        }

        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(child: goals),
            const SizedBox(width: TenaSpacing.lg),
            Expanded(child: activity),
          ],
        );
      },
    );
  }

  /// Section « Prévisions de fin de mois » : extrapolation du mois
  /// sélectionné à partir de la moyenne journalière réellement constatée
  /// (même moteur que la page Statistiques, [StatisticsService.projectMonth]).
  /// Aucune projection n'est inventée pour un mois qui n'a pas commencé.
  Widget _forecastSection(FinanceSummary summary) {
    final projection = StatisticsService.projectMonth(
      month: widget.period.selectedMonth,
      incomeCents: Money.fromEuros(summary.income).cents,
      expenseCents: Money.fromEuros(summary.expenses).cents,
    );

    if (projection.status == ProjectionStatus.noData) {
      return const SizedBox.shrink();
    }

    final isRealized = projection.status == ProjectionStatus.realized;
    final projectedBalance = isRealized
        ? projection.balanceCents
        : projection.projectedBalanceCents;

    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Prévisions de fin de mois',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                ),
              ),
              Text(
                isRealized
                    ? 'Mois échu'
                    : '${projection.totalDays - projection.elapsedDays} j. restants',
                style: TextStyle(fontSize: 12, color: TenaColors.textTertiary),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.md),
          Row(
            children: [
              Expanded(
                child: _ForecastStat(
                  label: isRealized ? 'Dépenses réalisées' : 'Dépenses projetées',
                  value: tenaMoney(
                    Money.fromCents(
                      isRealized ? projection.expenseCents : projection.projectedExpenseCents,
                    ).euros,
                  ),
                  color: TenaColors.danger,
                ),
              ),
              const SizedBox(width: TenaSpacing.md),
              Expanded(
                child: _ForecastStat(
                  label: isRealized ? 'Solde réalisé' : 'Solde projeté',
                  value: tenaMoney(Money.fromCents(projectedBalance).euros),
                  color: projectedBalance >= 0 ? TenaColors.success : TenaColors.danger,
                ),
              ),
            ],
          ),
          if (!isRealized) ...[
            const SizedBox(height: TenaSpacing.sm),
            Text(
              'Extrapolation indicative sur la base des '
              '${projection.elapsedDays} jours déjà écoulés — non contractuelle.',
              style: TextStyle(fontSize: 11, color: TenaColors.textTertiary),
            ),
          ],
        ],
      ),
    );
  }

  /// Section « Objectifs » : aperçu des objectifs en cours.
  ///
  /// Les données proviennent de [GoalService] : aucun objectif n'est
  /// inventé, et la section n'affiche que l'état réel de l'épargne.
  Widget _goalsSection() {
    return TenaFutureSection(
      future: GoalService.getGoals(),
      title: 'Objectifs',
      icon: Icons.track_changes_outlined,
      emptyIcon: Icons.track_changes_outlined,
      emptyTitle: 'Aucun objectif',
      emptyMessage: 'Crée un objectif pour suivre ton épargne mois après mois.',
      emptyActionLabel: 'Créer un objectif',
      onEmptyAction: () => widget.onNavigate(4),
      builder: (context, goals) {
        if (goals.isEmpty) {
          return const TenaEmptyState(
            icon: Icons.track_changes_outlined,
            title: 'Aucun objectif',
            message:
                'Crée un objectif pour suivre ton épargne mois après mois.',
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('OBJECTIFS', style: TenaLabels.overline),
            const SizedBox(height: TenaSpacing.md),
            ...goals
                .take(3)
                .map(
                  (goal) => Padding(
                    padding: const EdgeInsets.only(bottom: TenaSpacing.md),
                    child: _GoalPreviewRow(
                      name: goal.name,
                      saved: goal.savedEuros,
                      target: goal.targetEuros,
                    ),
                  ),
                ),
            if (goals.length > 3)
              TextButton.icon(
                onPressed: () => widget.onNavigate(4),
                icon: const Icon(Icons.arrow_forward_rounded, size: 16),
                label: Text('Voir les ${goals.length} objectifs'),
              ),
          ],
        );
      },
    );
  }

  /// Section « Activité récente » : les dernières transactions du mois.
  Widget _recentSection(FinanceSummary summary) {
    final transactions = summary.recentTransactions;

    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('ACTIVITÉ RÉCENTE', style: TenaLabels.overline),
              ),
              if (transactions.isNotEmpty)
                TextButton(
                  onPressed: () => widget.onNavigate(2),
                  child: const Text('Tout voir'),
                ),
            ],
          ),
          const SizedBox(height: TenaSpacing.md),
          if (transactions.isEmpty)
            const TenaEmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'Aucune transaction',
              message:
                  'Les opérations du mois s\'afficheront ici dès ton premier '
                  'enregistrement.',
            )
          else
            ...transactions.asMap().entries.map(
              (entry) => Padding(
                padding: EdgeInsets.only(
                  bottom: entry.key == transactions.length - 1
                      ? 0
                      : TenaSpacing.md,
                ),
                child: _TransactionRow(transaction: entry.value),
              ),
            ),
        ],
      ),
    );
  }
}

/// Budget global ramené dans le tableau de bord.
///
/// Encapsule les calculs de reste et de dépassement, utilisés à la fois par la
/// grille de statistiques et par la zone d'alertes : sans cette classe, les
/// deux sections recalculaient le même ratio séparément.
class _DashboardBudget {
  final double budget;
  final double expenses;

  const _DashboardBudget({required this.budget, required this.expenses});

  /// Dernier budget global connu, mis à jour à chaque chargement par
  /// [_DashboardPageState] depuis [BudgetService].
  ///
  /// Le tableau de bord ne possède pas de stockage propre ; cette valeur lui
  /// est injectée plutôt que relue, afin de ne pas doubler les lectures de
  /// préférences à chaque reconstruction.
  static double lastKnown = 0;

  static _DashboardBudget of(FinanceSummary summary) {
    return _DashboardBudget(budget: lastKnown, expenses: summary.expenses);
  }

  bool get hasBudget => budget > 0;

  double get remaining => budget - expenses;

  bool get overBudget => hasBudget && remaining < 0;

  double get ratio => hasBudget ? expenses / budget : 0;

  String get hint {
    if (!hasBudget) return 'Aucun budget défini';

    if (overBudget) return 'Dépassement de ${tenaMoney(-remaining)}';

    return 'Il reste ${tenaMoney(remaining)}';
  }
}

/// Alerte affichée dans la zone d'alertes du tableau de bord.
class _DashboardAlert {
  final String title;
  final String message;
  final NotificationSeverity severity;
  final int pageIndex;

  const _DashboardAlert({
    required this.title,
    required this.message,
    required this.severity,
    required this.pageIndex,
  });

  Color get color {
    switch (severity) {
      case NotificationSeverity.info:
        return TenaColors.info;
      case NotificationSeverity.warning:
        return const Color(0xFFFBBF24);
      case NotificationSeverity.critical:
        return TenaColors.danger;
    }
  }

  IconData get icon {
    switch (severity) {
      case NotificationSeverity.info:
        return Icons.info_outline_rounded;
      case NotificationSeverity.warning:
        return Icons.warning_amber_rounded;
      case NotificationSeverity.critical:
        return Icons.error_outline_rounded;
    }
  }
}

/// Ligne d'alerte cliquable : redirige vers le module concerne.
class _AlertRow extends StatelessWidget {
  final _DashboardAlert alert;
  final VoidCallback onTap;

  const _AlertRow({required this.alert, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: alert.color.withValues(alpha: 0.07),
      borderRadius: TenaRadius.md,
      child: InkWell(
        onTap: onTap,
        borderRadius: TenaRadius.md,
        child: Container(
          padding: const EdgeInsets.all(TenaSpacing.md),
          decoration: BoxDecoration(
            borderRadius: TenaRadius.md,
            border: Border(left: BorderSide(color: alert.color, width: 3)),
          ),
          child: Row(
            children: [
              Icon(alert.icon, size: 17, color: alert.color),
              const SizedBox(width: TenaSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      alert.title,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      PrivacyService.mask(alert.message),
                      style: TextStyle(
                        fontSize: 12,
                        color: TenaColors.textSecondary,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: TenaColors.textTertiary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Apercu d'un objectif dans le tableau de bord.
/// Une statistique compacte (libellé + montant) de la section prévisions.
class _ForecastStat extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _ForecastStat({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 12, color: TenaColors.textSecondary),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: color),
          ),
        ),
      ],
    );
  }
}

class _GoalPreviewRow extends StatelessWidget {
  final String name;
  final double saved;
  final double target;

  const _GoalPreviewRow({
    required this.name,
    required this.saved,
    required this.target,
  });

  @override
  Widget build(BuildContext context) {
    final reached = target > 0 && saved >= target;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Text(
              reached
                  ? 'Atteint'
                  : '${tenaMoney(saved)} / ${tenaMoney(target)}',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: reached ? TenaColors.success : TenaColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: TenaSpacing.sm),
        TenaProgressBar(value: saved, total: target, height: 7),
      ],
    );
  }
}

/// Ligne de transaction du tableau de bord.
class _TransactionRow extends StatelessWidget {
  final Transaction transaction;

  const _TransactionRow({required this.transaction});

  @override
  Widget build(BuildContext context) {
    final isIncome = transaction.type == TransactionType.income;

    return TenaTransactionRow(
      title: transaction.description.isEmpty
          ? transaction.category
          : transaction.description,
      subtitle: transaction.category,
      amount: tenaMoney(transaction.amount),
      isIncome: isIncome,
      trailingDate:
          '${transaction.date.day.toString().padLeft(2, '0')}/'
          '${transaction.date.month.toString().padLeft(2, '0')}',
    );
  }
}

///
/// Isolé pour que les deux flèches partagent exactement le même rendu et la
/// même zone tactile.
class _MonthArrow extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  const _MonthArrow({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: TenaColors.surfaceRaised,
      borderRadius: TenaRadius.md,
      child: InkWell(
        onTap: onPressed,
        borderRadius: TenaRadius.md,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            // Zone tactile confortable, sans dépasser la hauteur de la carte.
            width: 44,
            height: 40,
            child: Icon(icon,
                size: 22, color: TenaColors.gold, semanticLabel: tooltip),
          ),
        ),
      ),
    );
  }
}

class _OverviewMiniStat extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;

  const _OverviewMiniStat({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: TenaColors.textSecondary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            value,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: TenaColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
        ),
      ],
    );
  }
}

class _DailyTotals {
  double income = 0;
  double expenses = 0;
}

class _DailyChart {
  final List<String> labels;
  final List<FlSpot> income;
  final List<FlSpot> expenses;

  const _DailyChart({
    required this.labels,
    required this.income,
    required this.expenses,
  });
}

import '../widgets/install_guide.dart';
import '../models/nav_index.dart';
import 'package:flutter/foundation.dart';
import '../services/system_bridge.dart';
import '../services/update_check.dart';
import '../ui/user_error.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart' show databaseFactory;

import '../app_info.dart';
import 'category_rules_page.dart';
import 'wifi_transfer_page.dart';
import 'onboarding_page.dart';
import '../services/spending_cap_service.dart';
import '../services/auto_backup_service.dart';
import '../services/app_scope.dart';
import '../services/appearance_service.dart';
import '../services/notification_service.dart';
import '../services/payment_service.dart';
import '../services/security_service.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';
import '../core/platform_info.dart';

/// Paramètres réels de l'application.
///
/// Chaque réglage affiché ici produit un effet vérifiable :
/// - apparence : thème, taille du texte et animations sont appliqués
///   immédiatement par `AppearanceService` ;
/// - sécurité : l'état du verrouillage est lu depuis `SecurityService` ;
/// - données : le dossier réel utilisé par l'application est affiché et peut
///   être ouvert/copié ;
/// - offre : l'état de paiement est lu depuis `PaymentService`, sans jamais
///   simuler un abonnement actif.
///
/// Les fonctions non branchées (notifications système, synchronisation,
/// paiement) sont annoncées comme telles au lieu d'être présentées comme
/// opérationnelles.
class SettingsPage extends StatefulWidget {
  /// Navigation vers un module (index de la barre latérale).
  final void Function(int pageIndex)? onNavigate;

  /// Demande au shell de verrouiller immédiatement l'application.
  final VoidCallback? onLockRequested;

  const SettingsPage({
    super.key,
    this.onNavigate,
    this.onLockRequested,
  });

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  bool _loading = true;
  bool _hasLock = false;
  Set<NotificationKind> _mutedKinds = {};
  AlertProfile _profile = AlertProfile.all;
  bool _blockingCaps = false;
  bool _autoBackup = true;
  String? _dataPath;
  String? _databasePath;

  /// Valeur temporaire du curseur de taille pendant le glissement : évite
  /// d'écrire dans les préférences à chaque pixel parcouru.
  double? _scalePreview;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    var hasLock = false;

    try {
      hasLock = await SecurityService().hasLock();
    } catch (_) {
      hasLock = false;
    }

    var mutedKinds = <NotificationKind>{};

    try {
      mutedKinds = await NotificationService.mutedKinds();
    } catch (_) {
      mutedKinds = {};
    }

    var profile = AlertProfile.all;
    try {
      profile = await NotificationService.profile();
    } catch (_) {}

    var autoBackup = true;
    try {
      autoBackup =
          await AutoBackupService.isEnabled(userId: AppScope.activeUserId);
    } catch (_) {}

    var blockingCaps = false;
    try {
      blockingCaps =
          await SpendingCapService.isEnabled(userId: AppScope.activeUserId);
    } catch (_) {}

    String? dataPath;

    try {
      final dir = await getApplicationSupportDirectory();
      await dir.create(recursive: true);
      dataPath = dir.path;
    } catch (_) {
      dataPath = null;
    }

    String? databasePath;

    try {
      final dir = await databaseFactory.getDatabasesPath();
      databasePath = p.join(dir, 'kalix.db');
    } catch (_) {
      databasePath = null;
    }

    if (!mounted) return;

    setState(() {
      _hasLock = hasLock;
      _mutedKinds = mutedKinds;
      _profile = profile;
      _blockingCaps = blockingCaps;
      _autoBackup = autoBackup;
      _dataPath = dataPath;
      _databasePath = databasePath;
      _loading = false;
    });
  }

  void _open(int pageIndex) {
    widget.onNavigate?.call(pageIndex);
  }

  Future<void> _openFolder(String? path) async {
    if (path == null) return;

    try {
      if (PlatformInfo.isWindows) {
        await Process.start('explorer.exe', [path]);
      } else if (PlatformInfo.isMacOS) {
        await Process.start('open', [path]);
      } else {
        await Process.start('xdg-open', [path]);
      }
    } catch (error) {
      if (!mounted) return;
      tenaShowSnack(
        context,
        'Impossible d’ouvrir le dossier : ${userError(error)}',
        error: true,
      );
    }
  }

  Future<void> _copyPath(String? path) async {
    if (path == null) return;

    await Clipboard.setData(ClipboardData(text: path));
    if (!mounted) return;
    tenaShowSnack(context, 'Chemin copié.');
  }

  Future<void> _copyDiagnostics() async {
    final report = StringBuffer()
      ..writeln('$tenaAppName $tenaVersionLabel')
      ..writeln('Plateforme : ${PlatformInfo.name}')
      ..writeln('Dossier de support : ${_dataPath ?? 'inconnu'}')
      ..writeln('Base de données : ${_databasePath ?? 'inconnue'}')
      ..writeln('Verrouillage configuré : ${_hasLock ? 'oui' : 'non'}')
      ..writeln('Mode démonstration : '
          '${PaymentService.instance.isDemoMode ? 'oui' : 'non'}');

    await Clipboard.setData(ClipboardData(text: report.toString()));
    if (!mounted) return;
    tenaShowSnack(context, 'Diagnostic copié (aucune donnée financière).');
  }

  @override
  Widget build(BuildContext context) {
    final appearance = AppearanceService.instance;
    final payment = PaymentService.instance;

    return Scaffold(
      appBar: AppBar(title: const Text('Paramètres')),
      body: AnimatedBuilder(
        animation: Listenable.merge([appearance, payment]),
        builder: (context, _) {
          if (_loading) {
            return const Center(child: CircularProgressIndicator());
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 860),
              child: ListView(
                padding: const EdgeInsets.all(TenaSpacing.lg),
                children: [
                  const Text(
                    'Réglages locaux',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.xs),
                  Text(
                    'Tes données restent sur cet appareil, sauf si tu actives '
                    'toi-même une fonction en ligne ou un transfert.',
                    style: TextStyle(
                      fontSize: 13,
                      color: TenaColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: TenaSpacing.xl),
                  _sectionTitle(
                    icon: Icons.palette_outlined,
                    title: 'Apparence',
                    subtitle: 'Appliqué immédiatement à toute l’application.',
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  _appearanceCard(appearance),
                  const SizedBox(height: TenaSpacing.xl),
                  _sectionTitle(
                    icon: Icons.shield_outlined,
                    title: 'Sécurité et confidentialité',
                    subtitle: 'Protection locale de l’accès aux données.',
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  _securityCard(),
                  const SizedBox(height: TenaSpacing.xl),
                  _sectionTitle(
                    icon: Icons.notifications_outlined,
                    title: 'Alertes',
                    subtitle: 'Choisis ce que KALIX te signale dans l’application.',
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  _alertsCard(),
                  const SizedBox(height: TenaSpacing.xl),
                  _sectionTitle(
                    icon: Icons.storage_outlined,
                    title: 'Données et sauvegardes',
                    subtitle: 'Fichiers locaux, exports et restauration.',
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  _dataCard(),
                  const SizedBox(height: TenaSpacing.xl),
                  _sectionTitle(
                    icon: Icons.workspace_premium_outlined,
                    title: 'Offre et licence',
                    subtitle: 'État réel de l’abonnement sur cette installation.',
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  _licenceCard(payment),
                  const SizedBox(height: TenaSpacing.xl),
                  _sectionTitle(
                    icon: Icons.info_outline,
                    title: 'À propos',
                    subtitle: 'Version, licences et diagnostic.',
                  ),
                  const SizedBox(height: TenaSpacing.md),
                  _aboutCard(),
                  const SizedBox(height: TenaSpacing.xxl),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _sectionTitle({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 16, color: TenaColors.gold),
            const SizedBox(width: TenaSpacing.sm),
            Text(title.toUpperCase(), style: TenaLabels.overline),
          ],
        ),
        const SizedBox(height: TenaSpacing.xs),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.2,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          subtitle,
          style: TextStyle(
            fontSize: 12.5,
            color: TenaColors.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _appearanceCard(AppearanceService appearance) {
    final scale = _scalePreview ?? appearance.textScale;

    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Thème',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: TenaSpacing.xs),
          Text(
            'Sombre par défaut, clair pour les environnements lumineux.',
            style: TextStyle(fontSize: 12.5, color: TenaColors.textSecondary),
          ),
          const SizedBox(height: TenaSpacing.md),
          Wrap(
            spacing: TenaSpacing.sm,
            runSpacing: TenaSpacing.sm,
            children: [
              _themeChoice(
                appearance,
                mode: ThemeMode.system,
                label: 'Système',
                icon: Icons.brightness_auto_outlined,
              ),
              _themeChoice(
                appearance,
                mode: ThemeMode.dark,
                label: 'Sombre',
                icon: Icons.dark_mode_outlined,
              ),
              _themeChoice(
                appearance,
                mode: ThemeMode.light,
                label: 'Clair',
                icon: Icons.light_mode_outlined,
              ),
            ],
          ),
          const Divider(height: TenaSpacing.xxl),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Taille du texte',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              Text(
                '${(scale * 100).round()} %',
                style: TextStyle(
                  fontSize: 12.5,
                  color: TenaColors.gold,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Slider(
            value: scale,
            min: 0.85,
            max: 1.35,
            divisions: 10,
            label: '${(scale * 100).round()} %',
            onChanged: (value) => setState(() => _scalePreview = value),
            onChangeEnd: (value) async {
              await appearance.setTextScale(value);
              if (mounted) setState(() => _scalePreview = null);
            },
          ),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Réduire les animations',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              Switch(
                value: appearance.reduceMotion,
                onChanged: appearance.setReduceMotion,
              ),
            ],
          ),
          Text(
            'Désactive les transitions et les animations non essentielles.',
            style: TextStyle(fontSize: 12.5, color: TenaColors.textSecondary),
          ),
        ],
      ),
    );
  }

  Widget _themeChoice(
    AppearanceService appearance, {
    required ThemeMode mode,
    required String label,
    required IconData icon,
  }) {
    final selected = appearance.themeMode == mode;

    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? TenaColors.gold : TenaColors.textSecondary,
      ),
      label: Text(label),
      selected: selected,
      onSelected: (_) => appearance.setThemeMode(mode),
      selectedColor: TenaColors.gold.withValues(alpha: 0.16),
      backgroundColor: TenaColors.surfaceRaised,
      side: BorderSide(
        color: selected
            ? TenaColors.gold.withValues(alpha: 0.45)
            : TenaColors.border,
      ),
      labelStyle: TextStyle(
        fontSize: 12.5,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? TenaColors.gold : TenaColors.textSecondary,
      ),
      shape: RoundedRectangleBorder(borderRadius: TenaRadius.sm),
    );
  }

  Widget _securityCard() {
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                _hasLock ? Icons.lock_rounded : Icons.lock_open_rounded,
                size: 18,
                color: _hasLock ? TenaColors.success : TenaColors.textTertiary,
              ),
              const SizedBox(width: TenaSpacing.sm),
              Expanded(
                child: Text(
                  _hasLock
                      ? 'Verrouillage activé sur cet appareil'
                      : 'Aucun verrouillage configuré',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            _hasLock
                ? 'Un code ou la biométrie est demandé à l’ouverture et à la '
                    'reprise de l’application.'
                : 'Configure un code PIN ou la biométrie pour empêcher '
                    'l’accès aux données si l’appareil est déverrouillé.',
            style: TextStyle(
              fontSize: 12.5,
              color: TenaColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          Wrap(
            spacing: TenaSpacing.sm,
            runSpacing: TenaSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => _open(navIndex('Sécurité')),
                icon: const Icon(Icons.shield_outlined, size: 17),
                label: Text(_hasLock ? 'Gérer la sécurité' : 'Configurer'),
              ),
              if (_hasLock && widget.onLockRequested != null)
                FilledButton.icon(
                  onPressed: widget.onLockRequested,
                  icon: const Icon(Icons.lock_outline_rounded, size: 17),
                  label: const Text('Verrouiller maintenant'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _alertsCard() {
    return TenaCard(
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            SegmentedButton<AlertProfile>(
              showSelectedIcon: false,
              segments: [
                for (final p in AlertProfile.values)
                  ButtonSegment(value: p, label: Text(p.label)),
              ],
              selected: {_profile},
              onSelectionChanged: (s) async {
                await NotificationService.setProfile(s.first);
                if (mounted) setState(() => _profile = s.first);
              },
            ),
            Text(_profile.detail),
            for (final kind in NotificationKind.values)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(kind.label),
                value: !_mutedKinds.contains(kind),
                onChanged: (enabled) async {
                  await NotificationService.setKindEnabled(kind, enabled);
                  final muted = await NotificationService.mutedKinds();
                  if (mounted) setState(() => _mutedKinds = muted);
                },
              ),
            if (SystemBridge.canNotify) const _DeviceAlertsSwitch(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.auto_fix_high_rounded),
              title: const Text('Refaire le questionnaire'),
              subtitle: const Text('Prénom, salaire, plafond, priorités.'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (route) => OnboardingPage(
                    onComplete: () => Navigator.of(route).pop(),
                  ),
                ),
              ),
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.sync_rounded),
              title: const Text('Synchro Mac ↔ téléphone'),
              subtitle: const Text(
                'Lier deux appareils sur le même Wi-Fi.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const WifiTransferPage()),
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Sauvegarde automatique'),
              subtitle: const Text(
                'Une par jour à l’ouverture, les 7 dernières gardées sur cet '
                'appareil. Ne remplace pas une copie ailleurs.',
              ),
              value: _autoBackup,
              onChanged: (enabled) async {
                await AutoBackupService.setEnabled(enabled,
                    userId: AppScope.activeUserId);
                if (mounted) setState(() => _autoBackup = enabled);
              },
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bloquer au-delà d’un plafond'),
              subtitle: const Text(
                'Refuse une dépense saisie à la main si elle dépasse un plafond '
                'semaine ou année. Les imports ne sont pas bloqués.',
              ),
              value: _blockingCaps,
              onChanged: (enabled) async {
                await SpendingCapService.setEnabled(enabled,
                    userId: AppScope.activeUserId);
                if (mounted) setState(() => _blockingCaps = enabled);
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _dataCard() {
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Emplacements réels sur cet appareil',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: TenaSpacing.xs),
          Text(
            'Les montants, libellés et autres champs sensibles sont chiffrés ; '
            'le fichier de base ne l’est pas en entier. Le dossier de support '
            'reçoit les documents, exports et sauvegardes locales.',
            style: TextStyle(
              fontSize: 12.5,
              color: TenaColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          _pathBlock(
            label: 'Base de données',
            path: _databasePath,
            icon: Icons.storage_outlined,
          ),
          const SizedBox(height: TenaSpacing.md),
          _pathBlock(
            label: 'Dossier de support',
            path: _dataPath,
            icon: Icons.folder_outlined,
          ),
          const Divider(height: TenaSpacing.xxl),
          const Text(
            'Sauvegardes et restauration',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: TenaSpacing.xs),
          Text(
            'Crée une copie chiffrée locale ou portable (protégée par une '
            'phrase de passe), et restaure-la en cas de besoin.',
            style: TextStyle(
              fontSize: 12.5,
              color: TenaColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: () => _open(navIndex('Sauvegardes')),
              icon: const Icon(Icons.backup_outlined, size: 17),
              label: const Text('Gérer les sauvegardes'),
            ),
          ),
          const Divider(height: TenaSpacing.xxl),
          const Text(
            'Modules et profil',
            style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
          ),
          const SizedBox(height: TenaSpacing.sm),
          Wrap(
            spacing: TenaSpacing.sm,
            runSpacing: TenaSpacing.sm,
            children: [
              _moduleChip('Mon profil', Icons.person_outline_rounded,
                  navIndex('Mon profil')),
              _moduleChip('Catégories', Icons.category_outlined, 3),
              _moduleChip('Transactions', Icons.swap_vert_rounded, 2),
              _moduleChip('Patrimoine', Icons.account_balance_outlined, 6),
              _moduleChip('Notifications', Icons.notifications_none, 11),
              _moduleActionChip(
                'Règles d’automatisation',
                Icons.auto_awesome_outlined,
                () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CategoryRulesPage()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _pathBlock({
    required String label,
    required String? path,
    required IconData icon,
  }) {
    final folder = path == null ? null : (path.endsWith('.db') ? p.dirname(path) : path);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 15, color: TenaColors.textTertiary),
            const SizedBox(width: TenaSpacing.sm),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: TenaColors.textSecondary,
              ),
            ),
          ],
        ),
        const SizedBox(height: TenaSpacing.xs),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(TenaSpacing.md),
          decoration: BoxDecoration(
            color: TenaColors.background,
            borderRadius: TenaRadius.sm,
            border: Border.all(color: TenaColors.border),
          ),
          child: SelectableText(
            path ?? 'Indisponible sur cette plateforme.',
            style: TextStyle(
              fontSize: 12,
              color: TenaColors.textSecondary,
              fontFamily: 'monospace',
            ),
          ),
        ),
        const SizedBox(height: TenaSpacing.xs),
        Wrap(
          spacing: TenaSpacing.sm,
          runSpacing: TenaSpacing.sm,
          children: [
            TextButton.icon(
              onPressed: folder == null ? null : () => _openFolder(folder),
              icon: const Icon(Icons.folder_open_outlined, size: 17),
              label: const Text('Ouvrir le dossier'),
            ),
            TextButton.icon(
              onPressed: path == null ? null : () => _copyPath(path),
              icon: const Icon(Icons.copy_rounded, size: 17),
              label: const Text('Copier le chemin'),
            ),
          ],
        ),
      ],
    );
  }

  Widget _moduleChip(String label, IconData icon, int pageIndex) {
    return _moduleActionChip(label, icon, () => _open(pageIndex));
  }

  Widget _moduleActionChip(String label, IconData icon, VoidCallback onPressed) {
    return ActionChip(
      avatar: Icon(icon, size: 16, color: TenaColors.gold),
      label: Text(label),
      onPressed: onPressed,
      backgroundColor: TenaColors.surfaceRaised,
      side: BorderSide(color: TenaColors.border),
      labelStyle: TextStyle(
        fontSize: 12.5,
        color: TenaColors.textPrimary,
      ),
      shape: RoundedRectangleBorder(borderRadius: TenaRadius.sm),
    );
  }

  Widget _licenceCard(PaymentService payment) {
    final status = payment.status;

    late final String label;
    late final Color color;

    switch (status) {
      case PaymentStatus.verified:
        label = 'Abonnement vérifié';
        color = TenaColors.success;
      case PaymentStatus.pendingVerification:
        label = 'Vérification en attente';
        color = TenaColors.gold;
      case PaymentStatus.demo:
        label = payment.isDemoMode
            ? 'Mode démonstration (développement)'
            : 'Démonstration désactivée en production';
        color = TenaColors.gold;
      case PaymentStatus.unverified:
        label = 'Aucune offre activée';
        color = TenaColors.textTertiary;
    }

    return TenaCard(
      highlighted: payment.isPremiumUnlocked,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.workspace_premium_outlined, size: 18, color: color),
              const SizedBox(width: TenaSpacing.sm),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            switch (status) {
              PaymentStatus.verified =>
                'Le paiement a été confirmé. Les fonctions correspondantes '
                    'sont déverrouillées sur cet appareil.',
              PaymentStatus.pendingVerification =>
                'La vérification serveur n’a pas encore abouti. Aucun accès '
                    'n’est débloqué tant qu’elle n’est pas confirmée.',
              PaymentStatus.demo =>
                'Cet état existe uniquement en développement et ne débloque '
                    'jamais un build de production.',
              PaymentStatus.unverified =>
                'Le paiement en ligne n’est pas configuré sur cette '
                    'installation. Aucun abonnement n’est simulé ni facturé.',
            },
            style: TextStyle(
              fontSize: 12.5,
              color: TenaColors.textSecondary,
              height: 1.4,
            ),
          ),
          if (payment.isDemoMode) ...[
            const SizedBox(height: TenaSpacing.md),
            OutlinedButton.icon(
              onPressed: () async {
                await payment.disableDemoMode();
                if (!mounted) return;
                tenaShowSnack(context, 'Mode démonstration désactivé.');
              },
              icon: const Icon(Icons.restart_alt_rounded, size: 17),
              label: const Text('Quitter la démonstration'),
            ),
          ],
        ],
      ),
    );
  }

  Widget _aboutCard() {
    return TenaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: TenaColors.gold.withValues(alpha: 0.12),
                  borderRadius: TenaRadius.md,
                  border: Border.all(
                    color: TenaColors.gold.withValues(alpha: 0.25),
                  ),
                ),
                child: ClipRRect(
                  borderRadius: TenaRadius.md,
                  child: Image.asset(
                    'assets/kalix_prism.png',
                    fit: BoxFit.cover,
                    excludeFromSemantics: true,
                  ),
                ),
              ),
              const SizedBox(width: TenaSpacing.md),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tenaAppName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                    ),
                  ),
                  Text(
                    'Version $tenaVersionLabel',
                    style: TextStyle(
                      fontSize: 12.5,
                      color: TenaColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.md),
          Text(
            'Application de gestion financière personnelle, locale et hors '
            'ligne. Les montants sont stockés en centimes entiers et les '
            'données sensibles sont chiffrées au repos.',
            style: TextStyle(
              fontSize: 12.5,
              color: TenaColors.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: TenaSpacing.md),
          Wrap(
            spacing: TenaSpacing.sm,
            runSpacing: TenaSpacing.sm,
            children: [
              OutlinedButton.icon(
                onPressed: () => showInstallGuide(context),
                icon: const Icon(Icons.install_desktop_rounded, size: 17),
                label: const Text('Installer sur un autre appareil'),
              ),
              if (!kIsWeb)
                OutlinedButton.icon(
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final answer = await UpdateCheck.run(tenaAppVersion);
                    messenger.showSnackBar(SnackBar(content: Text(answer)));
                  },
                  icon: const Icon(Icons.system_update_alt, size: 17),
                  label: const Text('Vérifier les mises à jour (GitHub)'),
                ),
              OutlinedButton.icon(
                onPressed: () => showLicensePage(
                  context: context,
                  applicationName: tenaAppName,
                  applicationVersion: tenaVersionLabel,
                ),
                icon: const Icon(Icons.description_outlined, size: 17),
                label: const Text('Licences open source'),
              ),
              TextButton.icon(
                onPressed: _copyDiagnostics,
                icon: const Icon(Icons.bug_report_outlined, size: 17),
                label: const Text('Copier le diagnostic'),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            'Le diagnostic copié ne contient aucun montant, transaction ou '
            'donnée personnelle.',
            style: TextStyle(fontSize: 11.5, color: TenaColors.textTertiary),
          ),
        ],
      ),
    );
  }
}

/// Notifications du système : coupées tant que la personne ne les demande pas.
class _DeviceAlertsSwitch extends StatefulWidget {
  const _DeviceAlertsSwitch();

  @override
  State<_DeviceAlertsSwitch> createState() => _DeviceAlertsSwitchState();
}

class _DeviceAlertsSwitchState extends State<_DeviceAlertsSwitch> {
  bool _on = false;

  @override
  void initState() {
    super.initState();
    SystemBridge.alertsEnabled().then((v) {
      if (mounted) setState(() => _on = v);
    });
  }

  @override
  Widget build(BuildContext context) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('Notifications sur cet appareil'),
        subtitle: const Text(
            'Sans montant. Calculées quand KALIX est ouvert ou mis de côté.'),
        value: _on,
        onChanged: (wanted) async {
          final messenger = ScaffoldMessenger.of(context);
          final got = await SystemBridge.setAlertsEnabled(wanted);
          if (mounted) setState(() => _on = got);
          if (wanted && !got) {
            messenger.showSnackBar(const SnackBar(
                content: Text('Notifications refusées par le système.')));
          }
        },
      );
}

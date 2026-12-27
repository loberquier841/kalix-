// AI page implementation for KALIX
import '../models/money.dart';
import 'package:kalix/services/privacy_service.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'; // Clipboard
import 'package:kalix/models/ai_conversation.dart'; // shared model definitions
import 'package:kalix/services/ai_conversation_service.dart';

import '../models/ai/ai_model_status.dart';
import '../services/ai/local_ai_service.dart';
import '../services/ai_analysis_service.dart';
import '../services/ai_provider.dart';
import '../services/insight_service.dart';
import '../services/app_scope.dart';
import '../services/budget_service.dart';
import '../services/database_service.dart';
import '../services/gemini_ai_provider.dart';
import '../services/ollama_ai_provider.dart';
import '../core/platform_info.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import '../models/transaction.dart';
import '../state/period_state.dart';
import '../theme/tena_theme.dart';
import '../widgets/tena_card.dart';
import '../extensions/date_time_extension.dart';

/// KALIX IA page – local financial analysis and chat.
class AiPage extends StatefulWidget {
  final PeriodState period;
  final void Function(int index) onNavigate;

  const AiPage({
    super.key,
    required this.period,
    required this.onNavigate,
  });

  @override
  State<AiPage> createState() => _AiPageState();
}

class _AiPageState extends State<AiPage> {
  // Analysis state
  AiAnalysis? _analysis;
  List<Transaction> _monthTransactions = const [];
  bool _loading = true;

  // Conversation state
  List<AiConversation> _conversations = [];
  String? _currentConversationId;
  List<AiChatMessage> _history = [];
  static const int _recentMessages = 2;
  bool _showOlder = false;

  static String _hour(int timestamp) {
    final d = DateTime.fromMillisecondsSinceEpoch(timestamp);
    return '${d.hour.toString().padLeft(2, '0')}:'
        '${d.minute.toString().padLeft(2, '0')}';
  }
  bool _sending = false;
  AiProviderSettings _settings = const AiProviderSettings(
    provider: 'none',
    model: GeminiAiProvider.defaultModel,
    apiKeyConfigured: false,
    consentGiven: false,
    baseUrl: GeminiAiProvider.defaultBaseUrl,
  );
  final TextEditingController _chatController = TextEditingController();

  /// Modèle Ollama choisi sur cet ordinateur ; `null` = désactivé.
  String? _ollamaModel;
  List<String> _ollamaModels = const [];
  static const String _ollamaPref = 'ai.ollama.model';

  /// Service d'IA locale (outils financiers contrôlés, modèle optionnel).
  final LocalAiService _localAi = LocalAiService.instance;

  /// État du modèle local (non installé / téléchargement / prêt / erreur).
  AiModelInfo _localModel = const AiModelInfo(
    id: 'qwen-0.6b',
    displayName: 'Qwen 0.6B',
    status: AiModelStatus.notInstalled,
  );
  StreamSubscription<AiModelInfo>? _localModelSubscription;

  /// Hypothèse du simulateur de budget : part de la marge détectée que la
  /// personne souhaite viser. Aucune donnée n'est modifiée par ce curseur.
  int _savingsTargetPercent = 10;

  /// Quand aucun fournisseur distant n'est configuré, l'IA locale est utilisée.
  bool get _useLocalModel => !_settings.isRemoteEnabled;

  @override
  void initState() {
    super.initState();
    widget.period.addListener(_onPeriodChanged);
    _initialize();
  }

  @override
  void dispose() {
    widget.period.removeListener(_onPeriodChanged);
    _chatController.dispose();
    _localModelSubscription?.cancel();
    _localAi.dispose();
    super.dispose();
  }

  Future<void> _initialize() async {
    await AiConversationService.migrateLegacyIfNeeded();
    await _loadConversations();
    if (_conversations.isEmpty) {
      final id = await AiConversationService.createConversation('Nouvelle conversation');
      await _loadConversations();
      await _selectConversation(id);
    } else {
      await _selectConversation(_conversations.first.id);
    }
    await _load();
    try {
      final settings = await AiProviderFactory.currentSettings();
      if (!mounted) return;
      setState(() => _settings = settings);
    } catch (_) {
      // Préférences indisponibles : on conserve l'état local par défaut.
    }

    if (PlatformInfo.isMacOS) unawaited(_loadOllama());

    // État du modèle local.
    _localModel = _localAi.model;
    _localModelSubscription = _localAi.statusStream.listen((info) {
      if (!mounted) return;
      setState(() => _localModel = info);
    });
  }

  Future<void> _loadOllama() async {
    final models = await OllamaAiProvider.installedModels();
    final saved = (await SharedPreferences.getInstance()).getString(_ollamaPref);
    if (!mounted) return;
    setState(() {
      _ollamaModels = models;
      _ollamaModel = models.contains(saved) ? saved : null;
    });
  }

  Future<void> _selectOllama(String? model) async {
    final prefs = await SharedPreferences.getInstance();
    if (model == null) {
      await prefs.remove(_ollamaPref);
    } else {
      await prefs.setString(_ollamaPref, model);
    }
    if (mounted) setState(() => _ollamaModel = model);
  }

  /// Chiffres du mois transmis au modèle local : totaux et catégories
  /// seulement, aucun libellé de transaction.
  String _financialContext() {
    final month = widget.period.selectedMonth;
    final txs = _monthTransactions.where(
        (t) => t.date.year == month.year && t.date.month == month.month);
    var income = 0, expenses = 0;
    final byCategory = <String, int>{};
    for (final t in txs) {
      switch (t.type) {
        case TransactionType.income:
          income += t.amountCents.abs();
        case TransactionType.expense:
          expenses += t.amountCents.abs();
          byCategory[t.category] = (byCategory[t.category] ?? 0) + t.amountCents.abs();
        case TransactionType.refund:
          expenses -= t.amountCents.abs();
          byCategory[t.category] = (byCategory[t.category] ?? 0) - t.amountCents.abs();
        default:
          break;
      }
    }
    String euros(int cents) => PrivacyService.mask('${(cents / 100).toStringAsFixed(2)} ${Money.symbol}');
    return [
      'Mois analysé : ${month.month}/${month.year}',
      'Revenus : ${euros(income)}',
      'Dépenses (remboursements déduits) : ${euros(expenses)}',
      'Reste : ${euros(income - expenses)}',
      for (final e in byCategory.entries) 'Dépenses ${e.key} : ${euros(e.value)}',
    ].join('\n');
  }

  Future<void> _loadConversations() async {
    final convMaps = await AiConversationService.getAllConversations();
    setState(() {
      _conversations = convMaps.map((m) => AiConversation.fromMap(m)).toList();
    });
  }

  Future<void> _selectConversation(String id) async {
    final msgs = await AiConversationService.loadMessages(id);
    setState(() {
      _currentConversationId = id;
      _history = msgs;
    });
  }

  Future<void> _renameConversation(AiConversation conv) async {
    final controller = TextEditingController(text: conv.title);
    final newTitle = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Renommer la conversation'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Titre'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Renommer'),
          ),
        ],
      ),
    );
    if (newTitle != null && newTitle.isNotEmpty) {
      await AiConversationService.renameConversation(conv.id, newTitle);
      await _loadConversations();
    }
  }

  Future<void> _deleteConversation(AiConversation conv) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer la conversation'),
        content: Text('Veux-tu vraiment supprimer "${conv.title}" ? Cette action est irréversible.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Annuler')),
          ElevatedButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Supprimer')),
        ],
      ),
    );
    if (confirm == true) {
      await AiConversationService.deleteConversation(conv.id);
      await _loadConversations();
      if (_currentConversationId == conv.id) {
        if (_conversations.isNotEmpty) {
          await _selectConversation(_conversations.first.id);
        } else {
          setState(() {
            _currentConversationId = null;
            _history = [];
          });
        }
      }
    }
  }

  void _onPeriodChanged() {
    if (!mounted) return;
    setState(_load);
  }

  Future<void> _load() async {
    final userId = AppScope.activeUserId;
    final transactions = await DatabaseService.instance.getTransactions(userId: userId, includeDeleted: false);
    final budget = await BudgetService.getGlobalBudget(userId: userId);
    final analysis = AiAnalysisService.build(
      month: widget.period.selectedMonth,
      transactions: transactions,
      globalBudget: budget,
    );
    if (!mounted) return;
    setState(() {
      _analysis = analysis;
      _monthTransactions = transactions;
      _loading = false;
    });
  }

  Future<void> _sendMessage() async {
    final text = _chatController.text.trim();
    if (text.isEmpty || _currentConversationId == null || _sending) return;
    final convId = _currentConversationId!;
    final userMsg = AiChatMessage(
      role: 'user',
      content: text,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() {
      _history.add(userMsg);
      _chatController.clear();
      _sending = true;
    });

    String response;
    try {
      await AiConversationService.addMessage(convId, userMsg);
      final ollamaModel = _ollamaModel;
      if (_useLocalModel && ollamaModel != null) {
        final client = http.Client();
        try {
          response = await OllamaAiProvider(
            client: client,
            model: ollamaModel,
            context: _financialContext(),
          ).ask(prompt: text, history: List<AiChatMessage>.from(_history));
        } finally {
          client.close();
        }
      } else if (_useLocalModel) {
        // IA locale : réponse fondée sur les vraies données KALIX via les
        // outils financiers contrôlés. Aucun appel réseau.
        final localResponse = await _localAi.ask(text);
        response = localResponse.text;
      } else {
        final provider = await AiProviderFactory.getProvider();
        response = await provider.ask(
          prompt: text,
          history: List<AiChatMessage>.from(_history),
        );
      }
    } on OllamaException catch (error) {
      response = error.message;
    } on GeminiException catch (error) {
      response = _frenchGeminiError(error);
    } catch (_) {
      response = 'Une erreur inattendue est survenue. '
          'Aucune donnée supplémentaire n’a été envoyée.';
    } finally {
      if (mounted) setState(() => _sending = false);
    }

    if (!mounted) return;
    final assistantMsg = AiChatMessage(
      role: 'assistant',
      content: response,
      timestamp: DateTime.now().millisecondsSinceEpoch,
    );
    setState(() => _history.add(assistantMsg));
    await AiConversationService.addMessage(convId, assistantMsg);
  }

  /// Traduit un code [GeminiException] en message lisible, sans jamais
  /// réafficher la clé ni le corps brut de la requête.
  String _frenchGeminiError(GeminiException error) {
    return switch (error.code) {
      GeminiException.codeMissingKey =>
        'Aucune clé Gemini n’est configurée. Ouvre les paramètres IA pour en saisir une ; '
            'cette conversation reste locale.',
      GeminiException.codeKeyInvalid || GeminiException.codeKeyRevoked =>
        'La clé Gemini est invalide ou révoquée. Vérifie-la dans les paramètres IA.',
      GeminiException.codeQuotaExceeded =>
        'Le quota Gemini est dépassé. Réessaie plus tard ou change de clé.',
      GeminiException.codeServerError =>
        'Le service Gemini est momentanément indisponible. Réessaie plus tard.',
      GeminiException.codeTimeout =>
        'Gemini n’a pas répondu à temps. Vérifie ta connexion puis réessaie.',
      GeminiException.codeEmptyResponse =>
        'Gemini n’a renvoyé aucune réponse exploitable. Réessaie.',
      GeminiException.codeInvalidResponse =>
        'La réponse de Gemini était illisible. Aucune autre donnée n’a été envoyée.',
      GeminiException.codeStatus =>
        'Gemini n’a pas pu terminer la requête. Réessaie plus tard.',
      _ => 'Gemini a refusé la requête. Aucune autre donnée n’a été envoyée.',
    };
  }

  Future<void> _openAiSettings() async {
    late final AiProviderSettings settings;
    try {
      settings = await AiProviderFactory.currentSettings();
    } catch (_) {
      settings = _settings;
    }
    if (!mounted) return;
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _AiSettingsDialog(initial: settings),
    );
    if (changed != true) return;
    final refreshed = await AiProviderFactory.currentSettings();
    if (!mounted) return;
    setState(() => _settings = refreshed);
  }

  Future<void> _newConversation() async {
    final controller = TextEditingController();
    final title = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nouvelle conversation'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(labelText: 'Titre'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Annuler')),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Créer'),
          ),
        ],
      ),
    );
    if (title != null && title.isNotEmpty) {
      final id = await AiConversationService.createConversation(title);
      await _loadConversations();
      await _selectConversation(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return Scaffold(
      appBar: AppBar(
        title: const Text('KALIX IA'),
        actions: [
          IconButton(
            icon: const Icon(Icons.tune),
            tooltip: 'Paramètres IA',
            onPressed: _openAiSettings,
          ),
          IconButton(icon: const Icon(Icons.add), onPressed: _newConversation),
        ],
      ),
      drawer: _conversationDrawer(),
      body: Column(
        children: [
          Expanded(child: _buildAnalysisAndChat()),
        ],
      ),
    );
  }

  Widget _conversationDrawer() {
    return Drawer(
      child: Column(
        children: [
          const DrawerHeader(
            child: Text('Conversations', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _conversations.length,
              itemBuilder: (ctx, index) {
                final conv = _conversations[index];
                final selected = conv.id == _currentConversationId;
                return ListTile(
                  selected: selected,
                  title: Text(conv.title),
                  subtitle: Text('Créée le ${DateTime.fromMillisecondsSinceEpoch(conv.createdAt).toLocal().toShortDateString()}'),
                  onTap: () async {
                    Navigator.of(context).pop();
                    await _selectConversation(conv.id);
                  },
                  trailing: PopupMenuButton<String>(
                    onSelected: (value) async {
                      if (value == 'rename') await _renameConversation(conv);
                      if (value == 'delete') await _deleteConversation(conv);
                    },
                    itemBuilder: (ctx) => const [
                      PopupMenuItem(value: 'rename', child: Text('Renommer')),
                      PopupMenuItem(value: 'delete', child: Text('Supprimer')),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAnalysisAndChat() {
    final analysis = _analysis!;
    return LayoutBuilder(
      builder: (context, constraints) {
        return ListView(
          children: [
            _header(context, analysis),
            const SizedBox(height: TenaSpacing.xl),
            _monthSwitcher(context),
            const SizedBox(height: TenaSpacing.xl),
            if (!analysis.hasData) _emptyState(context) else ...[
              _healthSection(context, analysis),
              const SizedBox(height: TenaSpacing.xl),
              _statsSection(context, analysis),
              if (analysis.budgetUsage != null) ...[
                const SizedBox(height: TenaSpacing.xl),
                _budgetSection(context, analysis),
              ],
              const SizedBox(height: TenaSpacing.xl),
              _insightsSection(context, analysis),
              const SizedBox(height: TenaSpacing.xl),
              _categoriesSection(context, analysis),
              if (analysis.recurring.isNotEmpty) ...[
                const SizedBox(height: TenaSpacing.xl),
                _recurringSection(context, analysis),
              ],
              const SizedBox(height: TenaSpacing.xl),
              _simulatorSection(context, analysis),
            ],
            const SizedBox(height: TenaSpacing.xl),
            _localNotice(context),
            const Divider(),
            _aiStatusBanner(context),
            if (_ollamaModels.isNotEmpty && _useLocalModel)
              _ollamaCard()
            else
              _localModelStatusCard(context),
            // Chat UI
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Seul le dernier échange reste affiché ; l'historique
                  // s'ouvre à la demande.
                  if (_history.length > _recentMessages)
                    TextButton(
                      onPressed: () =>
                          setState(() => _showOlder = !_showOlder),
                      child: Text(_showOlder
                          ? 'Masquer l’historique'
                          : 'Voir l’historique (${_history.length - _recentMessages})'),
                    ),
                  for (final msg in _showOlder
                      ? _history
                      : _history.skip(_history.length > _recentMessages
                          ? _history.length - _recentMessages
                          : 0))
                    ListTile(
                      leading: Icon(msg.role == 'user' ? Icons.person : Icons.smart_toy),
                      title: Text(PrivacyService.mask(msg.content)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(_hour(msg.timestamp),
                              style: Theme.of(context).textTheme.bodySmall),
                          IconButton(
                            tooltip: 'Copier',
                            icon: const Icon(Icons.copy, size: 16),
                            onPressed: () => Clipboard.setData(
                                ClipboardData(text: msg.content)),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _chatController,
                          decoration: const InputDecoration(hintText: 'Envoyer un message'),
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                      _sending
                          ? const Padding(
                              padding: EdgeInsets.all(TenaSpacing.sm),
                              child: SizedBox(
                                width: 24,
                                height: 24,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : IconButton(icon: const Icon(Icons.send), onPressed: _sendMessage),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// État réel du chat : local ou Gemini, avec les conditions actives.
  Widget _aiStatusBanner(BuildContext context) {
    final remote = _settings.isRemoteEnabled;
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: TenaSpacing.sm,
        vertical: TenaSpacing.xs,
      ),
      child: TenaCard(
        padding: const EdgeInsets.all(TenaSpacing.sm),
        highlighted: remote,
        child: Row(
          children: [
            Icon(
              remote ? Icons.cloud_outlined : Icons.lock_outline,
              size: 16,
              color: remote ? TenaColors.gold : TenaColors.success,
            ),
            const SizedBox(width: TenaSpacing.sm),
            Expanded(
              child: Text(
                remote
                    ? 'Gemini actif (${_settings.model}) · seuls les messages de cette conversation sont envoyés.'
                    : 'Mode local · aucun appel réseau. Ouvre les paramètres IA pour activer Gemini.',
                style: TenaLabels.subtitle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _ollamaCard() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TenaSpacing.sm),
      child: TenaCard(
        padding: const EdgeInsets.all(TenaSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('IA KALIX (analyse locale)',
                style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: TenaSpacing.xs),
            Text(
              'Choisis un modèle déjà installé dans Ollama sur ce Mac. Il reçoit '
              'ta question, la conversation et les totaux du mois par catégorie. '
              'Rien ne quitte l’ordinateur. Il peut se tromper.',
              style: TenaLabels.subtitle,
            ),
            const SizedBox(height: TenaSpacing.sm),
            DropdownButton<String?>(
              isExpanded: true,
              value: _ollamaModel,
              items: [
                const DropdownMenuItem<String?>(
                    value: null, child: Text('Désactivée (réponses simples)')),
                for (final m in _ollamaModels)
                  DropdownMenuItem<String?>(value: m, child: Text(m)),
              ],
              onChanged: _sending ? null : _selectOllama,
            ),
          ],
        ),
      ),
    );
  }

  /// Carte de statut et de gestion du modèle d'IA locale.
  ///
  /// Permet de voir l'état du modèle (non installé, téléchargement, prêt,
  /// erreur), de lancer l'installation, de l'annuler, de le désinstaller ou de
  /// le marquer comme prêt quand un vrai fichier de modèle a été ajouté
  /// manuellement par l'utilisateur.
  Widget _localModelStatusCard(BuildContext context) {
    final model = _localModel;
    final isReady = model.status == AiModelStatus.ready;
    final isInstalling = model.status == AiModelStatus.downloading;
    final hasError = model.status == AiModelStatus.error;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TenaSpacing.sm),
      child: TenaCard(
        padding: const EdgeInsets.all(TenaSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.auto_awesome, color: TenaColors.gold, size: 20),
                const SizedBox(width: TenaSpacing.sm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Modèle d’IA locale',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: TenaColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        model.displayName,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: TenaColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                _statusChip(model.status),
              ],
            ),
            const SizedBox(height: TenaSpacing.md),
            if (model.sizeBytes > 0)
              Text(
                'Taille approximative : ${model.sizeLabel}',
                style: TextStyle(
                  fontSize: 11,
                  color: TenaColors.textTertiary,
                ),
              ),
            if (isInstalling) ...[
              const SizedBox(height: TenaSpacing.sm),
              LinearProgressIndicator(
                value: model.progressPercent / 100,
                minHeight: 6,
                backgroundColor: TenaColors.border,
                valueColor: AlwaysStoppedAnimation<Color>(TenaColors.gold),
              ),
              const SizedBox(height: TenaSpacing.xs),
              Text(
                'Téléchargement... ${model.progressPercent} %',
                style: TextStyle(
                  fontSize: 11,
                  color: TenaColors.textSecondary,
                ),
              ),
            ],
            if (hasError && model.errorMessage != null) ...[
              const SizedBox(height: TenaSpacing.sm),
              Text(
                model.errorMessage!,
                style: TextStyle(
                  fontSize: 11,
                  color: TenaColors.danger,
                ),
              ),
            ],
            const SizedBox(height: TenaSpacing.md),
            Wrap(
              spacing: TenaSpacing.sm,
              runSpacing: TenaSpacing.sm,
              children: [
                if (!isReady && !isInstalling)
                  FilledButton.tonalIcon(
                    onPressed: _localAi.isDownloading ? null : _installModel,
                    icon: const Icon(Icons.download_rounded, size: 18),
                    label: const Text('Installer le modèle'),
                  ),
                if (isInstalling)
                  OutlinedButton.icon(
                    onPressed: _localAi.cancelInstall,
                    icon: const Icon(Icons.cancel, size: 18),
                    label: const Text('Annuler'),
                  ),
                if (isReady)
                  OutlinedButton.icon(
                    onPressed: _localAi.uninstallModel,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    label: const Text('Désinstaller'),
                  ),
                if (!isReady && !isInstalling)
                  OutlinedButton.icon(
                    onPressed: _markModelReady,
                    icon: const Icon(Icons.check, size: 18),
                    label: const Text('J’ai installé le modèle'),
                  ),
              ],
            ),
            const SizedBox(height: TenaSpacing.md),
            Text(
              'Hors ligne : aucune donnée financière n’est envoyée sur le '
              'réseau. Le téléchargement du modèle est facultatif et doit être '
              'effectué manuellement (aucun fichier multi-Go n’est récupéré '
              'automatiquement).',
              style: TextStyle(
                fontSize: 11,
                color: TenaColors.textTertiary,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _statusChip(AiModelStatus status) {
    final data = switch (status) {
      AiModelStatus.ready => ('Prêt', TenaColors.success, Icons.check_circle),
      AiModelStatus.downloading => ('Installation…', TenaColors.gold, Icons.download),
      AiModelStatus.error => ('Erreur', TenaColors.danger, Icons.error),
      AiModelStatus.notInstalled => ('Non installé', TenaColors.textTertiary, Icons.block),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: data.$2.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(data.$3, size: 12, color: data.$2),
          const SizedBox(width: 4),
          Text(
            data.$1,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _installModel() async {
    final ok = await _localAi.installModel();
    if (!mounted) return;
    if (!ok && _localModel.hasError) {
      tenaShowSnack(context, _localModel.errorMessage ?? 'Installation impossible.', error: true);
    } else if (ok) {
      tenaShowSnack(context, 'Modèle installé.');
    }
  }

  Future<void> _markModelReady() async {
    await _localAi.markModelReady();
    if (!mounted) return;
    tenaShowSnack(context, 'Modèle marqué comme prêt (hors ligne).');
  }

  // -----------------------------------------------------------------
  // Helper UI methods – keep the original implementations from the file.
  // They are copied verbatim from the previous version.
  Widget _header(BuildContext context, AiAnalysis analysis) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 52,
          height: 52,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: TenaColors.goldGradient,
            ),
            borderRadius: TenaRadius.md,
            border: Border.all(color: TenaColors.goldMuted),
          ),
          child: Icon(
            Icons.auto_awesome,
            color: TenaColors.goldLight,
            size: 25,
          ),
        ),
        const SizedBox(width: TenaSpacing.lg),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'KALIX IA',
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                'Analyse locale de tes finances · ${_monthLabel(analysis.month)}',
                style: TenaLabels.subtitle,
              ),
            ],
          ),
        ),
        const SizedBox(width: TenaSpacing.md),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: TenaSpacing.md,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: TenaColors.success.withValues(alpha: 0.10),
            borderRadius: TenaRadius.sm,
            border: Border.all(
              color: TenaColors.success.withValues(alpha: 0.25),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.lock_outline, size: 13, color: TenaColors.success),
              SizedBox(width: 5),
              Text(
                '100 % local',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: TenaColors.success,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _monthSwitcher(BuildContext context) {
    return TenaCard(
      padding: const EdgeInsets.symmetric(
        horizontal: TenaSpacing.sm,
        vertical: TenaSpacing.sm,
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Mois précédent',
            onPressed: widget.period.previousMonth,
            icon: const Icon(Icons.chevron_left_rounded),
            color: TenaColors.gold,
          ),
          Expanded(
            child: Column(
              children: [
                Text('PÉRIODE ANALYSÉE', style: TenaLabels.overline),
                const SizedBox(height: 2),
                Text(
                  _monthLabel(widget.period.selectedMonth),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Mois suivant',
            onPressed: widget.period.nextMonth,
            icon: const Icon(Icons.chevron_right_rounded),
            color: TenaColors.gold,
          ),
        ],
      ),
    );
  }

  static String _moneyCents(int cents) => tenaMoney(cents / 100.0);

  /// Carte de section commune : même respirations, même hiérarchie, même
  /// traitement de la couleur d'accent que dans le reste de KALIX.
  Widget _sectionCard({
    required String eyebrow,
    required String title,
    required Widget child,
    bool highlighted = false,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TenaSpacing.sm),
      child: TenaCard(
        highlighted: highlighted,
        padding: const EdgeInsets.all(TenaSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(eyebrow.toUpperCase(), style: TenaLabels.overline),
            const SizedBox(height: TenaSpacing.xs),
            Text(title, style: TenaLabels.titleLarge),
            const SizedBox(height: TenaSpacing.md),
            child,
          ],
        ),
      ),
    );
  }

  Widget _metric(String label, String value, {Color? valueColor}) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.all(TenaSpacing.sm),
        decoration: BoxDecoration(
          color: TenaColors.surfaceRaised,
          borderRadius: TenaRadius.sm,
          border: Border.all(color: TenaColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TenaLabels.overline),
            const SizedBox(height: TenaSpacing.xs),
            Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: valueColor ?? TenaColors.textPrimary,
                fontWeight: FontWeight.w700,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _emptyState(BuildContext context) {
    return _sectionCard(
      eyebrow: 'Analyse locale',
      title: 'Aucune opération sur ce mois',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'L’analyse KALIX n’invente aucun chiffre. Ajoute des transactions '
            'ou choisis un mois avec des mouvements pour voir apparaître '
            'les constats, les tendances et les conseils.',
            style: TenaLabels.subtitle,
          ),
          const SizedBox(height: TenaSpacing.md),
          OutlinedButton.icon(
            onPressed: () => widget.onNavigate(2),
            icon: const Icon(Icons.swap_vert_rounded, size: 17),
            label: const Text('Voir les transactions'),
          ),
        ],
      ),
    );
  }

  Widget _healthSection(BuildContext context, AiAnalysis analysis) {
    final color = switch (analysis.health) {
      FinancialHealth.solid || FinancialHealth.correct => TenaColors.success,
      FinancialHealth.fragile => TenaColors.warning,
      FinancialHealth.critical => TenaColors.danger,
    };
    final report = analysis.report;

    return _sectionCard(
      eyebrow: 'Lecture du mois',
      title: 'Santé financière : ${analysis.health.label}',
      highlighted: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.16),
                foregroundColor: color,
                radius: 28,
                child: Text(
                  '${analysis.healthScore}',
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17),
                ),
              ),
              const SizedBox(width: TenaSpacing.md),
              Expanded(
                child: Text(
                  'Score indicatif calculé uniquement à partir de règles '
                  'explicites : solde, épargne, budget et concentration des '
                  'dépenses. Ce n’est ni une note bancaire ni une prédiction.',
                  style: TenaLabels.subtitle,
                ),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.md),
          TenaProgressBar(value: analysis.healthScore.toDouble(), total: 100),
          const SizedBox(height: TenaSpacing.md),
          Row(
            children: [
              _metric('Revenus', tenaMoney(report.income), valueColor: TenaColors.success),
              const SizedBox(width: TenaSpacing.sm),
              _metric('Dépenses', tenaMoney(report.expenses), valueColor: TenaColors.danger),
              const SizedBox(width: TenaSpacing.sm),
              _metric(
                'Solde',
                tenaMoney(report.balance, showSign: true),
                valueColor: report.balance >= 0 ? TenaColors.success : TenaColors.danger,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statsSection(BuildContext context, AiAnalysis analysis) {
    final report = analysis.report;
    final variation = report.expensesVariation;
    final variationText = variation == null
        ? 'Pas de comparaison fiable avec le mois précédent.'
        : 'Dépenses ${variation >= 0 ? 'en hausse' : 'en baisse'} de '
            '${(variation.abs() * 100).round()} % par rapport au mois précédent.';

    return _sectionCard(
      eyebrow: 'Chiffres vérifiables',
      title: 'Évolution et rythme',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            variationText,
            style: TextStyle(
              color: TenaColors.textPrimary,
              fontSize: 13,
              height: 1.4,
            ),
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            'Taux d’épargne : ${(report.savingsRate * 100).round()} % • '
            'Dépense moyenne : ${tenaMoney(report.averageDailyExpense)} / jour • '
            '${report.comparedMonths} mois de référence.',
            style: TenaLabels.subtitle,
          ),
        ],
      ),
    );
  }

  Widget _budgetSection(BuildContext context, AiAnalysis analysis) {
    final budget = analysis.globalBudget!;
    final usage = analysis.budgetUsage ?? 0;
    final remaining = analysis.budgetRemaining ?? 0;

    return _sectionCard(
      eyebrow: 'Budget global',
      title: remaining >= 0 ? 'Enveloppe respectée' : 'Enveloppe dépassée',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _metric('Budget', tenaMoney(budget)),
              const SizedBox(width: TenaSpacing.sm),
              _metric('Dépensé', tenaMoney(analysis.report.expenses)),
              const SizedBox(width: TenaSpacing.sm),
              _metric(
                remaining >= 0 ? 'Reste' : 'Dépassement',
                tenaMoney(remaining.abs()),
                valueColor: remaining >= 0 ? TenaColors.success : TenaColors.danger,
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.md),
          TenaProgressBar(value: analysis.report.expenses, total: budget),
          const SizedBox(height: TenaSpacing.xs),
          Text(
            '${(usage * 100).round()} % de l’enveloppe utilisée.',
            style: TenaLabels.subtitle,
          ),
        ],
      ),
    );
  }

  Widget _insightsSection(BuildContext context, AiAnalysis analysis) {
    final insights = List<Insight>.from(analysis.insights)
      ..sort((a, b) => b.weight.compareTo(a.weight));

    return _sectionCard(
      eyebrow: 'Conseils locaux',
      title: 'Ce que disent tes données',
      child: Column(
        children: [
          for (final insight in insights.take(6)) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                switch (insight.tone) {
                  InsightTone.positive => Icons.check_circle_outline,
                  InsightTone.neutral => Icons.info_outline,
                  InsightTone.warning => Icons.report_problem_outlined,
                },
                color: switch (insight.tone) {
                  InsightTone.positive => TenaColors.success,
                  InsightTone.neutral => TenaColors.info,
                  InsightTone.warning => TenaColors.warning,
                },
                size: 20,
              ),
              title: Text(
                PrivacyService.mask(insight.title),
                style: TextStyle(
                  color: TenaColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(PrivacyService.mask(insight.detail),
                  style: TenaLabels.subtitle),
              trailing: TextButton(
                onPressed: () => widget.onNavigate(insight.pageIndex),
                child: const Text('Ouvrir'),
              ),
            ),
            const Divider(height: TenaSpacing.sm),
          ],
        ],
      ),
    );
  }

  Widget _categoriesSection(BuildContext context, AiAnalysis analysis) {
    final categories = analysis.report.topCategories.take(5).toList();

    return _sectionCard(
      eyebrow: 'Répartition',
      title: 'Principaux postes de dépense',
      child: Column(
        children: [
          for (final category in categories) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    category.category,
                    style: TextStyle(
                      color: TenaColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Text(
                  tenaMoney(category.total),
                  style: TextStyle(
                    color: TenaColors.textPrimary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: TenaSpacing.sm),
                SizedBox(
                  width: 44,
                  child: Text(
                    '${(category.share * 100).round()} %',
                    textAlign: TextAlign.right,
                    style: TenaLabels.subtitle,
                  ),
                ),
              ],
            ),
            const SizedBox(height: TenaSpacing.xs),
            TenaProgressBar(value: category.total, total: analysis.report.expenses),
            const SizedBox(height: TenaSpacing.sm),
          ],
        ],
      ),
    );
  }

  Widget _recurringSection(BuildContext context, AiAnalysis analysis) {
    return _sectionCard(
      eyebrow: 'Dépenses récurrentes',
      title: 'Engagements détectés dans l’historique',
      child: Column(
        children: [
          for (final item in analysis.recurring.take(6)) ...[
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(Icons.repeat_rounded, color: TenaColors.gold, size: 19),
              title: Text(
                item.label,
                style: TextStyle(
                  color: TenaColors.textPrimary,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                ),
              ),
              subtitle: Text(
                '${item.category} • ${item.occurrences} occurrence(s) • '
                'dernière le ${item.lastDate.toShortDateString()}',
                style: TenaLabels.subtitle,
              ),
              trailing: Text(
                _moneyCents(item.monthlyCents),
                style: TextStyle(
                  color: TenaColors.goldLight,
                  fontWeight: FontWeight.w700,
                  fontSize: 12.5,
                ),
              ),
            ),
            const Divider(height: TenaSpacing.sm),
          ],
          Padding(
            padding: const EdgeInsets.only(top: TenaSpacing.xs),
            child: Text(
              'Total mensuel estimé : ${_moneyCents(analysis.recurringMonthlyCents)}. '
              'Une dépense n’est retenue qu’après au moins deux mois distincts.',
              style: TenaLabels.subtitle,
            ),
          ),
        ],
      ),
    );
  }

  Widget _simulatorSection(BuildContext context, AiAnalysis analysis) {
    final potential = analysis.potentialSavingsCents;
    final targeted = (potential * _savingsTargetPercent / 10).round();

    return _sectionCard(
      eyebrow: 'Préparation de budget',
      title: 'Simulateur d’économies',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            potential <= 0
                ? 'Aucune marge sûre n’a été détectée : la simulation reste à zéro '
                    'plutôt que de promettre une économie hypothétique.'
                : 'La marge détectée correspond à 10 % du principal poste de '
                    'dépense. Choisis l’objectif à projeter : aucun montant '
                    'n’est modifié.',
            style: TenaLabels.subtitle,
          ),
          const SizedBox(height: TenaSpacing.md),
          Row(
            children: [
              Text('Objectif', style: TenaLabels.subtitle),
              Expanded(
                child: Slider(
                  value: _savingsTargetPercent.toDouble(),
                  min: 0,
                  max: 30,
                  divisions: 6,
                  label: '$_savingsTargetPercent %',
                  activeColor: TenaColors.gold,
                  onChanged: potential <= 0
                      ? null
                      : (value) => setState(
                          () => _savingsTargetPercent = value.round(),
                        ),
                ),
              ),
              Text(
                '$_savingsTargetPercent %',
                style: TextStyle(
                  color: TenaColors.goldLight,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const SizedBox(height: TenaSpacing.md),
          Row(
            children: [
              _metric('Économie mensuelle', _moneyCents(targeted), valueColor: TenaColors.success),
              const SizedBox(width: TenaSpacing.sm),
              _metric('Projection annuelle', _moneyCents(targeted * 12), valueColor: TenaColors.success),
            ],
          ),
          const SizedBox(height: TenaSpacing.sm),
          Text(
            'Hypothèse illustrative fondée sur tes dépenses réelles : la '
            'catégorie concernée et ton budget restent sous ton contrôle.',
            style: TextStyle(fontSize: 11, color: TenaColors.textTertiary, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _localNotice(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: TenaSpacing.sm),
      child: TenaCard(
        padding: const EdgeInsets.all(TenaSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.lock_outline, size: 17, color: TenaColors.success),
            const SizedBox(width: TenaSpacing.sm),
            Expanded(
              child: Text(
                'Moteur déterministe KALIX : tous les montants affichés ici '
                'proviennent de tes transactions enregistrées. Aucun solde ni '
                'opération n’est généré par un modèle de langage.',
                style: TenaLabels.subtitle,
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _monthLabel(DateTime date) {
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
    return '${months[date.month - 1]} ${date.year}';
  }
}

/// Réglages IA : consentement explicite, modèle et clé stockée uniquement dans
/// le trousseau système. Aucun appel réseau n'est effectué depuis ce dialogue.
class _AiSettingsDialog extends StatefulWidget {
  final AiProviderSettings initial;

  const _AiSettingsDialog({required this.initial});

  @override
  State<_AiSettingsDialog> createState() => _AiSettingsDialogState();
}

class _AiSettingsDialogState extends State<_AiSettingsDialog> {
  static const List<String> _knownModels = <String>[
    GeminiAiProvider.defaultModel,
    'gemini-4-hydrogen',
  ];
  static const String _customModel = 'custom';

  late String _provider;
  late String _modelChoice;
  late bool _consent;
  late final TextEditingController _modelController;
  late final TextEditingController _baseUrlController;
  late final TextEditingController _keyController;

  bool _obscureKey = true;
  bool _clearKey = false;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _provider = widget.initial.provider == 'gemini' ? 'gemini' : 'none';
    _consent = widget.initial.consentGiven;
    _modelChoice = _knownModels.contains(widget.initial.model)
        ? widget.initial.model
        : _customModel;
    _modelController = TextEditingController(
      text: _modelChoice == _customModel ? widget.initial.model : '',
    );
    _baseUrlController = TextEditingController(text: widget.initial.baseUrl);
    _keyController = TextEditingController();
  }

  @override
  void dispose() {
    _modelController.dispose();
    _baseUrlController.dispose();
    _keyController.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final customModel = _modelController.text.trim();
    final model = _modelChoice == _customModel ? customModel : _modelChoice;
    if (_provider == 'gemini' && model.isEmpty) {
      setState(() => _error = 'Indique un identifiant de modèle Gemini.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await AiProviderFactory.configure(
        provider: _provider,
        model: model.isEmpty ? GeminiAiProvider.defaultModel : model,
        baseUrl: _baseUrlController.text,
        consentGiven: _consent,
        apiKey: _keyController.text.trim().isEmpty ? null : _keyController.text.trim(),
        clearApiKey: _clearKey,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ArgumentError catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = '${error.message}';
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Impossible d’enregistrer les réglages : stockage sécurisé indisponible.';
      });
    }
  }

  Future<void> _revoke() async {
    setState(() => _saving = true);
    try {
      await AiProviderFactory.revoke();
      if (mounted) Navigator.of(context).pop(true);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'Impossible de révoquer la clé pour le moment.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentState = widget.initial.isRemoteEnabled
        ? 'Gemini actif (${widget.initial.model})'
        : 'Mode local actif — aucun appel réseau (consentement, clé ou fournisseur manquant).';
    final keyState = widget.initial.apiKeyConfigured
        ? 'clé configurée'
        : 'aucune clé configurée';

    return AlertDialog(
      title: const Text('Paramètres IA'),
      content: SingleChildScrollView(
        child: SizedBox(
          width: 420,
          child: TenaCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('ÉTAT ACTUEL', style: TenaLabels.overline),
                const SizedBox(height: TenaSpacing.xs),
                Text(currentState, style: TenaLabels.subtitle),
                Text(keyState, style: TenaLabels.subtitle),
                const SizedBox(height: TenaSpacing.lg),
                DropdownButtonFormField<String>(
                  initialValue: _provider,
                  decoration: const InputDecoration(labelText: 'Fournisseur'),
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem(value: 'none', child: Text('Aucun (local)')),
                    DropdownMenuItem(value: 'gemini', child: Text('Gemini')),
                  ],
                  onChanged: (value) =>
                      setState(() => _provider = value ?? 'none'),
                ),
                const SizedBox(height: TenaSpacing.md),
                DropdownButtonFormField<String>(
                  initialValue: _modelChoice,
                  decoration: const InputDecoration(labelText: 'Modèle Gemini'),
                  items: <DropdownMenuItem<String>>[
                    for (final model in _knownModels)
                      DropdownMenuItem(value: model, child: Text(model)),
                    const DropdownMenuItem(
                      value: _customModel,
                      child: Text('Personnalisé…'),
                    ),
                  ],
                  onChanged: (value) =>
                      setState(() => _modelChoice = value ?? _customModel),
                ),
                if (_modelChoice == _customModel) ...[
                  const SizedBox(height: TenaSpacing.sm),
                  TextField(
                    controller: _modelController,
                    decoration: const InputDecoration(
                      labelText: 'Identifiant du modèle personnalisé',
                    ),
                  ),
                ],
                const SizedBox(height: TenaSpacing.md),
                TextField(
                  controller: _baseUrlController,
                  decoration: const InputDecoration(
                    labelText: 'URL de base Gemini',
                    helperText: 'HTTPS obligatoire, sauf proxy local en HTTP.',
                    helperMaxLines: 2,
                  ),
                ),
                const SizedBox(height: TenaSpacing.md),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _consent,
                  onChanged: (value) =>
                      setState(() => _consent = value ?? false),
                  title: const Text(
                    'J’autorise l’envoi des messages de cette conversation à Google Gemini. '
                    'Aucune donnée financière n’est transmise automatiquement.',
                  ),
                ),
                const SizedBox(height: TenaSpacing.sm),
                TextField(
                  controller: _keyController,
                  obscureText: _obscureKey,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    labelText: 'Clé API Gemini',
                    hintText: widget.initial.apiKeyConfigured
                        ? 'Laisser vide pour conserver la clé actuelle'
                        : 'Coller une clé API',
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscureKey ? Icons.visibility : Icons.visibility_off,
                      ),
                      tooltip: _obscureKey ? 'Afficher' : 'Masquer',
                      onPressed: () =>
                          setState(() => _obscureKey = !_obscureKey),
                    ),
                  ),
                  onChanged: (value) {
                    if (value.isNotEmpty && _clearKey) {
                      setState(() => _clearKey = false);
                    }
                  },
                ),
                const SizedBox(height: TenaSpacing.xs),
                Wrap(
                  spacing: TenaSpacing.sm,
                  children: [
                    TextButton.icon(
                      icon: const Icon(Icons.delete_outline),
                      label: Text(_clearKey ? 'Clé effacée' : 'Effacer la clé'),
                      onPressed: _saving
                          ? null
                          : () => setState(() {
                                _clearKey = true;
                                _keyController.clear();
                              }),
                    ),
                    TextButton.icon(
                      icon: const Icon(Icons.cancel_outlined),
                      label: const Text('Révoquer Gemini'),
                      onPressed: _saving ? null : _revoke,
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: TenaSpacing.sm),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: TenaColors.danger,
                      fontSize: 12,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('Annuler'),
        ),
        ElevatedButton(
          onPressed: _saving ? null : _apply,
          child: Text(_saving ? 'Enregistrement…' : 'Appliquer'),
        ),
      ],
    );
  }
}

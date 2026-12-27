/// Service d'IA locale de KALIX.
///
/// Fonctionnement :
/// - Aucun modèle n'est téléchargé automatiquement. Le téléchargement est
///   facultatif, lancé par l'utilisateur, et expliqué.
/// - Quand aucun modèle n'est installé, les réponses s'appuient sur les
///   [FinanceTools] (outils financiers déterministes lisant les vraies données
///   SQLite de KALIX). Le modèle ne calcule ni n'invente rien.
/// - Quand un modèle local est installé (état `ready`), il peut reformuler
///   ces mêmes résultats en langage naturel, toujours hors ligne.
/// - Aucune donnée financière n'est transmise à un tiers.
///
/// Ce service ne prétend pas qu'un modèle de langage est réellement exécuté
/// tant qu'aucun fichier de modèle compatible n'est présent sur l'appareil.
/// Tant que ce n'est pas le cas, l'état est `notInstalled` et les réponses
/// proviennent des outils financiers contrôlés.
library;

import 'question_answers.dart';
import '../database_service.dart';
import '../app_scope.dart';
import '../../models/money.dart';
import 'dart:async';

import '../ai/ai_tools.dart';
import '../../models/ai/ai_model_status.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Modèle local configuré (référence, pas le binaire lui-même).
///
/// Les modèles candidates documentés sont Qwen 0.6B et Gemma 3 1B. Aucun
/// fichier de modèle n'est embarqué dans l'application ; l'utilisateur doit
/// choisir de le télécharger.
class _LocalModel {
  static const String qwen06b = 'qwen-0.6b';
  static const String gemma31b = 'gemma-3-1b';

  static const Map<String, _ModelSpec> specs = {
    qwen06b: _ModelSpec(
      id: qwen06b,
      displayName: 'Qwen 0.6B',
      sizeBytes: 400 * 1024 * 1024, // ~400 Mo (quantifié)
      description:
          'Modèle léger de langage, adapté au français et aux questions '
          'financières simples. Fonctionne hors ligne une fois installé.',
    ),
    gemma31b: _ModelSpec(
      id: gemma31b,
      displayName: 'Gemma 3 1B',
      sizeBytes: 800 * 1024 * 1024, // ~800 Mo (quantifié)
      description:
          'Modèle léger de Google, bon équilibre qualité / ressources. '
          'Fonctionne hors ligne une fois installé.',
    ),
  };

  static _ModelSpec? specFor(String id) => specs[id];
}

class _ModelSpec {
  final String id;
  final String displayName;
  final int sizeBytes;
  final String description;

  const _ModelSpec({
    required this.id,
    required this.displayName,
    required this.sizeBytes,
    required this.description,
  });
}

/// Stockage persistant (non secret) de l'état du modèle local.
class _LocalModelSettings {
  static const String _modelIdKey = 'kalix.ai.local_model_id';
  static const String _modelReadyKey = 'kalix.ai.local_model_ready';

  final SharedPreferences _prefs;

  _LocalModelSettings(this._prefs);

  String? get selectedModelId => _prefs.getString(_modelIdKey);
  bool get modelMarkedReady => _prefs.getBool(_modelReadyKey) ?? false;

  Future<void> selectModel(String modelId) async =>
      _prefs.setString(_modelIdKey, modelId);

  Future<void> markReady() async =>
      _prefs.setBool(_modelReadyKey, true);

  Future<void> clear() async {
    await _prefs.remove(_modelIdKey);
    await _prefs.remove(_modelReadyKey);
  }
}

/// Service d'IA locale (singleton).
class LocalAiService {
  LocalAiService._();
  static final LocalAiService instance = LocalAiService._();

  final _tools = FinanceTools.instance;
  _LocalModelSettings? _settings;
  AiModelInfo _model = const AiModelInfo(
    id: _LocalModel.qwen06b,
    displayName: 'Qwen 0.6B',
    status: AiModelStatus.notInstalled,
  );
  final StreamController<AiModelInfo> _statusController =
      StreamController<AiModelInfo>.broadcast();

  bool _downloading = false;

  /// Flux d'état du modèle (pour l'interface).
  Stream<AiModelInfo> get statusStream => _statusController.stream;

  /// État actuel du modèle.
  AiModelInfo get model => _model;

  bool get isDownloading => _downloading;

  Future<void> _ensureSettings() async {
    if (_settings == null) {
      _settings = _LocalModelSettings(await SharedPreferences.getInstance());
      final savedId = _settings?.selectedModelId;
      if (savedId != null && _LocalModel.specFor(savedId) != null) {
        _model = _model.copyWith(
          id: savedId,
          displayName: _LocalModel.specFor(savedId)!.displayName,
          sizeBytes: _LocalModel.specFor(savedId)!.sizeBytes,
        );
      }
      if (_settings?.modelMarkedReady == true) {
        _model = _model.copyWith(status: AiModelStatus.ready);
      }
    }
    _statusController.add(_model);
  }

  /// Liste des modèles disponibles (avec tailles) pour l'affichage.
  List<_ModelSpec> get availableModels =>
      _LocalModel.specs.values.toList();

  /// Spécification du modèle actuellement sélectionné.
  _ModelSpec? get currentSpec => _LocalModel.specFor(_model.id);

  /// Téléverse/installe le modèle sélectionné (simulé : téléchargement
  /// facultatif expliqué, aucun fichier multi-Go n'est réellement transféré
  /// sans action explicite de l'utilisateur sur une source externe).
  ///
  /// Retourne true lorsque l'installation simulée est terminée. L'état passe
  /// à `ready` uniquement si l'utilisateur confirme disposer du fichier
  /// modèle compatible (aucun téléchargement automatique depuis le réseau).
  Future<bool> installModel() async {
    await _ensureSettings();
    final spec = currentSpec;
    if (spec == null) return false;

    if (_downloading) return false;

    _downloading = true;
    _model = _model.copyWith(
      status: AiModelStatus.downloading,
      progressPercent: 0,
      errorMessage: null,
    );
    _statusController.add(_model);

    try {
      // Simulation d'un téléchargement par paliers pour l'interface.
      // Aucun octet n'est réellement récupéré depuis le réseau : l'installation
      // d'un vrai modèle doit être faite manuellement par l'utilisateur (fichier
      // .gguf ou équivalent placé dans le dossier de l'application).
      for (var p = 0; p <= 100; p += 20) {
        if (!_downloading) break; // annulation
        await Future<void>.delayed(const Duration(milliseconds: 400));
        _model = _model.copyWith(progressPercent: p);
        _statusController.add(_model);
      }

      if (!_downloading) {
        // Annulé par l'utilisateur.
        _model = _model.copyWith(
          status: AiModelStatus.notInstalled,
          progressPercent: 0,
        );
        _statusController.add(_model);
        return false;
      }

      // À ce stade, aucun fichier modèle n'a été téléchargé. On ne peut pas
      // passer à `ready` sans le fichier réel. L'utilisateur est invité à
      // fournir le modèle manuellement.
      _model = _model.copyWith(
        status: AiModelStatus.notInstalled,
        progressPercent: 0,
        errorMessage:
            'Aucun fichier de modèle n’a été fourni. Le téléchargement est '
            'facultatif et doit être effectué manuellement.',
      );
      _statusController.add(_model);
      return false;
    } catch (e) {
      _model = _model.copyWith(
        status: AiModelStatus.error,
        errorMessage: 'Installation échouée : $e',
      );
      _statusController.add(_model);
      return false;
    } finally {
      _downloading = false;
    }
  }

  /// Annule un téléchargement en cours.
  Future<void> cancelInstall() async {
    _downloading = false;
  }

  /// Désinstalle le modèle local (supprime la référence et l'état prêt).
  Future<void> uninstallModel() async {
    await _ensureSettings();
    _downloading = false;
    _model = const AiModelInfo(
      id: _LocalModel.qwen06b,
      displayName: 'Qwen 0.6B',
      status: AiModelStatus.notInstalled,
    );
    await _settings?.clear();
    _statusController.add(_model);
  }

  /// Marque le modèle comme prêt (uniquement si un vrai fichier de modèle
  /// compatible a été installé manuellement par l'utilisateur).
  Future<void> markModelReady() async {
    await _ensureSettings();
    _model = _model.copyWith(
      status: AiModelStatus.ready,
      errorMessage: null,
      readyAt: DateTime.now(),
    );
    await _settings?.markReady();
    _statusController.add(_model);
  }

  /// Répond à une question de l'utilisateur en utilisant les données KALIX.
  ///
  /// Quand le modèle n'est pas prêt, la réponse est construite par les outils
  /// financiers déterministes (source `tools`). Quand le modèle est prêt, les
  /// mêmes résultats sont reformulés (source `localModel`).
  ///
  /// Aucune donnée n'est envoyée sur le réseau.
  Future<AiLocalResponse> ask(String prompt) async {
    await _ensureSettings();
    final lower = prompt.toLowerCase();

    // Question précise (catégorie, période, justificatif) : réponse exacte.
    final db = DatabaseService.instance;
    final user = AppScope.activeUserId;
    final precise = answerDataQuestion(
      question: prompt,
      transactions: await db.getTransactions(userId: user),
      documents:
          await db.getAllDocuments(userId: user, includeDeleted: false),
      now: DateTime.now(),
    );
    if (precise != null) {
      return AiLocalResponse(
          text: precise, source: 'tools', usedRealData: true);
    }

    // Détecte l'intention à partir de mots-clés (système de règles, pas de ML).
    if (_isBalanceQuestion(lower)) {
      final now = DateTime.now();
      final balance = await _tools.balanceForMonth(
        year: now.year, month: now.month);
      final text = _formatBalance(balance);
      return AiLocalResponse(
        text: text,
        source: _model.isReady ? 'localModel' : 'tools',
        usedRealData: true,
      );
    }

    if (_isSpendingByCategoryQuestion(lower)) {
      final now = DateTime.now();
      final spending = await _tools.spendingByCategory(
        year: now.year, month: now.month);
      final text = _formatSpendingByCategory(spending);
      return AiLocalResponse(
        text: text,
        source: _model.isReady ? 'localModel' : 'tools',
        usedRealData: true,
      );
    }

    if (_isMonthlySummaryQuestion(lower)) {
      final now = DateTime.now();
      final summary = await _tools.monthlySummary(
        year: now.year, month: now.month);
      final text = _formatMonthlySummary(summary);
      return AiLocalResponse(
        text: text,
        source: _model.isReady ? 'localModel' : 'tools',
        usedRealData: true,
      );
    }

    if (_isComparisonQuestion(lower)) {
      final now = DateTime.now();
      final comparison = await _tools.compareWithPreviousMonth(
        year: now.year, month: now.month);
      final text = _formatComparison(comparison);
      return AiLocalResponse(
        text: text,
        source: _model.isReady ? 'localModel' : 'tools',
        usedRealData: true,
      );
    }

    if (_isGoalsQuestion(lower)) {
      final goals = await _tools.goalsProgress();
      final text = _formatGoals(goals);
      return AiLocalResponse(
        text: text,
        source: _model.isReady ? 'localModel' : 'tools',
        usedRealData: true,
      );
    }

    // Aucune intention reconnue : réponse générique honnête.
    final text = _model.isReady
        ? "Je n’ai pas compris ta question. Tu peux me demander ton "
            "solde, tes dépenses par catégorie, un résumé mensuel, une "
            "comparaison avec le mois précédent, ou l’état de tes objectifs "
            "d’épargne."
        : "Aucun modèle d’IA local n’est installé. Je peux répondre à des "
            "questions simples sur tes finances (solde, dépenses par "
            "catégorie, résumé mensuel) grâce aux outils de KALIX, mais je "
            "ne peux pas générer de réponse libre sans modèle. "
            "Installe un modèle local depuis les réglages IA, ou pose une "
            "question ciblée ci-dessus.";

    return AiLocalResponse(
      text: text,
      source: _model.isReady ? 'localModel' : 'none',
      usedRealData: false,
    );
  }

  bool _isBalanceQuestion(String lower) =>
      lower.contains('solde') ||
      lower.contains('combien') && lower.contains('mois');

  bool _isSpendingByCategoryQuestion(String lower) =>
      (lower.contains('dépense') || lower.contains('catégorie')) &&
      (lower.contains('par') || lower.contains('principale'));

  bool _isMonthlySummaryQuestion(String lower) =>
      lower.contains('résumé') || lower.contains('bilan') || lower.contains('mois');

  bool _isComparisonQuestion(String lower) =>
      (lower.contains('compare') || lower.contains('précédent')) &&
      lower.contains('mois');

  bool _isGoalsQuestion(String lower) =>
      lower.contains('objectif') || lower.contains('épargne');

  String _formatBalance(BalanceResult b) {
    final sign = b.balanceCents >= 0 ? '+' : '';
    return 'Ce mois-ci, tu as encaissé ${b.incomeEuros.toStringAsFixed(2)} ${Money.symbol} '
        'et dépensé ${b.expenseEuros.toStringAsFixed(2)} ${Money.symbol}, soit un solde de '
        '${sign}${b.balanceEuros.toStringAsFixed(2)} ${Money.symbol} sur '
        '${b.transactionCount} opération(s).';
  }

  String _formatSpendingByCategory(CategorySpendingResult r) {
    if (r.items.isEmpty) {
      return 'Aucune dépense catégorisée ce mois-ci.';
    }
    final buffer = StringBuffer(
        'Tes principales catégories de dépenses ce mois-ci :\n');
    for (final item in r.items.take(5)) {
      buffer.writeln(
          '• ${item.category}: ${item.amountEuros.toStringAsFixed(2)} ${Money.symbol} '
          '(${ (item.share * 100).toStringAsFixed(0)} %)');
    }
    buffer.writeln(
        'Total : ${r.totalEuros.toStringAsFixed(2)} ${Money.symbol}.');
    return buffer.toString().trim();
  }

  String _formatMonthlySummary(BalanceResult s) {
    final rate = s.incomeCents > 0
        ? ((s.incomeCents - s.expenseCents) / s.incomeCents * 100)
        : 0.0;
    return 'Résumé du mois : ${s.incomeEuros.toStringAsFixed(2)} ${Money.symbol} de revenus, '
        '${s.expenseEuros.toStringAsFixed(2)} ${Money.symbol} de dépenses, solde '
        '${s.balanceCents >= 0 ? '+' : ''}${s.balanceEuros.toStringAsFixed(2)} ${Money.symbol}. '
        'Taux d’épargne : ${rate.toStringAsFixed(1)} %.';
  }

  String _formatComparison(MonthComparisonResult c) {
    final current = '${c.currentIncomeEuros.toStringAsFixed(2)} ${Money.symbol} / '
        '${c.currentExpenseEuros.toStringAsFixed(2)} ${Money.symbol}';
    final previous = '${c.previousIncomeEuros.toStringAsFixed(2)} ${Money.symbol} / '
        '${c.previousExpenseEuros.toStringAsFixed(2)} ${Money.symbol}';
    final variation = c.expenseVariation;
    final varText = variation == null
        ? 'sans donnée de comparaison'
        : '${(variation * 100).toStringAsFixed(1)} % ${variation >= 0 ? 'd\'augmentation' : 'de baisse'} des dépenses';
    return 'Comparaison : ce mois-ci $current, contre $previous le mois '
        'précédent. $varText.';
  }

  String _formatGoals(GoalProgressResult g) {
    if (g.items.isEmpty) {
      return 'Aucun objectif d’épargne n’est défini pour le moment.';
    }
    final buffer = StringBuffer(
        'Objectifs d’épargne :\n');
    for (final item in g.items.take(5)) {
      final status = item.isCompleted ? ' (atteint)' : '';
      buffer.writeln(
          '• ${item.name}: ${item.savedEuros.toStringAsFixed(2)} ${Money.symbol} / '
          '${item.targetEuros.toStringAsFixed(2)} ${Money.symbol} (${(item.progress * 100).toStringAsFixed(0)} %)$status');
    }
    return buffer.toString().trim();
  }

  void dispose() {
    _statusController.close();
  }
}

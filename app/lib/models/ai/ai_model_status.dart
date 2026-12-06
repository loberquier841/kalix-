import 'package:meta/meta.dart';

/// Statut d'un modèle d'IA local.
///
/// Le fonctionnement de KALIX est local-first : tout modèle d'IA est
/// **optionnel**, **téléchargé à la demande** par l'utilisateur, et ne quitte
/// jamais l'appareil. Aucun modèle n'est téléchargé automatiquement.
enum AiModelStatus {
  /// Aucun modèle local n'est installé. Les réponses IA utilisent alors les
  /// outils financiers déterministes (règles explicites) ou expliquent
  /// pourquoi aucune réponse générative n'est possible.
  notInstalled,

  /// Téléchargement du modèle en cours (progression affichée).
  downloading,

  /// Le modèle est installé et prêt à être utilisé localement (hors ligne).
  ready,

  /// Une erreur est survenue (téléchargement, corrompu, incompatible).
  error,
}

/// Informations sur le modèle d'IA local configuré.
///
/// Aucune donnée financière n'est intégrée au modèle : il reçoit uniquement
/// les questions de l'utilisateur et les résultats des outils financiers
/// contrôlés, qu'il reformule en langage naturel.
@immutable
class AiModelInfo {
  /// Identifiant technique du modèle (ex. `qwen-0.6b`, `gemma-3-1b`).
  final String id;

  /// Nom lisible affiché à l'utilisateur.
  final String displayName;

  /// Taille approximative du fichier modèle en octets.
  final int sizeBytes;

  /// Statut actuel.
  final AiModelStatus status;

  /// Pourcentage de progression du téléchargement (0 à 100), pertinent quand
  /// [status] vaut [AiModelStatus.downloading].
  final int progressPercent;

  /// Message d'erreur lisible quand [status] vaut [AiModelStatus.error].
  final String? errorMessage;

  /// Date à laquelle le modèle est devenu prêt (ou null).
  final DateTime? readyAt;

  const AiModelInfo({
    required this.id,
    required this.displayName,
    this.sizeBytes = 0,
    this.status = AiModelStatus.notInstalled,
    this.progressPercent = 0,
    this.errorMessage,
    this.readyAt,
  });

  bool get isReady => status == AiModelStatus.ready;
  bool get isInstalling => status == AiModelStatus.downloading;
  bool get hasError => status == AiModelStatus.error;
  bool get isAvailable => isReady;

  /// Taille lisible (Ko/Mo/Go).
  String get sizeLabel {
    final size = sizeBytes;
    if (size >= 1024 * 1024 * 1024) {
      return '${(size / (1024 * 1024 * 1024)).toStringAsFixed(2)} Go';
    }
    if (size >= 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(2)} Mo';
    }
    if (size >= 1024) {
      return '${(size / 1024).toStringAsFixed(1)} Ko';
    }
    return '$size o';
  }

  AiModelInfo copyWith({
    String? id,
    String? displayName,
    int? sizeBytes,
    AiModelStatus? status,
    int? progressPercent,
    String? errorMessage,
    DateTime? readyAt,
  }) {
    return AiModelInfo(
      id: id ?? this.id,
      displayName: displayName ?? this.displayName,
      sizeBytes: sizeBytes ?? this.sizeBytes,
      status: status ?? this.status,
      progressPercent: progressPercent ?? this.progressPercent,
      errorMessage: errorMessage,
      readyAt: readyAt ?? this.readyAt,
    );
  }
}

/// Résultat d'une requête IA locale.
///
/// [source] indique d'où provient la réponse : `tools` (outils financiers
/// déterministes sur les données KALIX), `localModel` (modèle local hors
/// ligne) ou `none` (aucun fournisseur disponible).
@immutable
class AiLocalResponse {
  final String text;
  final String source;
  final bool usedRealData;

  const AiLocalResponse({
    required this.text,
    this.source = 'tools',
    this.usedRealData = false,
  });
}

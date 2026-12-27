/// État d'une connexion à un établissement via un fournisseur agréé.
///
/// La connexion est une fiche locale : elle ne contient ni code secret, ni
/// jeton d'accès, ni identifiant de banque en ligne. Ces éléments restent
/// confidentiels et ne doivent jamais être persistés par cette application.
enum BankConnectionStatus {
  disconnected('Déconnectée'),
  pending('En attente d’autorisation'),
  connected('Connectée'),
  error('Erreur');

  const BankConnectionStatus(this.label);
  final String label;

  static BankConnectionStatus fromName(String? value) {
    return BankConnectionStatus.values.firstWhere(
      (status) => status.name == value,
      orElse: () => BankConnectionStatus.disconnected,
    );
  }
}

/// Connexion déclarative à un établissement.
///
/// L'application est locale-first : elle prépare l'architecture d'un
/// connecteur (fournisseur PSD2/Open Banking) mais n'établit aucune
/// communication bancaire tant qu'un fournisseur n'est pas configuré et que
/// la personne n'a pas expressément autorisé la synchronisation.
class BankConnection {
  final String id;
  final String institutionId;

  /// Identifiant du fournisseur d'agrégation (ex. `powens`, `bridge`).
  final String providerId;

  /// Identifiant technique du compte chez le fournisseur.
  /// Chiffré au repos ; ce n'est pas un identifiant de connexion.
  final String externalAccountId;

  final BankConnectionStatus status;

  /// Paramètres publics du connecteur (jamais de secrets).
  final Map<String, dynamic> settings;

  /// Dernier message d'erreur lisible, sans donnée sensible.
  final String? lastError;

  final DateTime createdAt;
  final DateTime updatedAt;
  final DateTime? lastSyncAt;

  const BankConnection({
    required this.id,
    required this.institutionId,
    required this.providerId,
    this.externalAccountId = '',
    this.status = BankConnectionStatus.disconnected,
    this.settings = const {},
    this.lastError,
    required this.createdAt,
    required this.updatedAt,
    this.lastSyncAt,
  });

  bool get isConnected => status == BankConnectionStatus.connected;

  /// Durée prudente après laquelle l'accord est à renouveler. La banque peut
  /// accorder davantage (jusqu'à 180 jours en Europe).
  static const Duration consentLifetime = Duration(days: 90);

  DateTime? get consentRenewalDate =>
      DateTime.tryParse('${settings['consentedAt'] ?? ''}')
          ?.add(consentLifetime);

  /// Vrai dans les sept jours qui précèdent la date, et après.
  bool renewalDueAt(DateTime now) {
    final d = consentRenewalDate;
    return d != null && !now.isBefore(d.subtract(const Duration(days: 7)));
  }

  /// Dernières synchronisations (les vingt plus récentes).
  List<Map<String, dynamic>> get syncHistory => [
        for (final e in settings['history'] as List? ?? const [])
          if (e is Map) Map<String, dynamic>.from(e),
      ];

  /// Compte local associé de façon durable à cette connexion : mémorisé après
  /// le premier choix pour éviter de le redemander à chaque synchronisation.
  String? get linkedAccountId => settings['linkedAccountId'] as String?;

  /// Compte chez Bridge vers compte local, pour chaque compte importé.
  Map<String, String> get accountLinks => {
        if (externalAccountId.isNotEmpty && linkedAccountId != null)
          externalAccountId: linkedAccountId!,
        for (final e in (settings['links'] as Map? ?? const {}).entries)
          '${e.key}': '${e.value}',
      };

  BankConnection copyWith({
    BankConnectionStatus? status,
    Map<String, dynamic>? settings,
    String? externalAccountId,
    String? lastError,
    DateTime? lastSyncAt,
    DateTime? updatedAt,
  }) {
    return BankConnection(
      id: id,
      institutionId: institutionId,
      providerId: providerId,
      externalAccountId: externalAccountId ?? this.externalAccountId,
      status: status ?? this.status,
      settings: settings ?? this.settings,
      lastError: lastError ?? this.lastError,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
      lastSyncAt: lastSyncAt ?? this.lastSyncAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'institutionId': institutionId,
        'providerId': providerId,
        'externalAccountId': externalAccountId,
        'status': status.name,
        'settings': settings,
        'lastError': lastError,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt.toIso8601String(),
        'lastSyncAt': lastSyncAt?.toIso8601String(),
      };

  factory BankConnection.fromJson(Map<String, dynamic> json) {
    final created = DateTime.tryParse('${json['createdAt'] ?? ''}') ??
        DateTime.now().toUtc();
    return BankConnection(
      id: '${json['id'] ?? ''}',
      institutionId: '${json['institutionId'] ?? ''}',
      providerId: '${json['providerId'] ?? ''}',
      externalAccountId: '${json['externalAccountId'] ?? ''}',
      status: BankConnectionStatus.fromName(json['status'] as String?),
      settings: json['settings'] == null
          ? const {}
          : Map<String, dynamic>.from(json['settings'] as Map),
      lastError: json['lastError'] as String?,
      createdAt: created,
      updatedAt: DateTime.tryParse('${json['updatedAt'] ?? ''}') ?? created,
      lastSyncAt: json['lastSyncAt'] == null
          ? null
          : DateTime.tryParse(json['lastSyncAt'] as String),
    );
  }
}

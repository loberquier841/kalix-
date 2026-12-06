import 'transaction.dart';

/// Fréquence de récurrence pour les transactions récurrentes.

enum RecurrenceFrequency {
  daily('Quotidien'),
  weekly('Hebdomadaire'),
  monthly('Mensuel'),
  yearly('Annuel');

  const RecurrenceFrequency(this.label);
  final String label;

  static RecurrenceFrequency fromString(String value) {
    return RecurrenceFrequency.values.firstWhere(
      (f) => f.name == value,
      orElse: () => RecurrenceFrequency.monthly,
    );
  }
}

/// Transaction récurrente / échéance (LOT 9.3).
///
/// Génère des opérations réelles à partir de règles de récurrence.
/// Les montants sont en centimes entiers.
class RecurringTransaction {
  final String id;
  final String name;
  final int amountCents;
  final String category;
  final String? description;
  final TransactionType type;
  final String accountId;
  final String? transferAccountId;
  final RecurrenceFrequency frequency;
  final int? dayOfMonth; // 1-28, ou 31 pour dernier jour du mois
  final int? dayOfWeek; // 1-7 (lundi=1) pour weekly
  final DateTime startDate;
  final DateTime? endDate; // null = illimité
  final DateTime? lastGeneratedDate;
  final DateTime nextGenerationDate;
  final bool isActive;
  final bool isDeleted;
  final String userId;
  final DateTime createdAt;
  final DateTime updatedAt;

  const RecurringTransaction({
    required this.id,
    required this.name,
    required this.amountCents,
    required this.category,
    this.description,
    required this.type,
    this.accountId = 'default',
    this.transferAccountId,
    required this.frequency,
    this.dayOfMonth,
    this.dayOfWeek,
    required this.startDate,
    this.endDate,
    this.lastGeneratedDate,
    required this.nextGenerationDate,
    this.isActive = true,
    this.isDeleted = false,
    required this.userId,
    required this.createdAt,
    required this.updatedAt,
  });

  RecurringTransaction copyWith({
    String? name,
    int? amountCents,
    String? category,
    String? description,
    TransactionType? type,
    String? accountId,
    String? transferAccountId,
    RecurrenceFrequency? frequency,
    int? dayOfMonth,
    int? dayOfWeek,
    DateTime? startDate,
    DateTime? endDate,
    DateTime? lastGeneratedDate,
    DateTime? nextGenerationDate,
    bool? isActive,
    bool? isDeleted,
    DateTime? updatedAt,
  }) {
    return RecurringTransaction(
      id: id,
      name: name ?? this.name,
      amountCents: amountCents ?? this.amountCents,
      category: category ?? this.category,
      description: description ?? this.description,
      type: type ?? this.type,
      accountId: accountId ?? this.accountId,
      transferAccountId: transferAccountId ?? this.transferAccountId,
      frequency: frequency ?? this.frequency,
      dayOfMonth: dayOfMonth ?? this.dayOfMonth,
      dayOfWeek: dayOfWeek ?? this.dayOfWeek,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      lastGeneratedDate: lastGeneratedDate ?? this.lastGeneratedDate,
      nextGenerationDate: nextGenerationDate ?? this.nextGenerationDate,
      isActive: isActive ?? this.isActive,
      isDeleted: isDeleted ?? this.isDeleted,
      userId: userId,
      createdAt: createdAt,
      updatedAt: updatedAt ?? DateTime.now(),
    );
  }

  /// Calcule la prochaine date de génération après [fromDate].
  DateTime calculateNextGenerationDate({DateTime? fromDate}) {
    final base = fromDate ?? nextGenerationDate;
    switch (frequency) {
      case RecurrenceFrequency.daily:
        return base.add(const Duration(days: 1));
      case RecurrenceFrequency.weekly:
        return base.add(const Duration(days: 7));
      case RecurrenceFrequency.monthly:
        return _addMonth(base);
      case RecurrenceFrequency.yearly:
        return _addYear(base);
    }
  }

  DateTime _addMonth(DateTime date) {
    int year = date.year;
    int month = date.month + 1;
    if (month > 12) {
      month = 1;
      year++;
    }
    int day = dayOfMonth ?? date.day;
    // Gérer le dernier jour du mois
    if (day == 31) {
      final lastDay = DateTime(year, month + 1, 0).day;
      day = lastDay;
    } else {
      final lastDay = DateTime(year, month + 1, 0).day;
      if (day > lastDay) day = lastDay;
    }
    return DateTime.utc(year, month, day);
  }

  DateTime _addYear(DateTime date) {
    int year = date.year + 1;
    int month = date.month;
    int day = dayOfMonth ?? date.day;
    // Gérer le 29 février (bissextile) : si l'année cible n'est pas bissextile,
    // on retombe sur le dernier jour de février.
    final lastDay = DateTime.utc(year, month + 1, 0).day;
    if (day > lastDay) day = lastDay;
    return DateTime.utc(year, month, day);
  }

  /// Vérifie si la récurrence doit générer une transaction à [date].
  bool shouldGenerateAt(DateTime date) {
    if (!isActive || isDeleted) return false;
    if (date.isBefore(startDate)) return false;
    if (endDate != null && date.isAfter(endDate!)) return false;
    return true;
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'amountCents': amountCents,
    'category': category,
    'description': description,
    'type': type.name,
    'accountId': accountId,
    'transferAccountId': transferAccountId,
    'frequency': frequency.name,
    'dayOfMonth': dayOfMonth,
    'dayOfWeek': dayOfWeek,
    'startDate': startDate.toIso8601String(),
    'endDate': endDate?.toIso8601String(),
    'lastGeneratedDate': lastGeneratedDate?.toIso8601String(),
    'nextGenerationDate': nextGenerationDate.toIso8601String(),
    'isActive': isActive,
    'isDeleted': isDeleted,
    'userId': userId,
    'createdAt': createdAt.toIso8601String(),
    'updatedAt': updatedAt.toIso8601String(),
  };

  factory RecurringTransaction.fromJson(Map<String, dynamic> json) {
    return RecurringTransaction(
      id: json['id'] as String,
      name: json['name'] as String,
      amountCents: (json['amountCents'] as num).toInt(),
      category: json['category'] as String,
      description: json['description'] as String?,
      type: TransactionType.values.byName(json['type'] as String),
      accountId: json['accountId'] as String? ?? 'default',
      transferAccountId: json['transferAccountId'] as String?,
      frequency: RecurrenceFrequency.fromString(json['frequency'] as String),
      dayOfMonth: json['dayOfMonth'] as int?,
      dayOfWeek: json['dayOfWeek'] as int?,
      startDate: DateTime.parse(json['startDate'] as String),
      endDate: json['endDate'] != null ? DateTime.parse(json['endDate'] as String) : null,
      lastGeneratedDate: json['lastGeneratedDate'] != null ? DateTime.parse(json['lastGeneratedDate'] as String) : null,
      nextGenerationDate: DateTime.parse(json['nextGenerationDate'] as String),
      isActive: json['isActive'] as bool? ?? true,
      isDeleted: json['isDeleted'] as bool? ?? false,
      userId: json['userId'] as String? ?? 'primary',
      createdAt: DateTime.parse(json['createdAt'] as String),
      updatedAt: DateTime.parse(json['updatedAt'] as String),
    );
  }
}
/// Service de calcul de la page Statistiques.
///
/// Ce service est volontairement *pur* (aucun accès base, aucun widget) :
/// il centralise les règles d'agrégation et, surtout, les libellés affichés
/// (étiquettes d'axe, titres de mois, taux d'épargne) afin qu'ils soient
/// vérifiables par des tests unitaires et identiques dans tous les modules.
///
/// Les montants restent manipulés en **centimes entiers** : la conversion en
/// euros n'a lieu qu'au moment de l'affichage.
library;

/// Statut d'une projection de fin de mois.
enum ProjectionStatus {
  /// Le mois est échu : les montants affichés sont les montants réalisés.
  realized,

  /// Le mois est en cours : les montants affichés sont une projection.
  projected,

  /// Le mois n'a pas commencé : aucune donnée ne peut être projetée.
  noData,
}

/// Projection (ou réalisation) d'un mois.
///
/// Les projections reposent sur la moyenne **journalière calendaire** déjà
/// utilisée par [ReportService] : la moyenne d'un mois est divisée par le
/// nombre de jours écoulés, puis extrapolée au nombre de jours du mois.
/// Cette convention évite qu'un mois commencé depuis trois jours soit
/// comparé à un mois complet.
class MonthProjection {
  final ProjectionStatus status;

  /// Montants réalisés sur les jours écoulés (centimes entiers).
  final int incomeCents;
  final int expenseCents;

  /// Montants projetés sur l'ensemble du mois (centimes entiers).
  ///
  /// Pour un mois échu, ils sont égaux aux montants réalisés.
  final int projectedIncomeCents;
  final int projectedExpenseCents;

  /// Nombre de jours calendaires déjà écoulés dans le mois.
  final int elapsedDays;

  /// Nombre de jours calendaires du mois.
  final int totalDays;

  const MonthProjection({
    required this.status,
    required this.incomeCents,
    required this.expenseCents,
    required this.projectedIncomeCents,
    required this.projectedExpenseCents,
    required this.elapsedDays,
    required this.totalDays,
  });

  /// Solde réalisé du mois (centimes entiers).
  int get balanceCents => incomeCents - expenseCents;

  /// Solde projeté sur l'ensemble du mois (centimes entiers).
  int get projectedBalanceCents =>
      projectedIncomeCents - projectedExpenseCents;

  /// Taux d'épargne réalisé, aligné sur la définition de l'application :
  /// `(revenus - dépenses) / revenus`. Vaut 0 sans revenu.
  double get savingsRate {
    if (incomeCents <= 0) return 0;
    return (incomeCents - expenseCents) / incomeCents;
  }
}

/// Règles d'agrégation et libellés de la page Statistiques.
class StatisticsService {
  const StatisticsService._();

  /// Nombre de mois conservés dans l'historique affiché.
  static const int historyMonths = 12;

  /// Clé compacte d'un mois : `année * 12 + (mois - 1)`.
  ///
  /// L'offset de `-1` est indispensable : sans lui, décembre (12) déborderait
  /// sur l'année suivante au décodage (`cle ~/ 12` / `cle % 12`) et son
  /// étiquette d'axe afficherait « 0/26 » au lieu de « 12/25 ».
  static int monthKey(DateTime date) => date.year * 12 + (date.month - 1);

  /// Mois correspondant à une clé compacte.
  static DateTime monthFromKey(int key) =>
      DateTime(key ~/ 12, (key % 12) + 1);

  /// Étiquette d'axe compacte « MM/AA » (ex. « 12/25 »).
  static String monthLabel(int key) {
    final month = monthFromKey(key);
    final monthPart = month.month.toString().padLeft(2, '0');
    final yearPart = (month.year % 100).toString().padLeft(2, '0');
    return '$monthPart/$yearPart';
  }

  /// Titre long d'un mois (« Janvier 2026 »).
  static String monthTitle(DateTime month) {
    const names = [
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

    return '${names[month.month - 1]} ${month.year}';
  }

  /// Nombre de jours calendaires du mois.
  static int daysInMonth(DateTime month) =>
      DateTime(month.year, month.month + 1, 0).day;

  /// Nombre de jours écoulés dans le mois (aujourd'hui inclus si le mois est
  /// en cours).
  static int elapsedDays(DateTime month, {DateTime? now}) {
    final reference = now ?? DateTime.now();
    final isCurrentMonth =
        month.year == reference.year && month.month == reference.month;

    if (reference.isAfter(DateTime(month.year, month.month + 1, 0))) {
      return daysInMonth(month);
    }

    if (month.isAfter(reference)) return 0;

    return isCurrentMonth ? reference.day : daysInMonth(month);
  }

  /// Moyenne journalière calendaire (centimes), sur les jours écoulés.
  static double dailyAverageCents(int totalCents, int elapsedDays) {
    if (elapsedDays <= 0) return 0;
    return totalCents / elapsedDays;
  }

  /// Taux d'épargne, définition canonique de l'application :
  /// `(revenus - dépenses) / revenus`. Vaut 0 sans revenu déclaré.
  static double savingsRate(int incomeCents, int expenseCents) {
    if (incomeCents <= 0) return 0;
    return (incomeCents - expenseCents) / incomeCents;
  }

  /// Projection (ou réalisation) du mois sélectionné.
  ///
  /// - mois échu : les montants réalisés sont repris tels quels ;
  /// - mois en cours : extrapolation sur la base de la moyenne journalière ;
  /// - mois à venir : aucune projection (aucune donnée ne peut être devinée).
  static MonthProjection projectMonth({
    required DateTime month,
    required int incomeCents,
    required int expenseCents,
    DateTime? now,
  }) {
    final reference = now ?? DateTime.now();
    final totalDays = daysInMonth(month);
    final elapsed = elapsedDays(month, now: reference);

    if (elapsed <= 0) {
      return MonthProjection(
        status: ProjectionStatus.noData,
        incomeCents: incomeCents,
        expenseCents: expenseCents,
        projectedIncomeCents: incomeCents,
        projectedExpenseCents: expenseCents,
        elapsedDays: 0,
        totalDays: totalDays,
      );
    }

    final projectedIncome =
        (dailyAverageCents(incomeCents, elapsed) * totalDays).round();
    final projectedExpense =
        (dailyAverageCents(expenseCents, elapsed) * totalDays).round();

    final isRealized = elapsed >= totalDays;

    return MonthProjection(
      status: isRealized ? ProjectionStatus.realized : ProjectionStatus.projected,
      incomeCents: incomeCents,
      expenseCents: expenseCents,
      projectedIncomeCents: isRealized ? incomeCents : projectedIncome,
      projectedExpenseCents: isRealized ? expenseCents : projectedExpense,
      elapsedDays: elapsed,
      totalDays: totalDays,
    );
  }

  /// Part d'une catégorie dans le total des dépenses (0 à 1).
  ///
  /// Renvoie 0 lorsque le total est nul : une part ne peut pas être définie
  /// sur une base vide.
  static double share(num amount, num total) {
    if (total <= 0) return 0;
    return amount / total;
  }
}

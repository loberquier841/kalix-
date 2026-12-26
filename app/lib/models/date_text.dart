/// Format de date et premier jour de semaine choisis dans les réglages.
class DateText {
  static bool iso = false;
  static bool sundayFirst = false;

  static String day(DateTime d) {
    final dd = d.day.toString().padLeft(2, '0');
    final mm = d.month.toString().padLeft(2, '0');
    return iso ? '${d.year}-$mm-$dd' : '$dd/$mm/${d.year}';
  }

  /// Nombre de jours écoulés depuis le début de la semaine de [d].
  static int daysSinceWeekStart(DateTime d) =>
      sundayFirst ? d.weekday % 7 : d.weekday - 1;
}

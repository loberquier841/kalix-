/// Représentation monétaire canonique de TENΛ Budget.
///
/// Un montant est **toujours** stocké et manipulé comme un nombre entier de
/// centimes ([cents]). Les valeurs en euros ne sont produites qu'au moment de
/// l'affichage, jamais pour un calcul financier : additionner des `double`
/// introduit des erreurs d'arrondi (0,1 + 0,2 ≠ 0,3) qui finissent par
/// corrompre les totaux.
class Money {
  /// Nombre de centimes. Peut être négatif (remboursement, correction).
  final int cents;

  const Money.fromCents(this.cents);

  /// Construit un montant depuis une valeur en euros.
  ///
  /// Accepte un [num] uniquement pour les points d'entrée historiques (API
  /// existante) ; la conversion est arrondie au centime le plus proche et le
  /// résultat est ensuite manipulé exclusivement en entiers.
  factory Money.fromEuros(num euros) {
    if (euros is int) return Money.fromCents(euros * 100);
    return Money.fromCents((euros * 100).round());
  }

  static const Money zero = Money.fromCents(0);

  static final RegExp _currencyNoise = RegExp(r'[^0-9,.\-()]');
  static final RegExp _spaces = RegExp(r'[\s\u00A0\u202F]');

  /// Convertit une saisie utilisateur en centimes.
  ///
  /// Tolère les formats français et internationaux :
  /// `1 234,56 €`, `1.234,56`, `1234.56`, `-12,30`, `(12,30)`.
  /// Retourne `null` si la chaîne ne contient pas un montant exploitable.
  static int? tryParseToCents(String input) {
    var value = input.trim();
    if (value.isEmpty) return null;

    var negative = false;
    if (value.startsWith('(') && value.endsWith(')')) {
      negative = true;
      value = value.substring(1, value.length - 1);
    }
    if (value.startsWith('-')) {
      negative = !negative;
      value = value.substring(1);
    } else if (value.startsWith('+')) {
      value = value.substring(1);
    }

    value = value.replaceAll(_currencyNoise, '').replaceAll(_spaces, '');
    if (value.isEmpty) return null;

    final lastComma = value.lastIndexOf(',');
    final lastDot = value.lastIndexOf('.');

    if (lastComma >= 0 && lastDot >= 0) {
      // Le séparateur décimal est celui qui apparaît en dernier ; l'autre est
      // un séparateur de milliers.
      if (lastComma > lastDot) {
        value = value.replaceAll('.', '').replaceAll(',', '.');
      } else {
        value = value.replaceAll(',', '');
      }
    } else if (lastComma >= 0) {
      // Virgule seule : séparateur décimal à la française.
      value = value.replaceAll(',', '.');
    }

    // Une seule virgule/point restant : c'est le séparateur décimal.
    final parsed = double.tryParse(value);
    if (parsed == null || !parsed.isFinite) return null;

    final signed = negative ? -parsed : parsed;
    return (signed * 100).round();
  }

  /// Variante stricte de [tryParseToCents].
  static int parseToCents(String input) {
    final parsed = tryParseToCents(input);
    if (parsed == null) {
      throw FormatException('Montant illisible', input);
    }
    return parsed;
  }

  /// Valeur en euros. À réserver à l'affichage et aux API historiques.
  double get euros => cents / 100.0;

  /// Formate le montant en euros avec deux décimales.
  ///
  /// [symbol] ajoute `€`, [signed] force le signe `+` pour les valeurs
  /// positives (utile pour les écarts et les variations).
  /// Symbole de la devise d'affichage (les montants ne sont pas convertis).
  static String symbol = '€';

  String format({bool symbol = false, bool signed = false, bool group = false}) {
    final negative = cents < 0;
    final absolute = cents.abs();
    final units = absolute ~/ 100;
    final decimals = (absolute % 100).toString().padLeft(2, '0');

    final unitsText = group ? _groupDigits(units.toString()) : units.toString();
    final sign = negative ? '-' : (signed ? '+' : '');
    final symbolText = symbol ? '\u00A0${Money.symbol}' : '';

    return '$sign$unitsText,$decimals$symbolText';
  }

  static String _groupDigits(String digits) {
    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buffer.write('\u202F');
      buffer.write(digits[i]);
    }
    return buffer.toString();
  }

  Money operator +(Money other) => Money.fromCents(cents + other.cents);

  Money operator -(Money other) => Money.fromCents(cents - other.cents);

  Money operator -() => Money.fromCents(-cents);

  bool get isZero => cents == 0;

  @override
  bool operator ==(Object other) => other is Money && other.cents == cents;

  @override
  int get hashCode => cents.hashCode;

  @override
  String toString() => format(symbol: true);
}

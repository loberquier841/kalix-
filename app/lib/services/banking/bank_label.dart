/// Lecture des libellés bancaires : nom de commerçant et frais de la banque.
library;

const Map<String, String> _brands = {
  'carrefour': 'Carrefour',
  'leclerc': 'E.Leclerc',
  'auchan': 'Auchan',
  'intermarche': 'Intermarché',
  'monoprix': 'Monoprix',
  'franprix': 'Franprix',
  'lidl': 'Lidl',
  'aldi': 'Aldi',
  'picard': 'Picard',
  'decathlon': 'Decathlon',
  'fnac': 'Fnac',
  'ikea': 'Ikea',
  'amazon': 'Amazon',
  'netflix': 'Netflix',
  'spotify': 'Spotify',
  'sncf': 'SNCF',
  'ratp': 'RATP',
  'uber eats': 'Uber Eats',
  'uber': 'Uber',
  'deliveroo': 'Deliveroo',
  'mcdonald': 'McDonald’s',
  'boulanger': 'Boulanger',
  'leroy merlin': 'Leroy Merlin',
  'free mobile': 'Free Mobile',
  'bouygues': 'Bouygues',
  'edf': 'EDF',
  'engie': 'Engie',
};

String _plain(String label) => label
    .toLowerCase()
    .replaceAll(RegExp('[éèêë]'), 'e')
    .replaceAll(RegExp('[àâ]'), 'a')
    .replaceAll(RegExp('[îï]'), 'i')
    .replaceAll(RegExp('[ôö]'), 'o');

/// Nom d'enseigne reconnu, ou `null` : le libellé brut reste alors affiché.
String? merchantName(String label) {
  final s = _plain(label);
  for (final e in _brands.entries) {
    // Mot entier au début : « edf » ne doit pas matcher « bedford ».
    if (RegExp('(^|[^a-z])${e.key}(\$|[^a-z]|s)').hasMatch(s)) return e.value;
  }
  return null;
}

const String bankFeesCategory = 'Frais bancaires';
const String interestCategory = 'Intérêts';

/// Catégorie suggérée pour les frais prélevés ou les intérêts versés par la
/// banque. La personne la confirme ou la change avant d'accepter l'opération.
String? suggestBankCategory(String label, int amountCents) {
  final s = _plain(label);
  if (amountCents > 0) {
    return RegExp(r'\binterets?\b').hasMatch(s) ? interestCategory : null;
  }
  final fees = RegExp(
      r'\b(agios|frais (bancaires?|de tenue|d.intervention|de rejet)|'
      r'commission d.intervention|cotisation (carte|bancaire|compte|esprit|eurocompte)|'
      r'interets? debiteurs?)\b');
  return fees.hasMatch(s) ? bankFeesCategory : null;
}

/// Calculs de la synchronisation : ce qu'il faut envoyer et les conflits.
/// Fonctions pures, identiques sur toutes les plateformes.
library;

class SyncDelta {
  SyncDelta._();

  static const _key = 'transactions';

  static Iterable<Map> _rows(Map<String, dynamic> data) =>
      (data[_key] as List? ?? const []).cast<Map>();

  /// Identifiant → date de modification de chaque transaction.
  static Map<String, String> manifest(Map<String, dynamic> data) => {
        for (final row in _rows(data))
          if (row['id'] is String) row['id'] as String: '${row['updatedAt'] ?? ''}',
      };

  /// Retire les transactions que l'autre appareil possède déjà à l'identique
  /// ou dans une version plus récente. Le reste de l'instantané est inchangé.
  static Map<String, dynamic> filter(
      Map<String, dynamic> data, Map<String, String>? peer) {
    if (peer == null || data[_key] is! List) return data;
    bool needed(Map row) {
      final theirs = peer[row['id']];
      if (theirs == null) return true;
      final a = DateTime.tryParse('${row['updatedAt'] ?? ''}');
      if (a == null) return false;
      final b = DateTime.tryParse(theirs);
      return b == null || a.isAfter(b);
    }

    return {...data, _key: _rows(data).where(needed).toList()};
  }

  /// Transactions modifiées des deux côtés depuis le dernier accord : la plus
  /// récente est gardée, mais la personne doit le savoir.
  static int conflicts({
    required Map<String, String> local,
    required Map<String, String> incoming,
    required Map<String, String>? agreed,
  }) {
    if (agreed == null) return 0;
    var n = 0;
    incoming.forEach((id, theirs) {
      final base = agreed[id];
      final mine = local[id];
      if (base != null && mine != null && mine != base && theirs != base && mine != theirs) {
        n++;
      }
    });
    return n;
  }

  /// Nombre d'éléments par rubrique, pour le journal.
  static Map<String, int> counts(Map<String, dynamic> data) => {
        for (final entry in data.entries)
          if (entry.value is List && (entry.value as List).isNotEmpty)
            entry.key: (entry.value as List).length,
      };
}

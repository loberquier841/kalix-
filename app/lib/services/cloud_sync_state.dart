import 'package:shared_preferences/shared_preferences.dart';

/// Observabilité de la synchronisation du compte KALIX (cahier des charges,
/// chapitre 21 « Synchronisation et multi-appareils »).
///
/// Avant ceci, la version connue du compte n'existait qu'en mémoire
/// (`static int?` effacé à chaque redémarrage) et rien n'indiquait à la
/// personne quand la dernière synchronisation avait eu lieu — impossible de
/// diagnostiquer un problème ou de savoir si une reprise était nécessaire.
class CloudSyncState {
  static const _versionPrefix = 'kalix.cloud.sync.version.';
  static const _atPrefix = 'kalix.cloud.sync.at.';

  final int? version;
  final DateTime? at;

  const CloudSyncState({this.version, this.at});

  static Future<CloudSyncState> load(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final key = email.trim().toLowerCase();
    final v = prefs.getInt('$_versionPrefix$key');
    final iso = prefs.getString('$_atPrefix$key');
    return CloudSyncState(version: v, at: iso == null ? null : DateTime.tryParse(iso));
  }

  static Future<void> save(String email, int version) async {
    final prefs = await SharedPreferences.getInstance();
    final key = email.trim().toLowerCase();
    await prefs.setInt('$_versionPrefix$key', version);
    await prefs.setString('$_atPrefix$key', DateTime.now().toUtc().toIso8601String());
  }

  static Future<void> clear(String email) async {
    final prefs = await SharedPreferences.getInstance();
    final key = email.trim().toLowerCase();
    await prefs.remove('$_versionPrefix$key');
    await prefs.remove('$_atPrefix$key');
  }
}

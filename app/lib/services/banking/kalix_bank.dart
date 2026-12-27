import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../kalix_cloud_service.dart';
import 'remote_bank_connector.dart';
import 'remote_bank_service.dart';

/// Où en est la connexion bancaire pour cette personne.
enum BankAvailability { ready, needsAccount, notActivated }

/// La banque passe par le serveur KALIX : rien à régler, il suffit d'être
/// connecté à son compte. Un connecteur personnel, s'il est réglé, l'emporte.
class KalixBank {
  static Future<RemoteBankService> service(KalixCloudService cloud,
      {http.Client? client, SharedPreferences? prefs}) async {
    final preferences = prefs ?? await SharedPreferences.getInstance();
    final custom = BankConnectorSettings(preferences).baseUrl;
    final session = cloud.session;
    if ((custom != null && custom.isNotEmpty) || session == null) {
      return RemoteBankService.create(prefs: preferences, client: client);
    }
    final owned = _Bearer(client ?? http.Client(), session.token);
    return RemoteBankService(
      connector: RemoteBankConnector(
          client: owned, baseUrl: '${cloud.baseUrl}/api/bank'),
      prefs: preferences,
      ownedClient: owned,
    );
  }

  static Future<BankAvailability> availability(KalixCloudService cloud,
      {http.Client? client}) async {
    final prefs = await SharedPreferences.getInstance();
    final custom = BankConnectorSettings(prefs).baseUrl;
    if ((custom == null || custom.isEmpty) && cloud.session == null) {
      return BankAvailability.needsAccount;
    }
    RemoteBankService? bank;
    try {
      bank = await service(cloud, client: client, prefs: prefs);
      await bank.checkHealth();
      return BankAvailability.ready;
    } catch (_) {
      return BankAvailability.notActivated;
    } finally {
      bank?.dispose();
    }
  }
}

/// Ajoute le jeton du compte KALIX, uniquement vers le serveur KALIX.
class _Bearer extends http.BaseClient {
  final http.Client _inner;
  final String _token;
  _Bearer(this._inner, this._token);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    request.headers['authorization'] = 'Bearer $_token';
    return _inner.send(request);
  }

  @override
  void close() => _inner.close();
}

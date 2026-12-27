import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/services/banking/kalix_bank.dart';
import 'package:kalix/services/kalix_cloud_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('sans compte, activée ou non : le jeton ne part que vers KALIX',
      () async {
    SharedPreferences.setMockInitialValues({});
    final cloud = KalixCloudService(baseUrl: 'https://kalix.test');
    final seen = <http.Request>[];
    var status = 200;
    final client = MockClient((r) async {
      seen.add(r);
      return http.Response(
          status == 200 ? '{"status":"ok"}' : '{"error":{}}', status);
    });
    expect(await KalixBank.availability(cloud, client: client),
        BankAvailability.needsAccount);
    expect(seen, isEmpty);

    cloud.session = CloudSession('a@exemple.fr', 'jeton', 's', SecretKey(const [1]));
    expect(await KalixBank.availability(cloud, client: client),
        BankAvailability.ready);
    expect(seen.single.url.toString(), 'https://kalix.test/api/bank/health');
    expect(seen.single.headers['authorization'], 'Bearer jeton');

    status = 503;
    expect(await KalixBank.availability(cloud, client: client),
        BankAvailability.notActivated);
  });
}

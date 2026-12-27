import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/pages/cloud_account_page.dart';
import 'package:kalix/services/cloud_server_settings.dart';

void main() {
  test('hors web, le compte utilise le serveur par défaut sans erreur', () {
    expect(CloudAccountPage.service.baseUrl, CloudServerSettings.defaultUrl);
  });
}

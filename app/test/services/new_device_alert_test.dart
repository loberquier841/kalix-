import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/kalix_cloud_service.dart';
import 'package:kalix/services/new_device_alert.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('sans compte ouvert, aucune lecture et rien n’est retenu', () async {
    SharedPreferences.setMockInitialValues({});
    await NewDeviceAlert.check(KalixCloudService(baseUrl: 'https://exemple.invalid'));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('kalix_known_cloud_devices'), isNull);
  });

  test('la première liste sert de référence', () async {
    SharedPreferences.setMockInitialValues({});
    await NewDeviceAlert.announce(const []);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('kalix_known_cloud_devices'), isEmpty);
  });
}

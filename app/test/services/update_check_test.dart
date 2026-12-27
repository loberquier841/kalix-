import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/services/update_check.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('signale seule une version plus récente, une fois par jour', () async {
    SharedPreferences.setMockInitialValues({});
    var calls = 0;
    final client = MockClient((_) async {
      calls++;
      return http.Response('{"tag_name":"v2.0.0"}', 200);
    });
    final day = DateTime(2026, 12, 27);
    expect(await UpdateCheck.daily('1.0.0', client: client, now: day), '2.0.0');
    expect(await UpdateCheck.daily('1.0.0', client: client, now: day), isNull);
    expect(calls, 1);
  });
}

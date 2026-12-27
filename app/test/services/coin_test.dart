import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:kalix/services/coin_service.dart';
import 'package:kalix/services/crypto_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CryptoService.debugSetKey(null);
    CryptoService.useKeyStore(MemoryKeyStore());
  });

  test('quantités chiffrées sur l’appareil', () async {
    await CoinService.save(
        const [Coin('bitcoin', 'Bitcoin', 'BTC', 0.5, costCents: 100000)],
        userId: 'a');
    final raw = (await SharedPreferences.getInstance())
        .getString('kalix_coins_a')!;
    expect(raw, isNot(contains('bitcoin')));
    expect((await CoinService.load(userId: 'a')).single.quantity, 0.5);
    expect(await CoinService.load(userId: 'b'), isEmpty);
  });

  test('valeur au cours du jour, dernier cours gardé hors ligne', () async {
    const coins = [Coin('bitcoin', 'Bitcoin', 'BTC', 0.5)];
    final online = MockClient((_) async => http.Response(
        '{"bitcoin":{"eur":40000,"eur_24h_change":1.5}}', 200));
    var prices = await CoinService.prices(['bitcoin'], client: online);
    expect(CoinService.valueCents(coins, prices), 2000000);
    final offline = MockClient((_) async => http.Response('', 429));
    prices = await CoinService.prices(['bitcoin'], client: offline);
    expect(CoinService.valueCents(coins, prices), 2000000);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/balance_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('rien n’est écrit tant que le widget du solde est désactivé', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    String? value() => prefs.getString('kalix_widget_balance');
    await BalanceWidget.update(12345);
    expect(value(), isNull);
    await BalanceWidget.setEnabled(true);
    await BalanceWidget.update(12345);
    expect(value(), contains('123'));
    await BalanceWidget.setEnabled(false);
    expect(value(), isNull);
  });
}

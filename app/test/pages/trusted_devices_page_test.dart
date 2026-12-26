import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kalix/connect/pairing/secure_pairing_service.dart';
import 'package:kalix/pages/trusted_devices_page.dart';

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    useMemoryKeyStore();
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets(
      'l\'écran affiche un code d\'appairage valide, généré par le service',
      (tester) async {
    await tester.pumpWidget(
        const MaterialApp(home: TrustedDevicesPage()));
    await tester.pumpAndSettle();

    // Aucun code tant qu'on ne l'a pas demandé.
    expect(find.text('Générer un code'), findsOneWidget);

    await tester.tap(find.text('Générer un code'));
    await tester.pumpAndSettle();

    // Un code à 6 chiffres est affiché.
    final shown = tester
        .widgetList<SelectableText>(find.byType(SelectableText))
        .map((w) => w.data)
        .whereType<String>()
        .firstWhere((t) => RegExp(r'^\d{6}$').hasMatch(t));
    expect(shown.length, 6);

    // Le code affiché est bien celui généré par le service (pas une valeur
    // inventée à l'écran) : le service le reconnaît comme valide.
    expect(await SecurePairingService.instance.verifyPairingCode(shown),
        isTrue);
  });
}

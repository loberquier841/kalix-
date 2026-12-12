import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/widgets/transaction_quick_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    useMemoryKeyStore();
  });

  testWidgets(
    'la feuille de saisie rapide s’affiche avec un montant vide sans lever d’exception',
    (tester) async {
      tester.view.physicalSize = const Size(900, 1800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => showTenaQuickTransactionSheet(context),
                child: const Text('ouvrir'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('ouvrir'));
      await tester.pump(const Duration(milliseconds: 600));

      // Régression : _isValid parsait le montant vide avec le parseur strict
      // (FormatException « Montant illisible ») à chaque construction.
      expect(tester.takeException(), isNull);
      expect(find.byType(TenaQuickTransactionSheet), findsOneWidget);
    },
  );
}

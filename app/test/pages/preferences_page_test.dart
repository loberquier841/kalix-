import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/pages/preferences_page.dart';

void main() {
  testWidgets('la page s’ouvre avec le format de date par défaut', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: PreferencesPage()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('JJ/MM/AAAA'), 200,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('JJ/MM/AAAA'), findsOneWidget);
  });
}

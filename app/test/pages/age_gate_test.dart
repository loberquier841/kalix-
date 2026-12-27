import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/widgets/age_gate.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const app = AgeGate(
      child: MaterialApp(home: Scaffold(body: Text('dans l’application'))));

  testWidgets('sous 16 ans : l’application reste fermée', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('dans l’application'), findsNothing);
    await tester.tap(find.text('J’ai moins de 16 ans'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rien n’a été enregistré'), findsOneWidget);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  testWidgets('16 ans ou plus : entrée, et la question ne revient pas',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    await tester.tap(find.text('J’ai 16 ans ou plus'));
    await tester.pumpAndSettle();
    expect(find.text('dans l’application'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(app);
    await tester.pumpAndSettle();
    expect(find.text('dans l’application'), findsOneWidget);
  });
}

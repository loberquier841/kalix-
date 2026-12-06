import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/pages/lock_screen.dart';
import 'package:kalix/pages/security_page.dart';
import 'package:kalix/services/security_service.dart';

/// Service en mémoire : aucun plugin système n'est sollicité.
class _FakeSecurity extends SecurityService {
  String? pin;
  bool biometricsOn;
  bool biometricAvailable;
  bool biometricResult;
  bool removeCalled = false;
  int authenticateCalls = 0;

  _FakeSecurity({
    this.pin,
    this.biometricsOn = false,
    this.biometricAvailable = false,
    this.biometricResult = false,
  });

  @override
  Future<bool> hasPin() async => pin != null && pin!.isNotEmpty;

  @override
  Future<void> setPin(String value) async => pin = value;

  @override
  Future<bool> verifyPin(String value) async => pin == value;

  @override
  Future<void> removePin() async {
    removeCalled = true;
    pin = null;
    biometricsOn = false;
  }

  @override
  Future<bool> biometricsEnabled() async => biometricsOn;

  @override
  Future<void> setBiometricsEnabled(bool enabled) async {
    biometricsOn = enabled;
  }

  @override
  Future<bool> canUseBiometrics() async => biometricAvailable;

  @override
  Future<bool> hasBackupCode() async => false;

  @override
  Future<String> biometricLabel() async => 'Empreinte digitale';

  @override
  Future<bool> authenticateBiometric() async {
    authenticateCalls++;
    return biometricResult;
  }
}

void _configureView(WidgetTester tester) {
  tester.view.physicalSize = const Size(1200, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
}

/// Avance les animations sans attendre un état stable : les champs de PIN
/// ont le focus et leur curseur clignote indéfiniment, ce qui empêche
/// `pumpAndSettle` de se terminer.
Future<void> _pumpUi(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
  await tester.pump(const Duration(milliseconds: 300));
}

void main() {
  group('SecurityPage', () {
    testWidgets('crée un PIN et met à jour l’état affiché', (tester) async {
      _configureView(tester);
      final security = _FakeSecurity(biometricAvailable: true);

      await tester.pumpWidget(
        MaterialApp(home: SecurityPage(securityService: security, onLockRequested: () {})),
      );
      await _pumpUi(tester);

      expect(find.text('Créer un PIN'), findsOneWidget);

      await tester.tap(find.text('Créer un PIN'));
      await _pumpUi(tester);

      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(2));

      await tester.enterText(fields.at(0), '1234');
      await tester.enterText(fields.at(1), '1234');
      await tester.tap(find.text('Enregistrer'));
      await _pumpUi(tester);

      expect(security.pin, '1234');
      expect(find.text('PIN activé'), findsOneWidget);
      expect(find.text('Changer le PIN'), findsOneWidget);
    });

    testWidgets('refuse deux PIN différents', (tester) async {
      _configureView(tester);
      final security = _FakeSecurity();

      await tester.pumpWidget(
        MaterialApp(home: SecurityPage(securityService: security, onLockRequested: () {})),
      );
      await _pumpUi(tester);

      await tester.tap(find.text('Créer un PIN'));
      await _pumpUi(tester);

      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '1234');
      await tester.enterText(fields.at(1), '4321');
      await tester.tap(find.text('Enregistrer'));
      await _pumpUi(tester);

      expect(security.pin, isNull);
      expect(find.text('Les deux PIN ne correspondent pas.'), findsOneWidget);
      expect(find.text('Créer un PIN'), findsOneWidget);
    });

    testWidgets('la biométrie reste indisponible sans PIN', (tester) async {
      _configureView(tester);
      final security = _FakeSecurity(biometricAvailable: true);

      await tester.pumpWidget(
        MaterialApp(home: SecurityPage(securityService: security, onLockRequested: () {})),
      );
      await _pumpUi(tester);

      expect(
        find.text('Crée d’abord un PIN pour activer la biométrie.'),
        findsOneWidget,
      );

      final toggle = tester.widget<SwitchListTile>(
        find.byType(SwitchListTile),
      );
      expect(toggle.onChanged, isNull);
    });
  });

  group('LockScreen', () {
    testWidgets('refuse un mauvais PIN puis accepte le bon', (tester) async {
      _configureView(tester);
      final security = _FakeSecurity(pin: '1234');
      var unlocked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: LockScreen(
            securityService: security,
            onUnlocked: () => unlocked = true,
          ),
        ),
      );
      await _pumpUi(tester);

      await tester.enterText(find.byType(TextField), '9999');
      await tester.tap(find.text('Déverrouiller'));
      await _pumpUi(tester);

      expect(unlocked, isFalse);
      expect(find.text('PIN incorrect.'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('Déverrouiller'));
      await _pumpUi(tester);

      expect(unlocked, isTrue);
    });

    testWidgets('déverrouille par biométrie quand elle est activée',
        (tester) async {
      _configureView(tester);
      final security = _FakeSecurity(
        pin: '1234',
        biometricsOn: true,
        biometricAvailable: true,
        biometricResult: true,
      );
      var unlocked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: LockScreen(
            securityService: security,
            onUnlocked: () => unlocked = true,
          ),
        ),
      );
      await _pumpUi(tester);

      await tester.tap(find.text('Empreinte digitale'));
      await _pumpUi(tester);

      expect(security.authenticateCalls, 1);
      expect(unlocked, isTrue);
    });
  });
}

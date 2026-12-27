import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/pages/lock_screen.dart';
import 'package:kalix/pages/security_page.dart';
import 'package:kalix/services/security_service.dart';

/// Service en mémoire : aucun plugin système n'est sollicité.
class _FakeSecurity extends SecurityService {
  @override
  Future<bool> usesPassword() async => false;

  String? pin;
  String? backupCode;
  bool biometricsOn;
  bool biometricAvailable;
  bool biometricResult;
  bool removeCalled = false;
  int authenticateCalls = 0;

  /// État du compteur d'échecs, partagé entre deux instances pour simuler
  /// la persistance dans le trousseau à travers un redémarrage de l'app.
  final Map<String, String> lockoutState;

  _FakeSecurity({
    Map<String, String>? lockoutState,
    this.pin,
    this.backupCode,
    this.biometricsOn = false,
    this.biometricAvailable = false,
    this.biometricResult = false,
  }) : lockoutState = lockoutState ?? {};

  @override
  Future<int> getFailedPinAttempts() async =>
      int.tryParse(lockoutState['attempts'] ?? '') ?? 0;

  @override
  Future<DateTime?> getPinLockoutUntil() async {
    final stored = lockoutState['until'];
    return stored == null ? null : DateTime.tryParse(stored);
  }

  @override
  Future<DateTime?> recordFailedPinAttempt() async {
    final attempts = (int.tryParse(lockoutState['attempts'] ?? '') ?? 0) + 1;
    lockoutState['attempts'] = '$attempts';
    if (attempts >= 5) {
      final delaySeconds = attempts >= 8 ? 60 : (attempts >= 6 ? 15 : 5);
      final until = DateTime.now().add(Duration(seconds: delaySeconds));
      lockoutState['until'] = until.toIso8601String();
      return until;
    }
    return null;
  }

  @override
  Future<void> resetFailedPinAttempts() async {
    lockoutState.remove('attempts');
    lockoutState.remove('until');
  }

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
  Future<bool> hasBackupCode() async => backupCode != null && backupCode!.isNotEmpty;

  @override
  Future<void> setBackupCode(String code) async => backupCode = code;

  @override
  Future<bool> verifyBackupCode(String code) async => backupCode == code;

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

    testWidgets('retirer le PIN exige le code actuel', (tester) async {
      tester.view.physicalSize = const Size(1200, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final security = _FakeSecurity(pin: '2468');
      await tester.pumpWidget(
        MaterialApp(home: SecurityPage(securityService: security, onLockRequested: () {})),
      );
      await tester.pumpAndSettle();

      Future<void> askRemoval(String code) async {
        await tester.tap(find.text('Retirer le PIN').first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Retirer le PIN').last);
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).last, code);
        await tester.tap(find.text('Vérifier'));
        await tester.pumpAndSettle();
      }

      await askRemoval('0000');
      expect(security.removeCalled, isFalse);

      await askRemoval('2468');
      expect(security.removeCalled, isTrue);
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

    testWidgets(
        'la temporisation après échecs survit à un redémarrage de l’écran (KALIX-F00401–00450)',
        (tester) async {
      _configureView(tester);
      final sharedLockoutState = <String, String>{};
      var unlocked = false;

      await tester.pumpWidget(
        MaterialApp(
          home: LockScreen(
            securityService:
                _FakeSecurity(pin: '1234', lockoutState: sharedLockoutState),
            onUnlocked: () => unlocked = true,
          ),
        ),
      );
      await _pumpUi(tester);

      for (var i = 0; i < 5; i++) {
        await tester.enterText(find.byType(TextField), '0000');
        await tester.tap(find.text('Déverrouiller'));
        await _pumpUi(tester);
      }
      expect(sharedLockoutState['until'], isNotNull);

      // Nouvel écran avec un nouveau service, mais le même trousseau sous-
      // jacent : avant ce correctif, un redémarrage de l'app remettait le
      // compteur à zéro (état en mémoire du widget) et la temporisation
      // disparaissait silencieusement.
      await tester.pumpWidget(
        MaterialApp(
          home: LockScreen(
            securityService:
                _FakeSecurity(pin: '1234', lockoutState: sharedLockoutState),
            onUnlocked: () => unlocked = true,
          ),
        ),
      );
      await _pumpUi(tester);

      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('Déverrouiller'));
      await _pumpUi(tester);

      expect(unlocked, isFalse);
      expect(find.textContaining('Trop de tentatives'), findsOneWidget);
    });

    testWidgets(
        'le code de secours partage la temporisation du PIN et se bloque après 5 échecs (KALIX-F00901–00950)',
        (tester) async {
      _configureView(tester);
      final security = _FakeSecurity(pin: '1234', backupCode: 'ABCD1234');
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

      Future<void> tryWrongBackupCode() async {
        await tester.tap(find.text('Utiliser un code de secours'));
        await _pumpUi(tester);
        await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'mauvais',
        );
        await tester.tap(find.descendant(
            of: find.byType(AlertDialog), matching: find.text('Déverrouiller')));
        await _pumpUi(tester);
      }

      // Avant le correctif, le code de secours n'avait aucune limite de
      // tentatives : seul le compteur du PIN se bloquait, jamais celui-ci.
      for (var i = 0; i < 4; i++) {
        await tryWrongBackupCode();
        expect(find.text('Code incorrect'), findsOneWidget);
        await tester.tap(find.descendant(
            of: find.byType(AlertDialog), matching: find.text('Annuler')));
        await _pumpUi(tester);
      }

      // 5e échec : la même temporisation que le PIN se déclenche désormais,
      // et le dialogue se ferme automatiquement.
      await tryWrongBackupCode();
      expect(find.byType(AlertDialog), findsNothing);
      expect(find.textContaining('Trop de tentatives'), findsOneWidget);

      // Le bon PIN ne contourne pas la temporisation déclenchée par le code
      // de secours : les deux partagent le même compteur.
      await tester.enterText(find.byType(TextField), '1234');
      await tester.tap(find.text('Déverrouiller'));
      await _pumpUi(tester);
      expect(unlocked, isFalse);
      expect(find.textContaining('Trop de tentatives'), findsOneWidget);
    });
  });
}

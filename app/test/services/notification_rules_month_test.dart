import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/services/notification_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/memory_key_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  List<BudgetNotification> overspendAt(DateTime now) =>
      NotificationRules.checkBudgets(
        spentByCategory: {'Courses': 450},
        budgetByCategory: {'Courses': 300},
        now: now,
      );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    useMemoryKeyStore();
  });

  const storageKey = 'tena_budget_notifications_u';

  test('les alertes sont chiffrées au repos', () async {
    await NotificationService.pushNew(overspendAt(DateTime(2026, 2, 10)), userId: 'u');

    final stored = (await SharedPreferences.getInstance()).getStringList(storageKey)!;
    expect(stored.single, startsWith('tena1:'));
    expect(stored.single, isNot(contains('Courses')));
  });

  test('les alertes en clair d’une ancienne version sont relues puis chiffrées', () async {
    SharedPreferences.setMockInitialValues({
      storageKey: [
        '{"id":"a","title":"Budget dépassé : Courses","message":"450 €",'
            '"severity":"critical","createdAt":"2026-02-10T00:00:00.000","pageIndex":1}',
      ],
    });

    final read = await NotificationService.getNotifications(userId: 'u');
    expect(read.single.title, 'Budget dépassé : Courses');

    final stored = (await SharedPreferences.getInstance()).getStringList(storageKey)!;
    expect(stored.single, startsWith('tena1:'));
  });

  test('le même dépassement est de nouveau signalé le mois suivant', () async {
    await NotificationService.pushNew(overspendAt(DateTime(2026, 2, 10)), userId: 'u');
    await NotificationService.pushNew(overspendAt(DateTime(2026, 3, 10)), userId: 'u');

    expect(await NotificationService.getNotifications(userId: 'u'), hasLength(2));
  });

  test('il n’est pas dupliqué dans le même mois', () async {
    await NotificationService.pushNew(overspendAt(DateTime(2026, 2, 10)), userId: 'u');
    await NotificationService.pushNew(overspendAt(DateTime(2026, 2, 20)), userId: 'u');

    expect(await NotificationService.getNotifications(userId: 'u'), hasLength(1));
  });

  test('une famille d’alertes coupée le reste, puis se réactive, par profil', () async {
    await NotificationService.setKindEnabled(NotificationKind.goals, false, userId: 'u');
    expect(await NotificationService.mutedKinds(userId: 'u'), {NotificationKind.goals});
    expect(await NotificationService.mutedKinds(userId: 'autre'), isEmpty);

    await NotificationService.setKindEnabled(NotificationKind.goals, true, userId: 'u');
    expect(await NotificationService.mutedKinds(userId: 'u'), isEmpty);
  });

  test('le solde négatif est de nouveau signalé le mois suivant', () {
    String idAt(DateTime now) => NotificationRules.checkNegativeBalance(
        income: 100, expenses: 200, now: now).single.id;

    expect(idAt(DateTime(2026, 2)), isNot(idAt(DateTime(2026, 3))));
  });
}

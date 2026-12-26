import 'package:flutter_test/flutter_test.dart';
import 'package:kalix/models/profile_permissions.dart';

void main() {
  test('aller-retour JSON ; absent = refusé', () {
    const p = ProfilePermissions(bankAccess: false);
    final back = ProfilePermissions.fromJson(p.toJson());
    expect(back.bankAccess, isFalse);
    expect(back.editBudgets, isTrue);
    expect(ProfilePermissions.fromJson({}).exportData, isFalse);
  });
}

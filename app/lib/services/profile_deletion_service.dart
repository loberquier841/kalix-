import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'app_scope.dart';
import 'database_service.dart';
import 'document_service.dart';
import 'security_service.dart';

/// Suppression définitive d'un profil local et de toutes ses données.
class ProfileDeletionService {
  ProfileDeletionService._();

  static Future<void> delete(String userId,
      {SecurityService? securityService}) async {
    if (userId == AppScope.defaultUserId) {
      throw ArgumentError('Le profil principal ne peut pas être supprimé.');
    }
    // Ordre voulu : si une étape échoue, le profil reste dans la liste et la
    // suppression peut être relancée.
    await DatabaseService.instance.purgeUserData(userId);

    final root = await DocumentService.documentsRoot();
    final folder = Directory(p.join(root, userId));
    if (await folder.exists()) await folder.delete(recursive: true);

    final prefs = await SharedPreferences.getInstance();
    for (final key in prefs.getKeys().toList()) {
      if (key.endsWith('_$userId')) await prefs.remove(key);
    }

    await (securityService ?? SecurityService()).removeProfilePin(userId);
    await AppScope.removeProfileEntry(userId);
  }
}

import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/platform_info.dart';
import 'backup_service.dart';
import 'database_service.dart';

/// Une sauvegarde chiffrée par jour, à l'ouverture de KALIX, les sept
/// dernières conservées. Elles sont chiffrées avec la clé de l'appareil : elles
/// protègent d'une erreur ou d'une base abîmée, pas de la perte de l'appareil.
class AutoBackupService {
  AutoBackupService._();

  static const int keep = 7;

  static String _enabledKey(String userId) => 'auto_backup.enabled.$userId';

  static String _prefix(String userId) =>
      'kalix_auto_${userId.replaceAll(RegExp(r'[^A-Za-z0-9-]'), '-')}_';

  static Future<bool> isEnabled({required String userId}) async =>
      (await SharedPreferences.getInstance()).getBool(_enabledKey(userId)) ??
      true;

  static Future<void> setEnabled(bool enabled, {required String userId}) async {
    await (await SharedPreferences.getInstance())
        .setBool(_enabledKey(userId), enabled);
  }

  static bool _running = false;

  /// Renvoie le fichier créé, ou `null` s'il n'y avait rien à faire.
  static Future<File?> runIfDue({
    required String userId,
    DateTime? at,
    String? inDirectory,
  }) async {
    if (PlatformInfo.isWeb || _running) return null;
    _running = true;
    try {
      if (!await isEnabled(userId: userId)) return null;
      final now = at ?? DateTime.now();
      String two(int v) => v.toString().padLeft(2, '0');
      final name =
          '${_prefix(userId)}${now.year}-${two(now.month)}-${two(now.day)}';
      final directory =
          inDirectory ?? await BackupService.defaultDirectory;

      Future<List<File>> existing() async {
        final files = [
          for (final f in await BackupService.listBackupFiles(directory: directory))
            if (p.basename(f.path).startsWith(_prefix(userId))) f,
        ]..sort((a, b) => p.basename(a.path).compareTo(p.basename(b.path)));
        return files;
      }

      if ((await existing()).any((f) => p.basename(f.path).startsWith(name))) {
        return null;
      }
      // Une base vide n'a rien à protéger, et ne doit pas chasser les
      // sauvegardes d'avant un éventuel effacement.
      final transactions =
          await DatabaseService.instance.getTransactions(userId: userId);
      if (transactions.isEmpty) return null;

      final created = await BackupService.createBackupFile(
        encrypt: true,
        directory: directory,
        fileName: name,
        userId: userId,
      );
      final files = await existing();
      for (var i = 0; i < files.length - keep; i++) {
        await BackupService.deleteBackupFile(files[i]);
      }
      return created;
    } finally {
      _running = false;
    }
  }
}

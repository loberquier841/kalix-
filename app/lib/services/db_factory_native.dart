import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../core/platform_info.dart';

/// Prépare la fabrique de bases : SQLite FFI sur ordinateur ; sur mobile, la
/// fabrique par défaut de `sqflite` est conservée.
Future<void> initDatabaseFactory() async {
  if (PlatformInfo.isDesktopNative) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }
}

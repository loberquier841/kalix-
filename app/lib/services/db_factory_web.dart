import 'package:sqflite_common/sqflite.dart';
import 'package:sqflite_common_ffi_web/sqflite_ffi_web.dart';

/// Navigateur : SQLite compilé en WebAssembly, stocké dans IndexedDB.
/// Nécessite `sqlite3.wasm` dans `web/` (voir docs/WEB_APP_STUDY.md).
/// Le stockage du navigateur n'est pas garanti durable : sauvegardes chiffrées
/// régulières indispensables.
Future<void> initDatabaseFactory() async {
  databaseFactory = databaseFactoryFfiWebNoWebWorker;
}

import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class AppDatabase {
  final String path;
  AppDatabase(this.path);

  Future<Database> open() async {
    final db = await databaseFactoryFfi.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (database, version) async {
          await database.execute('PRAGMA foreign_keys = ON');
          for (final sql in desktopSchema) {
            await database.execute(sql);
          }
        },
        onOpen: (database) async {
          await database.execute('PRAGMA foreign_keys = ON');
        },
      ),
    );
    return db;
  }
}

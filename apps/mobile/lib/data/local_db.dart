import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalDb {
  final String path;
  LocalDb(this.path);

  Future<Database> open() async {
    return openDatabase(
      p.join(path, 'fotosync_queue.sqlite'),
      version: 1,
      onCreate: (db, version) async {
        for (final sql in mobileSchema) {
          await db.execute(sql);
        }
      },
    );
  }
}
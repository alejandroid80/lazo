import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalDb {
  final String path;
  LocalDb(this.path);

  Future<Database> open() async {
    return openDatabase(
      p.join(path, 'fotosync_queue.sqlite'),
      version: 3,
      onCreate: (db, version) async {
        for (final sql in mobileSchema) {
          await db.execute(sql);
        }
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(createSyncedTable);
          await db.execute('CREATE INDEX IF NOT EXISTS idx_synced_media_sha256 ON synced_media(sha256)');
        }
        if (oldVersion < 3) {
          await db.execute('ALTER TABLE pending_uploads ADD COLUMN asset_id TEXT');
          try { await db.execute('ALTER TABLE synced_media ADD COLUMN original_name TEXT NOT NULL DEFAULT \'\''); } catch (_) {}
          try { await db.execute('ALTER TABLE synced_media ADD COLUMN asset_id TEXT'); } catch (_) {}
        }
      },
    );
  }
}
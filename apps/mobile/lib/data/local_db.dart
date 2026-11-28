import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalDb {
  final String path;
  LocalDb(this.path);

  Future<Database> open({bool singleInstance = true}) async {
    return openDatabase(
      p.join(path, 'fotosync_queue.sqlite'),
      version: 4,
      singleInstance: singleInstance,
      onCreate: (db, version) async {
        for (final sql in mobileSchema) {
          await db.execute(sql);
        }
        await db.execute(
          'CREATE UNIQUE INDEX idx_pending_uploads_local_uri ON pending_uploads(local_uri)',
        );
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute(createSyncedTable);
          await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_synced_media_sha256 ON synced_media(sha256)',
          );
        }
        if (oldVersion < 3) {
          await db.execute(
            'ALTER TABLE pending_uploads ADD COLUMN asset_id TEXT',
          );
          try {
            await db.execute(
              'ALTER TABLE synced_media ADD COLUMN original_name TEXT NOT NULL DEFAULT \'\'',
            );
          } catch (_) {}
          try {
            await db.execute(
              'ALTER TABLE synced_media ADD COLUMN asset_id TEXT',
            );
          } catch (_) {}
        }
        if (oldVersion < 4) {
          await db.execute(
            'DELETE FROM pending_uploads WHERE id NOT IN '
            '(SELECT MIN(id) FROM pending_uploads GROUP BY local_uri)',
          );
          await db.execute(
            'CREATE UNIQUE INDEX IF NOT EXISTS idx_pending_uploads_local_uri '
            'ON pending_uploads(local_uri)',
          );
        }
      },
    );
  }
}

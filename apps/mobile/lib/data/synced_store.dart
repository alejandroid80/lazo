import 'package:sqflite/sqflite.dart';

class SyncedStore {
  final Database _db;
  SyncedStore(this._db);

  Future<void> markSynced(String localUri, String sha256, {String originalName = ''}) async {
    await _db.insert(
      'synced_media',
      {
        'local_uri': localUri,
        'sha256': sha256,
        'original_name': originalName,
        'synced_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Set<String>> allUris() async {
    final rows = await _db.query('synced_media', columns: ['local_uri']);
    return rows.map((r) => r['local_uri'] as String).toSet();
  }

  Future<bool> isSynced(String localUri) async {
    final rows = await _db.query('synced_media',
        columns: ['id'], where: 'local_uri = ?', whereArgs: [localUri], limit: 1);
    return rows.isNotEmpty;
  }
}

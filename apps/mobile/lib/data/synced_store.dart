import 'package:sqflite/sqflite.dart';

class SyncedStore {
  final Database _db;
  SyncedStore(this._db);

  Future<void> markSynced(
    String localUri,
    String sha256, {
    String originalName = '',
    String? assetId,
  }) async {
    await _db.insert('synced_media', {
      'local_uri': localUri,
      'sha256': sha256,
      'original_name': originalName,
      'asset_id': assetId,
      'synced_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<Set<String>> allUris() async {
    final rows = await _db.query('synced_media', columns: ['local_uri']);
    return rows.map((r) => r['local_uri'] as String).toSet();
  }

  Future<List<Map<String, Object?>>> syncedItems() async {
    return _db.query('synced_media', orderBy: 'synced_at DESC');
  }

  Future<int> count() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS count FROM synced_media',
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> removeByLocalUri(String localUri) async {
    await _db.delete(
      'synced_media',
      where: 'local_uri = ?',
      whereArgs: [localUri],
    );
  }

  Future<bool> isSynced(String localUri) async {
    final rows = await _db.query(
      'synced_media',
      columns: ['id'],
      where: 'local_uri = ?',
      whereArgs: [localUri],
      limit: 1,
    );
    return rows.isNotEmpty;
  }
}

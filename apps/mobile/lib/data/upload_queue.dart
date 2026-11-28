import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:sqflite/sqflite.dart';

class UploadQueue {
  final Database _db;
  UploadQueue(this._db);

  Future<void> enqueue(PendingUpload item) => _db.insert(
    'pending_uploads',
    item.toDb(),
    conflictAlgorithm: ConflictAlgorithm.ignore,
  );

  Future<List<PendingUpload>> pending() async {
    final rows = await _db.query('pending_uploads', orderBy: 'created_at ASC');
    return rows.map(PendingUpload.fromDb).toList();
  }

  Future<int> pendingCount() async {
    final rows = await _db.rawQuery(
      'SELECT COUNT(*) AS count FROM pending_uploads',
    );
    return Sqflite.firstIntValue(rows) ?? 0;
  }

  Future<void> update(int id, Map<String, Object?> values) =>
      _db.update('pending_uploads', values, where: 'id = ?', whereArgs: [id]);

  Future<void> remove(int id) =>
      _db.delete('pending_uploads', where: 'id = ?', whereArgs: [id]);

  Future<void> clear() => _db.delete('pending_uploads');
}

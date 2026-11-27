import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class AlbumRepository {
  final Database _db;
  AlbumRepository(this._db);

  Future<int> create(String name) => _db.insert('albums', {
        'name': name,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });

  Future<List<Album>> list() async {
    final rows = await _db.query('albums', orderBy: 'created_at DESC');
    return rows.map(Album.fromDb).toList();
  }

  Future<void> rename(int id, String name) =>
      _db.update('albums', {'name': name}, where: 'id = ?', whereArgs: [id]);

  Future<void> delete(int id) => _db.delete('albums', where: 'id = ?', whereArgs: [id]);

  Future<void> addMedia(int albumId, int mediaId) => _db.insert('album_media', {
        'album_id': albumId,
        'media_id': mediaId,
        'added_at': DateTime.now().millisecondsSinceEpoch,
      }, conflictAlgorithm: ConflictAlgorithm.ignore);

  Future<void> removeMedia(int albumId, int mediaId) => _db.delete(
        'album_media',
        where: 'album_id = ? AND media_id = ?',
        whereArgs: [albumId, mediaId],
      );
}

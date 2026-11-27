import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MediaRepository {
  final Database _db;
  final PathLayout _layout;
  MediaRepository(this._db, this._layout);

  Future<int> insert(MediaItem item) async {
    await _db.insert('media', item.toDb(), conflictAlgorithm: ConflictAlgorithm.ignore);
    final rows = await _db.query('media', columns: ['id'], where: 'sha256 = ?', whereArgs: [item.sha256]);
    return rows.first['id'] as int;
  }

  Future<int?> idByHash(String sha256) async {
    final rows = await _db.query('media', columns: ['id'], where: 'sha256 = ?', whereArgs: [sha256]);
    return rows.isEmpty ? null : rows.first['id'] as int;
  }

  Future<List<MediaItem>> list({String? query, bool? favorite, int? albumId}) async {
    final clauses = <String>[];
    final args = <Object?>[];
    if (query != null && query.isNotEmpty) {
      clauses.add('m.original_name LIKE ?');
      args.add('%$query%');
    }
    if (favorite == true) {
      clauses.add('m.favorite = 1');
    }
    if (albumId != null) {
      clauses.add('EXISTS (SELECT 1 FROM album_media am WHERE am.media_id = m.id AND am.album_id = ?)');
      args.add(albumId);
    }
    final rows = await _db.query(
      'media m',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : args,
      orderBy: 'm.taken_at DESC',
    );
    return rows.map(MediaItem.fromDb).toList();
  }

  Future<void> setFavorite(int id, bool value) async {
    await _db.update('media', {'favorite': value ? 1 : 0}, where: 'id = ?', whereArgs: [id]);
  }

  String absolutePath(MediaItem item) => p.join(_layout.base.path, item.relativePath);
}

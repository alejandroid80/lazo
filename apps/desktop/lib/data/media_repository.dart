import 'dart:io';

import 'package:lazo_core/lazo_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

class MediaRepository {
  final Database _db;
  final PathLayout _layout;
  MediaRepository(this._db, this._layout);

  Future<int> insert(MediaItem item) async {
    await _db.insert(
      'media',
      item.toDb(),
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
    final rows = await _db.query(
      'media',
      columns: ['id'],
      where: 'sha256 = ?',
      whereArgs: [item.sha256],
    );
    return rows.first['id'] as int;
  }

  Future<int?> idByHash(String sha256) async {
    final rows = await _db.query(
      'media',
      columns: ['id'],
      where: 'sha256 = ?',
      whereArgs: [sha256],
    );
    return rows.isEmpty ? null : rows.first['id'] as int;
  }

  Future<MediaItem?> byHash(String sha256) async {
    final rows = await _db.query(
      'media',
      where: 'sha256 = ?',
      whereArgs: [sha256],
    );
    return rows.isEmpty ? null : MediaItem.fromDb(rows.first);
  }

  /// Comprueba que el archivo sigue en disco con el tamaño original.
  Future<bool> isIntact(MediaItem item) async {
    final stat = await File(absolutePath(item)).stat();
    return stat.type == FileSystemEntityType.file && stat.size == item.size;
  }

  Future<List<MediaItem>> list({
    String? query,
    bool? favorite,
    int? albumId,
    String? yearMonth,
    String orderBy = 'taken_desc',
  }) async {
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
      clauses.add(
        'EXISTS (SELECT 1 FROM album_media am WHERE am.media_id = m.id AND am.album_id = ?)',
      );
      args.add(albumId);
    }
    if (yearMonth != null && yearMonth.isNotEmpty) {
      // taken_at is ms; filter by UTC year-month
      final parts = yearMonth.split('-');
      if (parts.length == 2) {
        final year = int.tryParse(parts[0]);
        final month = int.tryParse(parts[1]);
        if (year != null && month != null) {
          final start = DateTime.utc(year, month).millisecondsSinceEpoch;
          final end = DateTime.utc(
            month == 12 ? year + 1 : year,
            month == 12 ? 1 : month + 1,
          ).millisecondsSinceEpoch;
          clauses.add('m.taken_at >= ? AND m.taken_at < ?');
          args.addAll([start, end]);
        }
      }
    }
    final order = switch (orderBy) {
      'taken_asc' => 'm.taken_at ASC',
      'name_asc' => 'm.original_name COLLATE NOCASE ASC',
      'name_desc' => 'm.original_name COLLATE NOCASE DESC',
      _ => 'm.taken_at DESC',
    };
    final rows = await _db.query(
      'media m',
      where: clauses.isEmpty ? null : clauses.join(' AND '),
      whereArgs: clauses.isEmpty ? null : args,
      orderBy: order,
    );
    return rows.map(MediaItem.fromDb).toList();
  }

  Future<List<String>> listYearMonths() async {
    final rows = await _db.rawQuery(
      "SELECT DISTINCT strftime('%Y-%m', taken_at / 1000, 'unixepoch') AS ym FROM media ORDER BY ym DESC",
    );
    return rows
        .map((r) => r['ym'] as String)
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Future<void> deleteMedia(MediaItem item) async {
    if (item.id == null) return;
    await _db.delete('media', where: 'id = ?', whereArgs: [item.id]);
    final file = File(absolutePath(item));
    if (await file.exists()) await file.delete();
    for (final thumb in [
      _layout.thumb(item.sha256),
      _layout.videoThumb(item.sha256),
    ]) {
      if (await thumb.exists()) await thumb.delete();
    }
  }

  Future<void> setFavorite(int id, bool value) async {
    await _db.update(
      'media',
      {'favorite': value ? 1 : 0},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  String absolutePath(MediaItem item) =>
      p.join(_layout.base.path, item.relativePath);
}

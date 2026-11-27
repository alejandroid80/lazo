import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/data/database.dart';
import 'package:foto_sync_desktop/data/album_repository.dart';
import 'package:foto_sync_desktop/data/media_repository.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() => sqfliteFfiInit());

  test('media repository inserta, deduplica, busca y marca favorito', () async {
    final db = await AppDatabase(inMemoryDatabasePath).open();
    final layout = PathLayout(await Directory.systemTemp.createTemp('fs_repo_'));
    final repo = MediaRepository(db, layout);
    final id = await repo.insert(MediaItem(
      sha256: 'abc',
      originalName: 'verano.jpg',
      relativePath: 'media/2026/07/abc.jpg',
      mime: 'image/jpeg',
      size: 10,
      takenAt: 100,
      importedAt: 200,
    ));
    expect(id, greaterThan(0));
    final again = await repo.insert(MediaItem(
      sha256: 'abc',
      originalName: 'otro.jpg',
      relativePath: 'media/2026/07/abc.jpg',
      mime: 'image/jpeg',
      size: 10,
      takenAt: 100,
      importedAt: 200,
    ));
    expect(again, id);
    expect((await repo.list()).length, 1);
    expect((await repo.list(query: 'verano')).length, 1);
    expect((await repo.list(query: 'invierno')).isEmpty, isTrue);
    await repo.setFavorite(id, true);
    expect((await repo.list(favorite: true)).length, 1);
    expect(await repo.idByHash('abc'), id);
    await db.close();
  });

  test('album repository crea, añade, lista y borra con cascada', () async {
    final db = await AppDatabase(inMemoryDatabasePath).open();
    final layout = PathLayout(await Directory.systemTemp.createTemp('fs_alb_'));
    final media = MediaRepository(db, layout);
    final albums = AlbumRepository(db);
    final mediaId = await media.insert(MediaItem(
      sha256: 'xyz',
      originalName: 'a.png',
      relativePath: 'media/2026/11/xyz.png',
      mime: 'image/png',
      size: 5,
      takenAt: 100,
      importedAt: 200,
    ));
    final albumId = await albums.create('Viaje');
    await albums.addMedia(albumId, mediaId);
    expect((await albums.list()).single.name, 'Viaje');
    expect((await media.list(albumId: albumId)).length, 1);
    await albums.rename(albumId, 'Viaje 2026');
    expect((await albums.list()).single.name, 'Viaje 2026');
    await albums.delete(albumId);
    expect((await albums.list()).isEmpty, isTrue);
    expect((await db.query('album_media')).isEmpty, isTrue);
    await db.close();
  });
}

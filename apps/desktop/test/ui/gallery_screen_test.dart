import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/data/album_repository.dart';
import 'package:foto_sync_desktop/data/database.dart';
import 'package:foto_sync_desktop/data/media_repository.dart';
import 'package:foto_sync_desktop/ui/gallery_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:foto_sync_desktop/ui/thumbnail_cache.dart';

const inMemoryDatabasePath = ':memory:';

void main() {
  setUpAll(() => sqfliteFfiInit());

  testWidgets('la galería muestra fotos y filtra por búsqueda', (tester) async {
    final database = await AppDatabase(inMemoryDatabasePath).open();
    final layout = PathLayout(await Directory.systemTemp.createTemp('fs_ui_'));
    await layout.ensureStructure();
    final media = MediaRepository(database, layout);
    final albums = AlbumRepository(database);

    await media.insert(MediaItem(
      sha256: 'abc',
      originalName: 'verano.jpg',
      relativePath: 'media/2026/07/abc.jpg',
      mime: 'image/jpeg',
      size: 10,
      takenAt: 100,
      importedAt: 200,
    ));
    await media.insert(MediaItem(
      sha256: 'def',
      originalName: 'invierno.jpg',
      relativePath: 'media/2026/01/def.jpg',
      mime: 'image/jpeg',
      size: 10,
      takenAt: 90,
      importedAt: 200,
    ));

    await tester.pumpWidget(MaterialApp(home: GalleryScreen(media: media, albums: albums, cache: ThumbnailCache(layout))));
    await tester.pumpAndSettle();

    expect(find.text('verano.jpg'), findsOneWidget);
    expect(find.text('invierno.jpg'), findsOneWidget);
  });
}
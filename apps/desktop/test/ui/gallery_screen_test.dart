import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lazo_core/lazo_core.dart';
import 'package:lazo_desktop/data/album_repository.dart';
import 'package:lazo_desktop/data/database.dart';
import 'package:lazo_desktop/data/media_repository.dart';
import 'package:lazo_desktop/ui/album_screen.dart';
import 'package:lazo_desktop/ui/gallery_screen.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:lazo_desktop/ui/thumbnail_cache.dart';
import 'package:lazo_desktop/ui/video_player_view.dart';

/// Cada test usa su propia BD en un directorio temporal: ':memory:' se
/// reutiliza entre aperturas y el segundo test veía los datos del primero.
class _Fixture {
  final Database db;
  final Directory dir;
  final MediaRepository media;
  final AlbumRepository albums;
  final ThumbnailCache cache;
  _Fixture(this.db, this.dir, this.media, this.albums, this.cache);

  Future<void> dispose() async {
    await db.close();
    await dir.delete(recursive: true);
  }
}

void main() {
  setUpAll(() => sqfliteFfiInit());

  /// La BD y el disco son I/O real: fuera de runAsync la zona FakeAsync los
  /// congela y el test no termina nunca.
  Future<_Fixture> setUpFixture(WidgetTester tester) async {
    late Database db;
    late Directory dir;
    await tester.runAsync(() async {
      dir = await Directory.systemTemp.createTemp('fs_ui_');
      db = await AppDatabase('${dir.path}/library.sqlite').open();
      await PathLayout(dir).ensureStructure();
    });
    final layout = PathLayout(dir);
    return _Fixture(
      db,
      dir,
      MediaRepository(db, layout),
      AlbumRepository(db),
      ThumbnailCache(layout),
    );
  }

  testWidgets('la galería muestra fotos y filtra por búsqueda', (tester) async {
    final fixture = await setUpFixture(tester);

    await tester.runAsync(() async {
      await fixture.media.insert(
        MediaItem(
          sha256: 'abc',
          originalName: 'verano.jpg',
          relativePath: 'media/2026/07/abc.jpg',
          mime: 'image/jpeg',
          size: 10,
          takenAt: 100,
          importedAt: 200,
        ),
      );
      await fixture.media.insert(
        MediaItem(
          sha256: 'def',
          originalName: 'invierno.jpg',
          relativePath: 'media/2026/01/def.jpg',
          mime: 'image/jpeg',
          size: 10,
          takenAt: 90,
          importedAt: 200,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: GalleryScreen(
            media: fixture.media,
            albums: fixture.albums,
            cache: fixture.cache,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('verano.jpg'), findsOneWidget);
    expect(find.text('invierno.jpg'), findsOneWidget);
    expect(find.text('2 elementos'), findsOneWidget);

    await tester.runAsync(fixture.dispose);
  });

  testWidgets('Actualizar carga las fotos recién sincronizadas', (
    tester,
  ) async {
    final fixture = await setUpFixture(tester);
    MediaItem photo(String name) => MediaItem(
      sha256: name,
      originalName: name,
      relativePath: 'media/2026/07/$name',
      mime: 'image/jpeg',
      size: 10,
      takenAt: 100,
      importedAt: 200,
    );

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: GalleryScreen(
            media: fixture.media,
            albums: fixture.albums,
            cache: fixture.cache,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'playa');
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await fixture.media.insert(photo('playa.jpg'));
      await fixture.media.insert(photo('monte.jpg'));
    });
    await tester.pump();
    expect(find.text('playa.jpg'), findsNothing);

    await tester.runAsync(() async {
      await tester.tap(find.text('Actualizar'));
      await Future<void>.delayed(const Duration(milliseconds: 100));
    });
    await tester.pump();

    expect(find.text('playa.jpg'), findsOneWidget);
    // La búsqueda activa se mantiene.
    expect(find.text('monte.jpg'), findsNothing);
    expect(find.text('Vista actualizada.'), findsOneWidget);

    await tester.runAsync(fixture.dispose);
  });

  testWidgets('al abrir un vídeo desde la galería se muestra el reproductor', (
    tester,
  ) async {
    final fixture = await setUpFixture(tester);
    final item = MediaItem(
      sha256: 'video-hash',
      originalName: 'clip.mp4',
      relativePath: 'media/2026/01/clip.mp4',
      mime: 'video/mp4',
      size: 12,
      durationMs: 20000,
      takenAt: 100,
      importedAt: 200,
    );
    final engine = _FakeVideoPlaybackEngine();

    await tester.runAsync(() async {
      await fixture.media.insert(item);
      await tester.pumpWidget(
        MaterialApp(
          home: GalleryScreen(
            media: fixture.media,
            albums: fixture.albums,
            cache: fixture.cache,
            videoPlaybackFactory: () => engine,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    await tester.tap(find.text('clip.mp4'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();

    expect(engine.openedPath, fixture.media.absolutePath(item));
    expect(find.byTooltip('Pausar'), findsOneWidget);
    expect(find.text('00:20'), findsOneWidget);

    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();
    await tester.runAsync(fixture.dispose);
  });

  testWidgets('la lista de álbumes abre el álbum seleccionado', (tester) async {
    final fixture = await setUpFixture(tester);
    await tester.runAsync(() async {
      await fixture.albums.create('Viaje');
      await tester.pumpWidget(
        MaterialApp(
          home: AlbumScreen(
            albums: fixture.albums,
            media: fixture.media,
            cache: fixture.cache,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    await tester.tap(find.text('Viaje'));
    await tester.pump();
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(find.text('No hay medios en este álbum'), findsOneWidget);

    await tester.runAsync(fixture.dispose);
  });

  testWidgets('la galería muestra el estado vacío sin fotos', (tester) async {
    final fixture = await setUpFixture(tester);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: GalleryScreen(
            media: fixture.media,
            albums: fixture.albums,
            cache: fixture.cache,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('Tu biblioteca está vacía'), findsOneWidget);
    expect(find.textContaining('Empareja el móvil'), findsOneWidget);

    await tester.runAsync(fixture.dispose);
  });

  testWidgets('la barra de búsqueda se adapta a una ventana estrecha', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final fixture = await setUpFixture(tester);

    await tester.runAsync(() async {
      await tester.pumpWidget(
        MaterialApp(
          home: GalleryScreen(
            media: fixture.media,
            albums: fixture.albums,
            cache: fixture.cache,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('Buscar por nombre'), findsOneWidget);
    expect(find.byType(DropdownButtonFormField<String>), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.runAsync(fixture.dispose);
  });
}

class _FakeVideoPlaybackEngine implements VideoPlaybackEngine {
  final _playing = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  final _errors = StreamController<String>.broadcast();

  String? openedPath;

  @override
  bool get isPlaying => true;

  @override
  Duration get position => Duration.zero;

  @override
  Duration get duration => const Duration(seconds: 20);

  @override
  Widget get surface =>
      const ColoredBox(key: Key('gallery-video-surface'), color: Colors.black);

  @override
  Stream<bool> get playingStream => _playing.stream;

  @override
  Stream<Duration> get positionStream => _position.stream;

  @override
  Stream<Duration> get durationStream => _duration.stream;

  @override
  Stream<String> get errorStream => _errors.stream;

  @override
  Future<void> open(String path) async {
    openedPath = path;
  }

  @override
  Future<void> play() async {}

  @override
  Future<void> pause() async {}

  @override
  Future<void> seek(Duration position) async {}

  @override
  Future<void> dispose() async {
    await _playing.close();
    await _position.close();
    await _duration.close();
    await _errors.close();
  }
}

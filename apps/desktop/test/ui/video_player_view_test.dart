import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_desktop/ui/video_player_view.dart';

class _FakeVideoPlaybackEngine implements VideoPlaybackEngine {
  final _playing = StreamController<bool>.broadcast();
  final _position = StreamController<Duration>.broadcast();
  final _duration = StreamController<Duration>.broadcast();
  final _errors = StreamController<String>.broadcast();

  @override
  bool isPlaying = true;
  @override
  Duration position = const Duration(seconds: 5);
  @override
  Duration duration = const Duration(seconds: 20);
  String? openedPath;
  Duration? soughtTo;
  int pauseCount = 0;
  int playCount = 0;
  int openCount = 0;
  bool failOpen = false;

  @override
  Widget get surface =>
      const ColoredBox(key: Key('fake-video-surface'), color: Colors.black);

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
    openCount++;
    if (failOpen) throw StateError('decoder failed');
  }

  @override
  Future<void> play() async {
    playCount++;
    isPlaying = true;
    _playing.add(true);
  }

  @override
  Future<void> pause() async {
    pauseCount++;
    isPlaying = false;
    _playing.add(false);
  }

  @override
  Future<void> seek(Duration position) async {
    soughtTo = position;
    this.position = position;
    _position.add(position);
  }

  @override
  Future<void> dispose() async {
    await _playing.close();
    await _position.close();
    await _duration.close();
    await _errors.close();
  }
}

void main() {
  testWidgets('reproduce el vídeo con controles de pausa y búsqueda', (
    tester,
  ) async {
    final engine = _FakeVideoPlaybackEngine();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VideoPlayerView(
            path: '/media/clip.mp4',
            engineFactory: () => engine,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(engine.openedPath, '/media/clip.mp4');
    expect(find.byKey(const Key('fake-video-surface')), findsOneWidget);
    expect(find.text('00:05'), findsOneWidget);
    expect(find.text('00:20'), findsOneWidget);

    await tester.tap(find.byTooltip('Pausar'));
    await tester.pump();
    expect(engine.pauseCount, 1);
    expect(find.byTooltip('Reproducir'), findsOneWidget);

    await tester.drag(
      find.byKey(const Key('video-position-slider')),
      const Offset(120, 0),
    );
    await tester.pumpAndSettle();
    expect(engine.soughtTo, isNotNull);
    expect(engine.soughtTo!.inSeconds, greaterThan(5));
  });

  testWidgets('muestra error y permite reintentar la reproducción', (
    tester,
  ) async {
    final engine = _FakeVideoPlaybackEngine()..failOpen = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: VideoPlayerView(
            path: '/media/broken.mp4',
            engineFactory: () => engine,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('No se pudo reproducir este vídeo.'), findsOneWidget);
    expect(find.text('Reintentar'), findsOneWidget);
    expect(engine.openCount, 1);

    engine.failOpen = false;
    await tester.tap(find.text('Reintentar'));
    await tester.pumpAndSettle();

    expect(engine.openCount, 2);
    expect(find.byKey(const Key('fake-video-surface')), findsOneWidget);
  });
}

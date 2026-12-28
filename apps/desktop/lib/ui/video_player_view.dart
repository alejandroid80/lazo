import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

abstract interface class VideoPlaybackEngine {
  Widget get surface;
  Stream<bool> get playingStream;
  Stream<Duration> get positionStream;
  Stream<Duration> get durationStream;
  Stream<String> get errorStream;
  bool get isPlaying;
  Duration get position;
  Duration get duration;
  Future<void> open(String path);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> dispose();
}

class VideoPlayerView extends StatefulWidget {
  final String path;
  final VideoPlaybackEngine Function()? engineFactory;

  const VideoPlayerView({super.key, required this.path, this.engineFactory});

  @override
  State<VideoPlayerView> createState() => _VideoPlayerViewState();
}

class _VideoPlayerViewState extends State<VideoPlayerView> {
  VideoPlaybackEngine? _engine;
  StreamSubscription<bool>? _playingSubscription;
  StreamSubscription<Duration>? _positionSubscription;
  StreamSubscription<Duration>? _durationSubscription;
  StreamSubscription<String>? _errorSubscription;
  bool _isLoading = true;
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  String? _error;
  String? _errorDetails;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    setState(() {
      _isLoading = true;
      _error = null;
      _errorDetails = null;
    });

    try {
      final engine = _engine ??= (widget.engineFactory ?? _createEngine)();
      _playingSubscription ??= engine.playingStream.listen((value) {
        if (mounted) setState(() => _isPlaying = value);
      }, onError: _handleStreamError);
      _positionSubscription ??= engine.positionStream.listen((value) {
        if (mounted) setState(() => _position = value);
      }, onError: _handleStreamError);
      _durationSubscription ??= engine.durationStream.listen((value) {
        if (mounted) setState(() => _duration = value);
      }, onError: _handleStreamError);
      _errorSubscription ??= engine.errorStream.listen(
        _handleStreamError,
        onError: _handleStreamError,
      );
      await engine.open(widget.path);
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _isPlaying = engine.isPlaying;
        _position = engine.position;
        _duration = engine.duration;
      });
    } catch (error) {
      _showPlaybackError(error);
    }
  }

  VideoPlaybackEngine _createEngine() {
    MediaKit.ensureInitialized(libmpv: _bundledLibmpv());
    return _MediaKitVideoPlaybackEngine();
  }

  /// libmpv incluida en el paquete de Linux. Se indica su ruta para no cargar
  /// además la del sistema, que puede ser otra versión.
  String? _bundledLibmpv() {
    if (!Platform.isLinux) return null;
    final file = File(
      '${File(Platform.resolvedExecutable).parent.path}/lib/libmpv.so.2',
    );
    return file.existsSync() ? file.path : null;
  }

  void _handleStreamError([Object? error]) {
    _showPlaybackError(error);
  }

  void _showPlaybackError([Object? error]) {
    if (!mounted) return;
    setState(() {
      _isLoading = false;
      _error = 'No se pudo reproducir este vídeo.';
      _errorDetails = error?.toString();
    });
  }

  Future<void> _togglePlayback() async {
    final engine = _engine;
    if (engine == null) return;
    try {
      if (_isPlaying) {
        await engine.pause();
      } else {
        await engine.play();
      }
      if (mounted) setState(() => _isPlaying = engine.isPlaying);
    } catch (error) {
      _showPlaybackError(error);
    }
  }

  Future<void> _seek(double milliseconds) async {
    try {
      await _engine?.seek(Duration(milliseconds: milliseconds.round()));
    } catch (error) {
      _showPlaybackError(error);
    }
  }

  @override
  void dispose() {
    unawaited(_playingSubscription?.cancel());
    unawaited(_positionSubscription?.cancel());
    unawaited(_durationSubscription?.cancel());
    unawaited(_errorSubscription?.cancel());
    final engine = _engine;
    if (engine != null) unawaited(engine.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
              size: 40,
            ),
            const SizedBox(height: 12),
            Text(_error!),
            if (_errorDetails != null) ...[
              const SizedBox(height: 4),
              SelectableText(_errorDetails!),
            ],
            if (Theme.of(context).platform == TargetPlatform.linux) ...[
              const SizedBox(height: 4),
              const Text('Comprueba que libmpv esté instalado.'),
            ],
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: _open,
              child: const Text('Reintentar'),
            ),
          ],
        ),
      );
    }

    final maxMilliseconds = _duration.inMilliseconds > 0
        ? _duration.inMilliseconds.toDouble()
        : 1.0;
    final position = _position.inMilliseconds
        .toDouble()
        .clamp(0, maxMilliseconds)
        .toDouble();

    return Column(
      children: [
        Expanded(child: _engine!.surface),
        Material(
          color: Theme.of(context).colorScheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: _isPlaying ? 'Pausar' : 'Reproducir',
                  onPressed: _togglePlayback,
                  icon: Icon(_isPlaying ? Icons.pause : Icons.play_arrow),
                ),
                Text(_formatDuration(_position)),
                Expanded(
                  child: Slider(
                    key: const Key('video-position-slider'),
                    value: position,
                    max: maxMilliseconds,
                    onChanged: _duration > Duration.zero ? _seek : null,
                  ),
                ),
                Text(_formatDuration(_duration)),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

String _formatDuration(Duration duration) {
  final hours = duration.inHours;
  final minutes = duration.inMinutes.remainder(60);
  final seconds = duration.inSeconds.remainder(60);
  final minutesText = minutes.toString().padLeft(2, '0');
  final secondsText = seconds.toString().padLeft(2, '0');
  return hours > 0
      ? '${hours.toString().padLeft(2, '0')}:$minutesText:$secondsText'
      : '$minutesText:$secondsText';
}

class _MediaKitVideoPlaybackEngine implements VideoPlaybackEngine {
  final Player _player = Player();
  late final VideoController _controller = VideoController(_player);

  @override
  Widget get surface => Video(
    controller: _controller,
    fill: Colors.black,
    controls: (_) => const SizedBox.shrink(),
  );

  @override
  Stream<bool> get playingStream => _player.stream.playing;

  @override
  Stream<Duration> get positionStream => _player.stream.position;

  @override
  Stream<Duration> get durationStream => _player.stream.duration;

  @override
  Stream<String> get errorStream => _player.stream.error;

  @override
  bool get isPlaying => _player.state.playing;

  @override
  Duration get position => _player.state.position;

  @override
  Duration get duration => _player.state.duration;

  @override
  Future<void> open(String path) => _player.open(Media(path));

  @override
  Future<void> play() => _player.play();

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> dispose() => _player.dispose();
}

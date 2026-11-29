import 'dart:io';

import 'package:flutter/foundation.dart';

import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:image/image.dart' as img;

class ThumbnailCache {
  final PathLayout layout;
  ThumbnailCache(this.layout);

  /// Devuelve un thumbnail JPEG de 256px de lado para [item].
  /// Para vídeos, extrae el primer fotograma mediante FFmpeg.
  Future<File> get(MediaItem item, String absolutePath) async {
    final isVideo = item.mime.startsWith('video/');
    final target = isVideo
        ? layout.videoThumb(item.sha256)
        : layout.thumb(item.sha256);
    if (await target.exists() && await _isValidJpeg(target)) return target;
    await target.parent.create(recursive: true);

    final bytes = await _generate(absolutePath, isVideo: isVideo);
    await target.writeAsBytes(bytes, flush: true);
    return target;
  }

  Future<bool> _isValidJpeg(File file) async {
    try {
      final raf = await file.open();
      final header = await raf.read(2);
      await raf.close();
      return header.length == 2 && header[0] == 0xFF && header[1] == 0xD8;
    } catch (_) {
      return false;
    }
  }

  Future<Uint8List> _generate(
    String absolutePath, {
    required bool isVideo,
  }) async {
    final source = File(absolutePath);
    if (!await source.exists()) return _placeholderJpeg();
    if (isVideo) return _extractVideoFrame(absolutePath);

    try {
      final raw = await source.readAsBytes();
      final bytes = await compute(_decodeAndResize, raw);
      return bytes ?? _placeholderJpeg();
    } catch (_) {
      return _placeholderJpeg();
    }
  }

  Future<Uint8List> _extractVideoFrame(String absolutePath) async {
    const filter =
        'scale=256:256:force_original_aspect_ratio=increase,crop=256:256';
    final args = [
      '-hide_banner',
      '-loglevel',
      'error',
      '-i',
      absolutePath,
      '-frames:v',
      '1',
      '-vf',
      filter,
      '-an',
      '-f',
      'image2pipe',
      '-vcodec',
      'mjpeg',
      'pipe:1',
    ];
    final result = await Process.run(
      'ffmpeg',
      args,
      stdoutEncoding: null,
    ).timeout(const Duration(seconds: 30));
    if (result.exitCode != 0) {
      throw ProcessException(
        'ffmpeg',
        args,
        result.stderr.toString(),
        result.exitCode,
      );
    }
    final bytes = Uint8List.fromList(result.stdout as List<int>);
    if (bytes.length < 2 || bytes[0] != 0xFF || bytes[1] != 0xD8) {
      throw const FormatException('FFmpeg no produjo una miniatura JPEG');
    }
    return bytes;
  }

  static Uint8List? _decodeAndResize(Uint8List raw) {
    final decoded = img.decodeImage(raw);
    if (decoded == null) return null;
    final thumb = img.copyResizeCropSquare(decoded, size: 256);
    return Uint8List.fromList(img.encodeJpg(thumb, quality: 82));
  }

  Uint8List _placeholderJpeg() {
    final image = img.Image(width: 256, height: 256);
    img.fill(image, color: img.ColorRgb8(48, 48, 48));
    return Uint8List.fromList(img.encodeJpg(image, quality: 70));
  }
}

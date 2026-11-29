import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/ui/thumbnail_cache.dart';
import 'package:image/image.dart' as img;

String? _ffmpegSkipReason() {
  try {
    final result = Process.runSync('ffmpeg', ['-version']);
    return result.exitCode == 0 ? null : 'FFmpeg no está disponible';
  } on ProcessException {
    return 'FFmpeg no está disponible';
  }
}

void main() {
  test('genera una miniatura con el primer fotograma de un vídeo', () async {
    final directory = await Directory.systemTemp.createTemp('lazo_video_');
    addTearDown(() => directory.delete(recursive: true));

    final video = File('${directory.path}/sample.mp4');
    final result = await Process.run('ffmpeg', [
      '-v',
      'error',
      '-f',
      'lavfi',
      '-i',
      'color=c=red:s=64x64:d=1',
      '-frames:v',
      '1',
      '-c:v',
      'mpeg4',
      '-y',
      video.path,
    ]);
    expect(result.exitCode, 0, reason: '${result.stderr}');

    final item = MediaItem(
      sha256: 'red-video',
      originalName: 'sample.mp4',
      relativePath: 'sample.mp4',
      mime: 'video/mp4',
      size: await video.length(),
      takenAt: 0,
      importedAt: 0,
    );
    final cache = ThumbnailCache(PathLayout(directory));
    final thumbnail = await cache.get(item, video.path);
    expect(thumbnail.path, endsWith('red-video_video_256.jpg'));

    final decoded = img.decodeJpg(await thumbnail.readAsBytes());
    expect(decoded, isNotNull);
    final pixel = decoded!.getPixel(128, 128);
    expect(pixel.r, greaterThan(200));
    expect(pixel.g, lessThan(40));
    expect(pixel.b, lessThan(40));
  }, skip: _ffmpegSkipReason());
}

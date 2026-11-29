import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';

void main() {
  test('extensionForMime cubre imagenes y vídeo', () {
    expect(PathLayout.extensionForMime('image/jpeg'), 'jpg');
    expect(PathLayout.extensionForMime('image/png'), 'png');
    expect(PathLayout.extensionForMime('image/heic'), 'heic');
    expect(PathLayout.extensionForMime('video/mp4'), 'mp4');
    expect(PathLayout.extensionForMime('video/quicktime'), 'mov');
    expect(PathLayout.extensionForMime('otro/x'), 'bin');
  });

  test('yyyyMm usa la fecha del timestamp', () {
    final ms = DateTime.utc(2026, 11, 5).millisecondsSinceEpoch;
    expect(PathLayout.yyyyMm(ms), '2026/11');
  });

  test('videoThumb separa las miniaturas de vídeo de las existentes', () {
    final layout = PathLayout(Directory('/library'));
    expect(layout.videoThumb('abc').path, endsWith('abc_video_256.jpg'));
  });

  test('ensureStructure crea media, thumbs, incoming y la BD', () async {
    final dir = await Directory.systemTemp.createTemp('fs_paths_');
    final layout = PathLayout(dir);
    await layout.ensureStructure();
    expect(await Directory('${dir.path}/media').exists(), isTrue);
    expect(await Directory('${dir.path}/thumbs').exists(), isTrue);
    expect(await Directory('${dir.path}/incoming').exists(), isTrue);
    expect(layout.databasePath, endsWith('library.sqlite'));
    await dir.delete(recursive: true);
  });
}

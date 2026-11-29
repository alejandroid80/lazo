import 'dart:io';

import 'package:path/path.dart' as p;

class PathLayout {
  final Directory base;
  PathLayout(this.base);

  String get databasePath => p.join(base.path, 'library.sqlite');
  Directory get incomingRoot => Directory(p.join(base.path, 'incoming'));
  Directory incoming(String uploadId) =>
      Directory(p.join(incomingRoot.path, uploadId));
  File thumb(String sha256) =>
      File(p.join(base.path, 'thumbs', '${sha256}_256.jpg'));
  File videoThumb(String sha256) =>
      File(p.join(base.path, 'thumbs', '${sha256}_video_256.jpg'));

  Future<File> media(String sha256, String mime, int takenAt) async {
    final dir = Directory(p.join(base.path, 'media', yyyyMm(takenAt)));
    await dir.create(recursive: true);
    return File(p.join(dir.path, '$sha256.${extensionForMime(mime)}'));
  }

  Future<void> ensureStructure() async {
    await Directory(p.join(base.path, 'media')).create(recursive: true);
    await Directory(p.join(base.path, 'thumbs')).create(recursive: true);
    await incomingRoot.create(recursive: true);
  }

  static String extensionForMime(String mime) {
    switch (mime.toLowerCase()) {
      case 'image/jpeg':
        return 'jpg';
      case 'image/png':
        return 'png';
      case 'image/heic':
      case 'image/heif':
        return 'heic';
      case 'image/webp':
        return 'webp';
      case 'video/mp4':
        return 'mp4';
      case 'video/quicktime':
        return 'mov';
      default:
        return 'bin';
    }
  }

  static String yyyyMm(int millis) {
    final date = DateTime.fromMillisecondsSinceEpoch(millis, isUtc: true);
    final month = date.month.toString().padLeft(2, '0');
    return '${date.year}/$month';
  }
}

import 'dart:typed_data';
import 'dart:io';
import 'package:foto_sync_core/foto_sync_core.dart';

class ThumbnailCache {
  final PathLayout layout;
  ThumbnailCache(this.layout);

  /// Devuelve el thumbnail para [item]. En v1: placeholder instantáneo.
  /// No intenta leer archivos source en tests; solo escribe un placeholder.
  Future<File> get(MediaItem item, String absolutePath) async {
    final target = layout.thumb(item.sha256);
    if (await target.exists()) return target;
    await target.parent.create(recursive: true);
    // Escribir placeholder oscuro y retornar al instante.
    await target.writeAsBytes(_placeholderBytes());
    return target;
  }

  // 256x256 placeholder JPEG oscuro (bytes minimos).
  Uint8List _placeholderBytes() => Uint8List(256 * 256 * 3 ~/ 2);
}
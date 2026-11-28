import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart';

import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:image/image.dart' as img;

class ThumbnailCache {
  final PathLayout layout;
  ThumbnailCache(this.layout);

  /// Devuelve un thumbnail JPEG de 256px de lado para [item].
  /// Lo genera desde el archivo fuente si no existe; si el fuente no es una
  /// imagen decodificable (p. ej. vídeo o archivo ausente), devuelve un
  /// placeholder gris válido.
  Future<File> get(MediaItem item, String absolutePath) async {
    final target = layout.thumb(item.sha256);
    if (await target.exists() && await _isValidJpeg(target)) return target;
    await target.parent.create(recursive: true);

    final bytes = await _generate(absolutePath);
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

  Future<Uint8List> _generate(String absolutePath) async {
    try {
      final source = File(absolutePath);
      if (!await source.exists()) return _placeholderJpeg();
      final raw = await source.readAsBytes();
      final bytes = await compute(_decodeAndResize, raw);
      return bytes ?? _placeholderJpeg();
    } catch (_) {
      return _placeholderJpeg();
    }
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

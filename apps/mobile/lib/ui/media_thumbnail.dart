import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

const _decodableImageExtensions = {
  '.bmp',
  '.gif',
  '.jpeg',
  '.jpg',
  '.png',
  '.webp',
};

/// Carga una vista previa pequeña de un elemento ya conocido por la app.
///
/// Se prefieren las miniaturas de photo_manager porque no requieren abrir el
/// original. Para registros antiguos sin [assetId], se usa el fichero local
/// como respaldo.
Future<Uint8List?> loadMediaThumbnail({
  required String? assetId,
  required String? localUri,
  int size = 300,
}) async {
  final id = assetId;
  if (id != null && id.isNotEmpty) {
    try {
      final asset = await AssetEntity.fromId(id);
      if (asset != null) {
        final data = await asset.thumbnailDataWithSize(
          ThumbnailSize.square(size),
        );
        if (data != null) return data;
      }
    } catch (_) {}
  }

  final uri = localUri;
  if (uri != null && uri.isNotEmpty) {
    try {
      final parsed = Uri.parse(uri);
      final path = parsed.path.toLowerCase();
      final dot = path.lastIndexOf('.');
      if (dot < 0 || !_decodableImageExtensions.contains(path.substring(dot))) {
        return null;
      }
      final file = File.fromUri(parsed);
      if (await file.exists()) return await file.readAsBytes();
    } catch (_) {}
  }
  return null;
}

/// Miniatura de foto o vídeo con un estado de espera y de error explícitos.
class MediaThumbnail extends StatefulWidget {
  const MediaThumbnail({
    super.key,
    required this.assetId,
    required this.localUri,
    this.size = 300,
    this.fit = BoxFit.cover,
    this.borderRadius = BorderRadius.zero,
    this.placeholderIconSize = 32,
  });

  final String? assetId;
  final String? localUri;
  final int size;
  final BoxFit fit;
  final BorderRadius borderRadius;
  final double placeholderIconSize;

  @override
  State<MediaThumbnail> createState() => _MediaThumbnailState();
}

class _MediaThumbnailState extends State<MediaThumbnail> {
  late Future<Uint8List?> _thumbFuture;

  @override
  void initState() {
    super.initState();
    _thumbFuture = _load();
  }

  @override
  void didUpdateWidget(covariant MediaThumbnail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetId != widget.assetId ||
        oldWidget.localUri != widget.localUri ||
        oldWidget.size != widget.size) {
      _thumbFuture = _load();
    }
  }

  Future<Uint8List?> _load() => loadMediaThumbnail(
        assetId: widget.assetId,
        localUri: widget.localUri,
        size: widget.size,
      );

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    Widget placeholder({required IconData icon}) => Container(
          color: colorScheme.surfaceContainerHigh,
          alignment: Alignment.center,
          child: Icon(
            icon,
            color: colorScheme.onSurfaceVariant,
            size: widget.placeholderIconSize,
          ),
        );

    return ClipRRect(
      borderRadius: widget.borderRadius,
      child: FutureBuilder<Uint8List?>(
        future: _thumbFuture,
        builder: (context, snapshot) {
          final data = snapshot.data;
          if (data != null) {
            return Image.memory(
              data,
              fit: widget.fit,
              errorBuilder: (_, __, ___) =>
                  placeholder(icon: Icons.broken_image_outlined),
            );
          }
          return placeholder(
            icon: snapshot.connectionState == ConnectionState.waiting
                ? Icons.image_outlined
                : Icons.broken_image_outlined,
          );
        },
      ),
    );
  }
}

import 'dart:io';

import 'package:lazo_core/lazo_core.dart';
import 'package:photo_manager/photo_manager.dart';

import '../data/synced_store.dart';
import '../data/upload_queue.dart';
import 'sync_client.dart';

typedef AssetDetails = ({int takenAt, String mime});

/// Elementos que se pueden borrar del móvil y los que hay que conservar.
class CleanupCheck {
  final List<Map<String, Object?>> safe;
  final int kept;
  const CleanupCheck(this.safe, this.kept);
}

/// Pregunta al ordenador si conserva cada archivo antes de borrarlo del móvil.
///
/// La lista local de sincronizados no basta: el archivo pudo dañarse o
/// borrarse después en el ordenador, y la copia del móvil sería la única.
class CleanupVerifier {
  final SyncClient client;
  final UploadQueue queue;
  final SyncedStore synced;
  final Future<AssetDetails?> Function(String assetId) describe;

  CleanupVerifier({
    required this.client,
    required this.queue,
    required this.synced,
    this.describe = _describeAsset,
  });

  static Future<AssetDetails?> _describeAsset(String assetId) async {
    final asset = await AssetEntity.fromId(assetId);
    if (asset == null) return null;
    final seconds = asset.createDateSecond ?? asset.modifiedDateSecond ?? 0;
    return (takenAt: seconds * 1000, mime: asset.mimeType ?? 'image/jpeg');
  }

  /// Los que falten en el ordenador vuelven a la cola de subida. Si no se puede
  /// contactar con él, lanza una excepción y no debe borrarse nada.
  Future<CleanupCheck> verify(List<Map<String, Object?>> items) async {
    final safe = <Map<String, Object?>>[];
    for (final item in items) {
      if (await _isSafe(item)) safe.add(item);
    }
    return CleanupCheck(safe, items.length - safe.length);
  }

  Future<bool> _isSafe(Map<String, Object?> item) async {
    final localUri = item['local_uri'] as String;
    final assetId = item['asset_id'] as String?;
    if (assetId == null || assetId.isEmpty) return false;
    final file = File.fromUri(Uri.parse(localUri));
    final details = await describe(assetId);
    if (details == null || !await file.exists()) return false;

    final name = item['original_name'] as String? ?? '';
    final size = await file.length();
    final modified = (await file.lastModified()).millisecondsSinceEpoch;
    // Editado después de sincronizar: el ordenador tiene la versión anterior.
    final edited = modified > (item['synced_at'] as num).toInt();
    if (!edited) {
      final check = await client
          .check(
            CheckRequest(
              sha256: item['sha256'] as String,
              size: size,
              originalName: name,
              mime: details.mime,
              takenAt: details.takenAt,
            ),
          )
          .timeout(const Duration(seconds: 15));
      if (check.status == CheckStatus.exists) return true;
    }

    await queue.enqueue(
      PendingUpload(
        sha256: '',
        localUri: localUri,
        originalName: name,
        mime: details.mime,
        size: size,
        takenAt: details.takenAt,
        createdAt: DateTime.now().millisecondsSinceEpoch,
        assetId: assetId,
      ),
    );
    await synced.removeByLocalUri(localUri);
    return false;
  }
}

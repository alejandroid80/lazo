import 'dart:io';
import 'dart:typed_data';
import 'package:foto_sync_mobile/sync/sync_client.dart';
import '../data/synced_store.dart';
import '../data/upload_queue.dart';
import 'package:foto_sync_core/foto_sync_core.dart';

class UploadWorker {
  static const int chunkSize = 1024 * 1024;

  final UploadQueue queue;
  final SyncClient client;
  final SyncedStore? synced;
  UploadWorker(this.queue, this.client, {this.synced});

  Future<void> runOnce() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    for (final item in await queue.pending()) {
      if (item.nextAttemptAt > now) continue;
      await _upload(item);
    }
  }

  Future<void> _upload(PendingUpload item) async {
    final id = item.id!;
    try {
      final file = File.fromUri(Uri.parse(item.localUri));
      if (!await file.exists()) {
        await _fail(id, item, 'el archivo ya no existe');
        return;
      }

      var sha = item.sha256;
      if (sha.isEmpty) {
        await queue.update(id, {'status': 'hashing'});
        sha = await sha256File(file);
        await queue.update(id, {'sha256': sha});
      }

      final check = await client.check(CheckRequest(
        sha256: sha,
        size: item.size,
        originalName: item.originalName,
        mime: item.mime,
        takenAt: item.takenAt,
      ));
      if (check.status == CheckStatus.exists) {
        await synced?.markSynced(item.localUri, sha, originalName: item.originalName, assetId: item.assetId);
        await queue.remove(id);
        return;
      }

      final uploadId = check.uploadId!;
      await queue.update(id, {'status': 'uploading', 'upload_id': uploadId});
      final total = item.size == 0 ? 0 : (item.size / chunkSize).ceil();
      var index = item.uploadId == uploadId ? item.nextChunk : 0;

      while (index < total) {
        final bytes = await _readChunk(file, index);
        final ack = await client.sendChunk(uploadId, index, bytes);
        index = ack.nextExpected;
        await queue.update(id, {'next_chunk': index});
      }
      await client.complete(uploadId);
      await synced?.markSynced(item.localUri, sha, originalName: item.originalName, assetId: item.assetId);
      await queue.remove(id);
    } catch (error) {
      await _fail(id, item, error.toString());
    }
  }

  Future<void> _fail(int id, PendingUpload item, String message) async {
    final attempts = item.attempts + 1;
    final delay = (attempts >= 10 ? 24 * 60 * 60 : 1 << (attempts - 1)).toInt();
    await queue.update(id, {
      'status': 'error',
      'attempts': attempts,
      'last_error': message,
      'next_attempt_at': DateTime.now().millisecondsSinceEpoch + delay * 1000,
    });
  }

  Future<List<int>> _readChunk(File file, int index) async {
    final builder = BytesBuilder();
    final start = index * chunkSize;
    await for (final part in file.openRead(start, start + chunkSize)) {
      builder.add(part);
    }
    return builder.takeBytes();
  }
}
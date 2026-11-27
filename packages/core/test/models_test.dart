import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';

void main() {
  test('MediaItem.fromDb traduce snake_case y favorite', () {
    final item = MediaItem.fromDb({
      'id': 7,
      'sha256': 'abc',
      'original_name': 'verano.jpg',
      'relative_path': 'media/2026/07/abc.jpg',
      'mime': 'image/jpeg',
      'size': 1234,
      'width': 1920,
      'height': 1080,
      'duration_ms': null,
      'taken_at': 1000,
      'imported_at': 2000,
      'favorite': 1,
    });
    expect(item.id, 7);
    expect(item.originalName, 'verano.jpg');
    expect(item.favorite, isTrue);
    expect(item.durationMs, isNull);
  });

  test('PendingUpload.fromDb conserva el estado de reanudación', () {
    final p = PendingUpload.fromDb({
      'id': 3,
      'sha256': 'deadbeef',
      'local_uri': 'file:///sdcard/DCIM/IMG_1.jpg',
      'original_name': 'IMG_1.jpg',
      'mime': 'image/jpeg',
      'size': 10,
      'taken_at': 100,
      'status': 'uploading',
      'upload_id': 'u-1',
      'next_chunk': 4,
      'attempts': 2,
      'last_error': null,
      'next_attempt_at': 0,
      'created_at': 50,
    });
    expect(p.status, 'uploading');
    expect(p.uploadId, 'u-1');
    expect(p.nextChunk, 4);
    expect(p.attempts, 2);
  });

  test('SyncException expone el código HTTP', () {
    const e = ConflictException('chunk fuera de orden');
    expect(e.statusCode, 409);
    expect(e.toString(), 'chunk fuera de orden');
  });
}

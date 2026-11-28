class MediaItem {
  final int? id;
  final String sha256;
  final String originalName;
  final String relativePath;
  final String mime;
  final int size;
  final int? width;
  final int? height;
  final int? durationMs;
  final int takenAt;
  final int importedAt;
  final bool favorite;

  const MediaItem({
    this.id,
    required this.sha256,
    required this.originalName,
    required this.relativePath,
    required this.mime,
    required this.size,
    this.width,
    this.height,
    this.durationMs,
    required this.takenAt,
    required this.importedAt,
    this.favorite = false,
  });

  Map<String, Object?> toDb() => {
        'id': id,
        'sha256': sha256,
        'original_name': originalName,
        'relative_path': relativePath,
        'mime': mime,
        'size': size,
        'width': width,
        'height': height,
        'duration_ms': durationMs,
        'taken_at': takenAt,
        'imported_at': importedAt,
        'favorite': favorite ? 1 : 0,
      };

  factory MediaItem.fromDb(Map<String, Object?> row) => MediaItem(
        id: row['id'] as int?,
        sha256: row['sha256'] as String,
        originalName: row['original_name'] as String,
        relativePath: row['relative_path'] as String,
        mime: row['mime'] as String,
        size: (row['size'] as num).toInt(),
        width: row['width'] as int?,
        height: row['height'] as int?,
        durationMs: row['duration_ms'] as int?,
        takenAt: (row['taken_at'] as num).toInt(),
        importedAt: (row['imported_at'] as num).toInt(),
        favorite: (row['favorite'] as int) == 1,
      );
}

class Album {
  final int? id;
  final String name;
  final int createdAt;
  final int? coverMediaId;

  const Album({
    this.id,
    required this.name,
    required this.createdAt,
    this.coverMediaId,
  });

  factory Album.fromDb(Map<String, Object?> row) => Album(
        id: row['id'] as int?,
        name: row['name'] as String,
        createdAt: (row['created_at'] as num).toInt(),
        coverMediaId: row['cover_media_id'] as int?,
      );
}

class PendingUpload {
  final int? id;
  final String sha256;
  final String localUri;
  final String originalName;
  final String mime;
  final int size;
  final int takenAt;
  final String status;
  final String? uploadId;
  final int nextChunk;
  final int attempts;
  final String? lastError;
  final int nextAttemptAt;
  final int createdAt;
  final String? assetId;

  const PendingUpload({
    this.id,
    required this.sha256,
    required this.localUri,
    required this.originalName,
    required this.mime,
    required this.size,
    required this.takenAt,
    this.status = 'queued',
    this.uploadId,
    this.nextChunk = 0,
    this.attempts = 0,
    this.lastError,
    this.nextAttemptAt = 0,
    required this.createdAt,
    this.assetId,
  });

  Map<String, Object?> toDb() => {
        'id': id,
        'sha256': sha256,
        'local_uri': localUri,
        'original_name': originalName,
        'mime': mime,
        'size': size,
        'taken_at': takenAt,
        'status': status,
        'upload_id': uploadId,
        'next_chunk': nextChunk,
        'attempts': attempts,
        'last_error': lastError,
        'next_attempt_at': nextAttemptAt,
        'created_at': createdAt,
        'asset_id': assetId,
      };

  factory PendingUpload.fromDb(Map<String, Object?> row) => PendingUpload(
        id: row['id'] as int?,
        sha256: row['sha256'] as String,
        localUri: row['local_uri'] as String,
        originalName: row['original_name'] as String,
        mime: row['mime'] as String,
        size: (row['size'] as num).toInt(),
        takenAt: (row['taken_at'] as num).toInt(),
        status: row['status'] as String,
        uploadId: row['upload_id'] as String?,
        nextChunk: (row['next_chunk'] as num).toInt(),
        attempts: (row['attempts'] as num).toInt(),
        lastError: row['last_error'] as String?,
        nextAttemptAt: (row['next_attempt_at'] as num).toInt(),
        createdAt: (row['created_at'] as num).toInt(),
        assetId: row['asset_id'] as String?,
      );
}

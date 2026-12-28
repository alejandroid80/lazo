import 'dart:io';
import 'dart:math';

import 'package:lazo_core/lazo_core.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../data/media_repository.dart';

class UploadManager {
  final Database _db;
  final PathLayout _layout;
  final MediaRepository media;
  UploadManager(this._db, this._layout, this.media);

  Future<void> _completing = Future.value();

  Future<CheckResponse> check(CheckRequest req) async {
    // Estar en la base de datos no basta: si el archivo falta o está cortado,
    // se vuelve a pedir al móvil.
    final known = await media.byHash(req.sha256);
    if (known != null && await media.isIntact(known)) {
      return CheckResponse.exists();
    }

    final rows = await _db.query(
      'uploads',
      where: 'sha256 = ?',
      whereArgs: [req.sha256],
      limit: 1,
    );
    if (rows.isNotEmpty) {
      final existingId = rows.first['upload_id'] as String;
      final incomingDir = _layout.incoming(existingId);
      final received = (rows.first['received_chunks'] as num).toInt();
      var chunksPresent = await incomingDir.exists();
      for (var i = 0; chunksPresent && i < received; i++) {
        final chunk = File(
          p.join(incomingDir.path, i.toString().padLeft(6, '0')),
        );
        chunksPresent = await chunk.exists();
      }
      if (chunksPresent) return CheckResponse.needed(existingId);
      // A stale session cannot resume without every chunk acknowledged in the DB.
      await _discard(existingId);
    }

    final id =
        '${DateTime.now().microsecondsSinceEpoch}-${Random().nextInt(1 << 30)}';
    final total = req.size == 0 ? 0 : (req.size / chunkSize).ceil();
    await _db.insert('uploads', {
      'upload_id': id,
      'sha256': req.sha256,
      'expected_size': req.size,
      'original_name': req.originalName,
      'mime': req.mime,
      'taken_at': req.takenAt,
      'total_chunks': total,
      'received_chunks': 0,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    await _layout.incoming(id).create(recursive: true);
    return CheckResponse.needed(id);
  }

  Future<ChunkAck> acceptChunk(
    String uploadId,
    int index,
    List<int> bytes,
  ) async {
    final session = await _session(uploadId);
    final received = (session['received_chunks'] as num).toInt();
    if (index < received) {
      // El móvil reanudó desde cero: este chunk ya está guardado.
      return ChunkAck(index, received);
    }
    if (index > received) {
      throw ConflictException('se esperaba el chunk $received, llegó $index');
    }
    final dir = _layout.incoming(uploadId);
    await dir.create(recursive: true);
    final chunkFile = File(p.join(dir.path, index.toString().padLeft(6, '0')));
    await chunkFile.writeAsBytes(bytes, flush: true);
    await _db.update(
      'uploads',
      {'received_chunks': index + 1},
      where: 'upload_id = ?',
      whereArgs: [uploadId],
    );
    return ChunkAck(index, index + 1);
  }

  /// Finaliza las subidas de una en una para que dos sesiones del mismo
  /// archivo no se pisen.
  Future<int> complete(String uploadId) {
    final result = _completing.then((_) => _complete(uploadId));
    _completing = result.then((_) {}, onError: (_) {});
    return result;
  }

  Future<int> _complete(String uploadId) async {
    final session = await _session(uploadId);
    final sha = session['sha256'] as String;
    final known = await media.byHash(sha);
    if (known != null && await media.isIntact(known)) {
      await _discard(uploadId);
      return known.id!;
    }

    final total = (session['total_chunks'] as num).toInt();
    final received = (session['received_chunks'] as num).toInt();
    if (received < total) {
      throw ConflictException('faltan chunks: $received de $total');
    }

    final incomingDir = _layout.incoming(uploadId);
    final chunks = [
      for (var i = 0; i < received; i++)
        File(p.join(incomingDir.path, i.toString().padLeft(6, '0'))),
    ];
    for (var i = 0; i < chunks.length; i++) {
      if (!await chunks[i].exists()) {
        await _discard(uploadId);
        throw ConflictException('falta el chunk $i; la subida se reiniciará');
      }
    }

    final mime = session['mime'] as String;
    final takenAt = (session['taken_at'] as num).toInt();
    final finalFile = known == null
        ? await _layout.media(sha, mime, takenAt)
        : File(media.absolutePath(known));
    // Se ensambla aparte y solo se mueve a la biblioteca tras verificarlo: un
    // fallo a medias nunca toca un archivo ya guardado.
    final partial = File(p.join(incomingDir.path, 'assembled.part'));
    final output = await partial.open(mode: FileMode.write);
    // El cliente puede dividir el archivo en chunks más pequeños que chunkSize,
    // así que se ensamblan todos los chunks recibidos, no solo el total estimado.
    try {
      for (final chunk in chunks) {
        await output.writeFrom(await chunk.readAsBytes());
      }
      await output.flush();
    } finally {
      await output.close();
    }

    final actualHash = await sha256File(partial);
    if (actualHash != sha) {
      await _discardFiles(uploadId);
      throw const UnprocessableException('el hash del archivo no coincide');
    }
    await finalFile.parent.create(recursive: true);
    await partial.rename(finalFile.path);
    if (known != null) await _discardThumbs(sha);

    final mediaId = await media.insert(
      MediaItem(
        sha256: sha,
        originalName: session['original_name'] as String,
        relativePath: p.relative(finalFile.path, from: _layout.base.path),
        mime: mime,
        size: (session['expected_size'] as num).toInt(),
        takenAt: takenAt,
        importedAt: DateTime.now().millisecondsSinceEpoch,
      ),
    );
    await _discard(uploadId);
    return mediaId;
  }

  Future<Map<String, Object?>> _session(String uploadId) async {
    final rows = await _db.query(
      'uploads',
      where: 'upload_id = ?',
      whereArgs: [uploadId],
      limit: 1,
    );
    if (rows.isEmpty)
      throw NotFoundException('sesión de subida no encontrada: $uploadId');
    return rows.first;
  }

  /// Las miniaturas de un archivo dañado no valen para el reparado.
  Future<void> _discardThumbs(String sha) async {
    for (final thumb in [_layout.thumb(sha), _layout.videoThumb(sha)]) {
      if (await thumb.exists()) await thumb.delete();
    }
  }

  Future<void> _discardFiles(String uploadId) async {
    final dir = _layout.incoming(uploadId);
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<void> _discard(String uploadId) async {
    await _db.delete('uploads', where: 'upload_id = ?', whereArgs: [uploadId]);
    await _discardFiles(uploadId);
  }
}

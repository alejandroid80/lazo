import 'dart:convert';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/data/database.dart';
import 'package:foto_sync_desktop/data/media_repository.dart';
import 'package:foto_sync_desktop/sync/upload_manager.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() => sqfliteFfiInit());

  Future<(UploadManager, PathLayout, Database)> setup() async {
    final db = await AppDatabase(inMemoryDatabasePath).open();
    final layout = PathLayout(
      await Directory.systemTemp.createTemp('fs_upload_'),
    );
    await layout.ensureStructure();
    final media = MediaRepository(db, layout);
    return (UploadManager(db, layout, media), layout, db);
  }

  final request = CheckRequest(
    sha256: 'hash1',
    size: 6,
    originalName: 'a.txt',
    mime: 'image/jpeg',
    takenAt: 1000,
  );

  test('check devuelve exists cuando el hash ya está indexado', () async {
    final (manager, _, db) = await setup();
    await manager.media.insert(
      MediaItem(
        sha256: 'hash1',
        originalName: 'a.jpg',
        relativePath: 'media/1970/01/hash1.jpg',
        mime: 'image/jpeg',
        size: 6,
        takenAt: 1000,
        importedAt: 1000,
      ),
    );
    final res = await manager.check(request);
    expect(res.status, CheckStatus.exists);
    await db.close();
  });

  test('check reutiliza el uploadId de una sesión incompleta', () async {
    final (manager, _, db) = await setup();
    final first = await manager.check(request);
    final second = await manager.check(request);
    expect(first.status, CheckStatus.needed);
    expect(second.uploadId, first.uploadId);
    await db.close();
  });

  test('subida por chunks, reanudación y verificación de hash', () async {
    final (manager, layout, db) = await setup();
    final bytes = utf8.encode('abcdef');
    final hash = sha256.convert(bytes).toString();
    final req = CheckRequest(
      sha256: hash,
      size: bytes.length,
      originalName: 'a.jpg',
      mime: 'image/jpeg',
      takenAt: 1000,
    );
    final id = (await manager.check(req)).uploadId!;

    var ack = await manager.acceptChunk(id, 0, bytes.sublist(0, 3));
    expect(ack.nextExpected, 1);
    ack = await manager.acceptChunk(id, 1, bytes.sublist(3));
    expect(ack.nextExpected, 2);

    expect(
      () => manager.acceptChunk(id, 3, bytes),
      throwsA(isA<ConflictException>()),
    );

    final mediaId = await manager.complete(id);
    expect(mediaId, greaterThan(0));
    final files = await layout.media(hash, 'image/jpeg', 1000);
    expect(await files.exists(), isTrue);
    expect(await layout.incoming(id).exists(), isFalse);
    expect(
      (await db.query(
        'uploads',
        where: 'upload_id = ?',
        whereArgs: [id],
      )).isEmpty,
      isTrue,
    );
    await db.close();
  });

  test('complete con hash incorrecto lanza UnprocessableException', () async {
    final (manager, _, db) = await setup();
    final declared = CheckRequest(
      sha256: 'hash-declarado-distinto',
      size: 6,
      originalName: 'a.jpg',
      mime: 'image/jpeg',
      takenAt: 1000,
    );
    final id = (await manager.check(declared)).uploadId!;
    await manager.acceptChunk(id, 0, utf8.encode('abc'));
    await manager.acceptChunk(id, 1, utf8.encode('def'));
    expect(() => manager.complete(id), throwsA(isA<UnprocessableException>()));
    await db.close();
  });

  test('complete recupera una sesión cuando falta un chunk en disco', () async {
    final (manager, layout, db) = await setup();
    final bytes = utf8.encode('abcdef');
    final hash = sha256.convert(bytes).toString();
    final req = CheckRequest(
      sha256: hash,
      size: bytes.length,
      originalName: 'a.jpg',
      mime: 'image/jpeg',
      takenAt: 1000,
    );
    final uploadId = (await manager.check(req)).uploadId!;
    await manager.acceptChunk(uploadId, 0, bytes);
    await File('${layout.incoming(uploadId).path}/000000').delete();

    await expectLater(
      manager.complete(uploadId),
      throwsA(isA<ConflictException>()),
    );
    expect(
      await db.query('uploads', where: 'upload_id = ?', whereArgs: [uploadId]),
      isEmpty,
    );
    expect((await manager.check(req)).uploadId, isNot(uploadId));
    await db.close();
  });

  test('check reinicia una sesión con chunks que faltan en disco', () async {
    final (manager, layout, db) = await setup();
    final bytes = utf8.encode('abcdef');
    final req = CheckRequest(
      sha256: sha256.convert(bytes).toString(),
      size: bytes.length,
      originalName: 'a.jpg',
      mime: 'image/jpeg',
      takenAt: 1000,
    );
    final uploadId = (await manager.check(req)).uploadId!;
    await manager.acceptChunk(uploadId, 0, bytes);
    await File('${layout.incoming(uploadId).path}/000000').delete();

    final restarted = await manager.check(req);

    expect(restarted.status, CheckStatus.needed);
    expect(restarted.uploadId, isNot(uploadId));
    expect(
      await db.query('uploads', where: 'upload_id = ?', whereArgs: [uploadId]),
      isEmpty,
    );
    await db.close();
  });
}

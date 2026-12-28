import 'dart:convert';
import 'dart:io';

// ignore: depend_on_referenced_packages
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lazo_core/lazo_core.dart';
import 'package:lazo_desktop/data/database.dart';
import 'package:lazo_desktop/data/media_repository.dart';
import 'package:lazo_desktop/sync/upload_manager.dart';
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
    final (manager, layout, db) = await setup();
    final file = await layout.media('hash1', 'image/jpeg', 1000);
    await file.writeAsString('abcdef');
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

  group('una copia ya guardada', () {
    final bytes = utf8.encode('abcdef');
    final hash = sha256.convert(bytes).toString();
    final req = CheckRequest(
      sha256: hash,
      size: bytes.length,
      originalName: 'a.jpg',
      mime: 'image/jpeg',
      takenAt: 1000,
    );

    Future<int> upload(UploadManager manager) async {
      final id = (await manager.check(req)).uploadId!;
      await manager.acceptChunk(id, 0, bytes);
      return manager.complete(id);
    }

    /// Sesión sobrante del mismo archivo, como las que dejaba el móvil al
    /// reintentar.
    Future<void> insertSession(
      Database db,
      PathLayout layout,
      String id,
      List<int> content,
    ) async {
      await db.insert('uploads', {
        'upload_id': id,
        'sha256': hash,
        'expected_size': bytes.length,
        'original_name': 'a.jpg',
        'mime': 'image/jpeg',
        'taken_at': 1000,
        'total_chunks': 1,
        'received_chunks': 1,
        'created_at': 1,
      });
      final dir = layout.incoming(id);
      await dir.create(recursive: true);
      await File('${dir.path}/000000').writeAsBytes(content);
    }

    test('no se toca si llega otra subida corrupta', () async {
      final (manager, layout, db) = await setup();
      final mediaId = await upload(manager);
      await insertSession(db, layout, 'otra', utf8.encode('xxx'));

      expect(await manager.complete('otra'), mediaId);

      final file = await layout.media(hash, 'image/jpeg', 1000);
      expect(await file.readAsBytes(), bytes);
      await db.close();
    });

    test('sobrevive a dos subidas que terminan a la vez', () async {
      final (manager, layout, db) = await setup();
      await insertSession(db, layout, 'una', bytes);
      await insertSession(db, layout, 'dos', bytes);

      final ids = await Future.wait([
        manager.complete('una'),
        manager.complete('dos'),
      ]);

      expect(ids.first, ids.last);
      final file = await layout.media(hash, 'image/jpeg', 1000);
      expect(await file.readAsBytes(), bytes);
      await db.close();
    });

    for (final (name, damage) in [
      ('falta', (File f) => f.delete()),
      ('está cortada', (File f) => f.writeAsBytes([97, 98])),
    ]) {
      test('se vuelve a pedir y se repara si $name', () async {
        final (manager, layout, db) = await setup();
        final mediaId = await upload(manager);
        final file = await layout.media(hash, 'image/jpeg', 1000);
        await damage(file);
        final thumb = layout.thumb(hash);
        await thumb.writeAsString('vieja');

        expect((await manager.check(req)).status, CheckStatus.needed);
        expect(await upload(manager), mediaId);

        expect(await file.readAsBytes(), bytes);
        expect(await thumb.exists(), isFalse);
        expect((await manager.check(req)).status, CheckStatus.exists);
        await db.close();
      });
    }

    test('una subida corrupta no deja restos en la biblioteca', () async {
      final (manager, layout, db) = await setup();
      await insertSession(db, layout, 'mala', utf8.encode('xxx'));
      await expectLater(
        manager.complete('mala'),
        throwsA(isA<UnprocessableException>()),
      );
      final file = await layout.media(hash, 'image/jpeg', 1000);
      expect(await file.exists(), isFalse);
      await db.close();
    });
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
    await expectLater(
      manager.complete(id),
      throwsA(isA<UnprocessableException>()),
    );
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

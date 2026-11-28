import 'dart:io';

import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_mobile/data/local_db.dart';
import 'package:foto_sync_mobile/data/upload_queue.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:test/test.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  test(
    'closing the background database leaves the UI queue available',
    () async {
      final dir = await Directory.systemTemp.createTemp('fs_local_db_');
      final uiDb = await LocalDb(dir.path).open();
      try {
        final backgroundDb = await LocalDb(dir.path)
            .open(singleInstance: false);
        await backgroundDb.close();

        final queue = UploadQueue(uiDb);
        await queue.clear();
        expect(await queue.pending(), isEmpty);
      } finally {
        if (uiDb.isOpen) await uiDb.close();
        await dir.delete(recursive: true);
      }
    },
  );

  test('repeated enqueues for one URI create only one pending row', () async {
    final dir = await Directory.systemTemp.createTemp('fs_queue_unique_');
    final db = await LocalDb(dir.path).open();
    try {
      final queue = UploadQueue(db);
      await queue.enqueue(_pending('file:///camera/photo.jpg'));
      await queue.enqueue(_pending('file:///camera/photo.jpg'));

      expect(await queue.pendingCount(), 1);
    } finally {
      await db.close();
      await dir.delete(recursive: true);
    }
  });

  test(
    'migration removes duplicate URIs before adding the unique index',
    () async {
      final dir = await Directory.systemTemp.createTemp('fs_queue_migration_');
      final legacyDb = await openDatabase(
        p.join(dir.path, 'fotosync_queue.sqlite'),
        version: 3,
        onCreate: (db, version) async {
          for (final sql in mobileSchema) {
            await db.execute(sql);
          }
        },
      );
      final legacyQueue = UploadQueue(legacyDb);
      await legacyQueue.enqueue(_pending('file:///camera/duplicate.jpg'));
      await legacyQueue.enqueue(_pending('file:///camera/duplicate.jpg'));
      await legacyDb.close();

      final migratedDb = await LocalDb(dir.path).open();
      try {
        final queue = UploadQueue(migratedDb);
        expect(await queue.pendingCount(), 1);
        await queue.enqueue(_pending('file:///camera/duplicate.jpg'));
        expect(await queue.pendingCount(), 1);
      } finally {
        await migratedDb.close();
        await dir.delete(recursive: true);
      }
    },
  );
}

PendingUpload _pending(String localUri) => PendingUpload(
  sha256: '',
  localUri: localUri,
  originalName: 'photo.jpg',
  mime: 'image/jpeg',
  size: 1,
  takenAt: 1,
  createdAt: 1,
);

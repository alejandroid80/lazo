import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_mobile/data/local_db.dart';
import 'package:foto_sync_mobile/data/synced_store.dart';
import 'package:foto_sync_mobile/data/upload_queue.dart';
import 'package:foto_sync_mobile/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('production MaterialApp hides the debug banner', (tester) async {
    late Directory directory;
    late Database database;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      directory = await Directory.systemTemp.createTemp('lazo_main_test_');
      database = await LocalDb(directory.path).open();
      await tester.pumpWidget(
        FotoSyncApp(
          queue: UploadQueue(database),
          syncedStore: SyncedStore(database),
          pairing: null,
          prefs: prefs,
        ),
      );
    });
    await tester.pump();

    expect(
      tester
          .widget<MaterialApp>(find.byType(MaterialApp))
          .debugShowCheckedModeBanner,
      isFalse,
    );

    await tester.runAsync(() async {
      await database.close();
      await directory.delete(recursive: true);
    });
  });
}

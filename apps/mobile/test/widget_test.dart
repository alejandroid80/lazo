import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_mobile/data/local_db.dart';
import 'package:foto_sync_mobile/data/upload_queue.dart';
import 'package:foto_sync_mobile/ui/status_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('muestra el estado vacío cuando no hay nada pendiente',
      (tester) async {
    late Directory dir;
    late Database db;
    late UploadQueue queue;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      dir = await Directory.systemTemp.createTemp('fs_widget2_');
      db = await LocalDb(dir.path).open();
      queue = UploadQueue(db);
      await tester.pumpWidget(MaterialApp(
        home: StatusScreen(queue: queue, syncNow: () async {}, onPair: () {}, prefs: prefs),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('No hay fotos pendientes de sincronizar'), findsOneWidget);
    expect(find.text('Cola (0)'), findsOneWidget);

    await tester.runAsync(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
  });

  testWidgets('lista la cola y recarga al pulsar sincronizar',
      (tester) async {
    late Directory dir;
    late Database db;
    late UploadQueue queue;
    var syncs = 0;

    // La BD y el disco son I/O real: fuera de runAsync la zona FakeAsync los congela.
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      dir = await Directory.systemTemp.createTemp('fs_widget_');
      db = await LocalDb(dir.path).open();
      queue = UploadQueue(db);
      await queue.enqueue(PendingUpload(
        sha256: 'a',
        localUri: 'file:///tmp/a.jpg',
        originalName: 'a.jpg',
        mime: 'image/jpeg',
        size: 1,
        takenAt: 1,
        createdAt: DateTime.now().millisecondsSinceEpoch,
      ));
      await tester.pumpWidget(MaterialApp(
        home: StatusScreen(
          queue: queue,
          syncNow: () async => syncs++,
          onPair: () {},
          prefs: prefs,
        ),
      ));
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.text('queued'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();

    expect(syncs, 1);

    await tester.runAsync(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
  });
}

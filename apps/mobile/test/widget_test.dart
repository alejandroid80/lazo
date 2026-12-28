import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:lazo_core/lazo_core.dart';
import 'package:lazo_mobile/data/local_db.dart';
import 'package:lazo_mobile/data/synced_store.dart';
import 'package:lazo_mobile/data/upload_queue.dart';
import 'package:lazo_mobile/ui/media_thumbnail.dart';
import 'package:lazo_mobile/ui/status_screen.dart';
import 'package:lazo_mobile/ui/synced_cleanup_screen.dart';

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfiNoIsolate;
  });

  testWidgets('muestra el estado vacío cuando no hay nada pendiente', (
    tester,
  ) async {
    late Directory dir;
    late Database db;
    late UploadQueue queue;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      dir = await Directory.systemTemp.createTemp('fs_widget2_');
      db = await LocalDb(dir.path).open();
      queue = UploadQueue(db);
      await tester.pumpWidget(
        MaterialApp(
          home: StatusScreen(
            queue: queue,
            syncedStore: SyncedStore(db),
            syncNow: () async {},
            onPair: () {},
            prefs: prefs,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('No hay fotos pendientes de sincronizar'), findsOneWidget);
    expect(find.text('Cola (0)'), findsOneWidget);
    expect(find.text('Lazo'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Lazo, sincronización local de fotos'),
      findsNothing,
    );

    await tester.runAsync(() async {
      await queue.clear();
      expect(await queue.pending(), isEmpty);
      await db.close();
      await dir.delete(recursive: true);
    });
  });

  testWidgets('lista la cola y recarga al pulsar sincronizar', (tester) async {
    late Directory dir;
    late Database db;
    late UploadQueue queue;
    var syncs = 0;
    var rescans = 0;

    // La BD y el disco son I/O real: fuera de runAsync la zona FakeAsync los congela.
    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      dir = await Directory.systemTemp.createTemp('fs_widget_');
      db = await LocalDb(dir.path).open();
      queue = UploadQueue(db);
      await queue.enqueue(
        PendingUpload(
          sha256: 'a',
          localUri: 'file:///tmp/a.jpg',
          originalName: 'a.jpg',
          mime: 'image/jpeg',
          size: 1,
          takenAt: 1,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          home: StatusScreen(
            queue: queue,
            syncedStore: SyncedStore(db),
            syncNow: () async => syncs++,
            rescanNow: () async {
              rescans++;
              return 126;
            },
            onPair: () {},
            prefs: prefs,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });

    await tester.pump();

    expect(find.text('a.jpg'), findsOneWidget);
    expect(find.text('queued'), findsOneWidget);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(syncs, 1);

    await tester.tap(find.byTooltip('Reescanear carpetas seleccionadas'));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 50)),
    );
    await tester.pump();

    expect(rescans, 1);
    expect(find.text('Reescaneo completado'), findsOneWidget);
    expect(find.text('126'), findsOneWidget);
    expect(find.text('elementos pendientes'), findsOneWidget);
    expect(find.text('cola=126'), findsNothing);

    await tester.tap(find.text('Listo'));
    await tester.pump();
    await tester.tap(find.byTooltip('Reportar un error'));
    await tester.pumpAndSettle();

    expect(find.text('Reportar un error'), findsOneWidget);
    expect(find.byKey(const Key('bug-report-description')), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    await tester.runAsync(() async {
      await db.close();
      await dir.delete(recursive: true);
    });
  });

  testWidgets(
    'confirma el borrado con un diálogo claro y no borra al cancelar',
    (tester) async {
      late Directory dir;
      late Database db;
      late SyncedStore synced;

      await tester.runAsync(() async {
        dir = await Directory.systemTemp.createTemp('fs_cleanup_dialog_');
        db = await LocalDb(dir.path).open();
        synced = SyncedStore(db);
        await synced.markSynced(
          'file:///tmp/one.jpg',
          'hash-one',
          originalName: 'one.jpg',
          assetId: 'asset-one',
        );
        await tester.pumpWidget(
          MaterialApp(home: SyncedCleanupScreen(synced: synced)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(find.byType(MediaThumbnail), findsOneWidget);
      expect(find.text('one.jpg'), findsOneWidget);
      expect(find.text('hash-one'), findsNothing);

      expect(find.text('Borrar seleccionadas (0)'), findsOneWidget);
      await tester.tap(find.text('one.jpg'));
      await tester.pump();
      await tester.tap(find.text('Borrar seleccionadas (1)'));
      await tester.pumpAndSettle();

      expect(find.text('¿Borrar elementos sincronizados?'), findsOneWidget);
      expect(
        find.text(
          'Se eliminará 1 elemento del móvil. Esta acción no se puede deshacer.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('Cancelar'));
      await tester.pumpAndSettle();

      // Sin ordenador con el que comprobarlo, confirmar tampoco borra nada.
      await tester.tap(find.text('Borrar seleccionadas (1)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Borrar'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.textContaining('No se ha borrado nada'), findsOneWidget);

      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        expect(await synced.count(), 1);
        await db.close();
        await dir.delete(recursive: true);
      });
    },
  );

  group('selección por arrastre', () {
    late Directory dir;
    late Database db;

    Future<void> open(WidgetTester tester, {bool grid = false}) async {
      SharedPreferences.setMockInitialValues({
        if (grid) 'cleanupViewMode': 'grid',
      });
      await tester.runAsync(() async {
        final prefs = await SharedPreferences.getInstance();
        dir = await Directory.systemTemp.createTemp('fs_cleanup_drag_');
        db = await LocalDb(dir.path).open();
        for (var i = 0; i < 40; i++) {
          await db.insert('synced_media', {
            'local_uri': 'file:///tmp/$i.jpg',
            'sha256': 'hash-$i',
            'original_name': 'foto-$i.jpg',
            'asset_id': 'asset-$i',
            'synced_at': 1000 - i,
          });
        }
        await tester.pumpWidget(
          MaterialApp(
            home: SyncedCleanupScreen(synced: SyncedStore(db), prefs: prefs),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
    }

    Future<void> close(WidgetTester tester) => tester.runAsync(() async {
      await db.close();
      await dir.delete(recursive: true);
    });

    Future<TestGesture> longPress(WidgetTester tester, String name) async {
      final gesture = await tester.startGesture(
        tester.getCenter(find.text(name)),
      );
      await tester.pump(const Duration(milliseconds: 600));
      return gesture;
    }

    Finder count(int n) => find.text('Borrar seleccionadas ($n)');

    for (final grid in [false, true]) {
      testWidgets('selecciona un rango en ${grid ? 'cuadrícula' : 'lista'}', (
        tester,
      ) async {
        await open(tester, grid: grid);
        final gesture = await longPress(tester, 'foto-1.jpg');
        expect(count(1), findsOneWidget);

        await gesture.moveTo(tester.getCenter(find.text('foto-4.jpg')));
        await tester.pump();
        expect(count(4), findsOneWidget);

        // Retroceder reduce la selección.
        await gesture.moveTo(tester.getCenter(find.text('foto-2.jpg')));
        await tester.pump();
        expect(count(2), findsOneWidget);
        await gesture.up();
        await tester.pump();
        expect(count(2), findsOneWidget);

        // Un toque normal sigue marcando y desmarcando de una en una.
        await tester.tap(find.text('foto-0.jpg'));
        await tester.pump();
        expect(count(3), findsOneWidget);
        await close(tester);
      });
    }

    testWidgets('desmarca un rango si empieza en una marcada', (tester) async {
      await open(tester);
      await tester.tap(find.byTooltip('Seleccionar todas'));
      await tester.pump();
      expect(count(40), findsOneWidget);

      final gesture = await longPress(tester, 'foto-0.jpg');
      await gesture.moveTo(tester.getCenter(find.text('foto-2.jpg')));
      await tester.pump();
      await gesture.up();
      await tester.pump();
      expect(count(37), findsOneWidget);

      // El mismo botón completa la selección y después la quita.
      await tester.tap(find.byTooltip('Seleccionar todas'));
      await tester.pump();
      expect(count(40), findsOneWidget);
      await tester.tap(find.byTooltip('Quitar la selección'));
      await tester.pump();
      expect(count(0), findsOneWidget);
      await close(tester);
    });

    testWidgets('se desplaza sola al llegar al borde', (tester) async {
      await open(tester);
      final gesture = await longPress(tester, 'foto-0.jpg');
      final area = tester.getRect(find.byType(ListView));
      await gesture.moveTo(Offset(area.center.dx, area.bottom - 2));
      for (var i = 0; i < 400; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(find.text('foto-39.jpg'), findsOneWidget);
      expect(count(40), findsOneWidget);
      await gesture.up();
      await tester.pump();
      await close(tester);
    });

    testWidgets('deslizar sin mantener pulsado solo desplaza la lista', (
      tester,
    ) async {
      await open(tester);
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump();
      expect(count(0), findsOneWidget);
      expect(find.text('foto-0.jpg'), findsNothing);
      await close(tester);
    });
  });

  testWidgets(
    'alterna entre vista de lista y cuadrícula y recuerda la elección',
    (tester) async {
      late Directory dir;
      late Database db;
      late SyncedStore synced;
      late SharedPreferences prefs;

      SharedPreferences.setMockInitialValues({});
      await tester.runAsync(() async {
        prefs = await SharedPreferences.getInstance();
        dir = await Directory.systemTemp.createTemp('fs_cleanup_view_');
        db = await LocalDb(dir.path).open();
        synced = SyncedStore(db);
        await synced.markSynced(
          'file:///tmp/grid.jpg',
          'hash-grid',
          originalName: 'grid.jpg',
          assetId: 'asset-grid',
        );
        await tester.pumpWidget(
          MaterialApp(home: SyncedCleanupScreen(synced: synced, prefs: prefs)),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      expect(find.byType(CheckboxListTile), findsOneWidget);
      expect(find.byType(GridView), findsNothing);

      await tester.tap(find.byTooltip('Vista de cuadrícula'));
      await tester.pump();

      expect(find.byType(GridView), findsOneWidget);
      expect(find.byType(CheckboxListTile), findsNothing);
      expect(prefs.getString('cleanupViewMode'), 'grid');

      await tester.tap(find.byTooltip('Vista de lista'));
      await tester.pump();

      expect(find.byType(ListView), findsOneWidget);
      expect(prefs.getString('cleanupViewMode'), 'list');

      await tester.runAsync(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
    },
  );

  testWidgets(
    'el pellizco redimensiona miniaturas y un dedo desplaza la rejilla',
    (tester) async {
      late Directory dir;
      late Database db;
      late UploadQueue queue;
      late SharedPreferences prefs;

      await tester.runAsync(() async {
        SharedPreferences.setMockInitialValues({});
        prefs = await SharedPreferences.getInstance();
        dir = await Directory.systemTemp.createTemp('fs_widget_pinch_');
        db = await LocalDb(dir.path).open();
        queue = UploadQueue(db);
        for (var i = 0; i < 24; i++) {
          await queue.enqueue(
            PendingUpload(
              sha256: 'hash-$i',
              localUri: 'file:///tmp/photo-$i.jpg',
              originalName: 'photo-$i.jpg',
              mime: 'image/jpeg',
              size: 1,
              takenAt: 1,
              createdAt: DateTime.now().millisecondsSinceEpoch,
            ),
          );
        }
        await tester.pumpWidget(
          MaterialApp(
            home: StatusScreen(
              queue: queue,
              syncedStore: SyncedStore(db),
              syncNow: () async {},
              onPair: () {},
              prefs: prefs,
            ),
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();

      double tileExtent() =>
          (tester.widget<GridView>(find.byType(GridView)).gridDelegate
                  as SliverGridDelegateWithMaxCrossAxisExtent)
              .maxCrossAxisExtent;

      expect(tileExtent(), 128);

      final firstFinger = await tester.startGesture(
        const Offset(300, 250),
        pointer: 1,
      );
      final secondFinger = await tester.startGesture(
        const Offset(400, 250),
        pointer: 2,
      );
      await tester.pump();
      await firstFinger.moveTo(const Offset(270, 250));
      await secondFinger.moveTo(const Offset(430, 250));
      await tester.pump();

      expect(tileExtent(), greaterThan(128));

      await firstFinger.up();
      await secondFinger.up();
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      expect(prefs.getDouble('thumbExtent'), greaterThan(128));

      final scrollable = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(GridView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.drag(find.byType(GridView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(scrollable.position.pixels, greaterThan(0));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await db.close();
        await dir.delete(recursive: true);
      });
    },
  );

  testWidgets('actualiza el contador cuando el servicio cambia la cola', (
    tester,
  ) async {
    late Directory dir;
    late Database db;
    late Database backgroundDb;
    late UploadQueue queue;

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      dir = await Directory.systemTemp.createTemp('fs_widget_refresh_');
      db = await LocalDb(dir.path).open();
      backgroundDb = await LocalDb(dir.path).open(singleInstance: false);
      queue = UploadQueue(db);
      await tester.pumpWidget(
        MaterialApp(
          home: StatusScreen(
            queue: queue,
            syncedStore: SyncedStore(db),
            syncNow: () async {},
            onPair: () {},
            prefs: prefs,
          ),
        ),
      );
      await Future<void>.delayed(const Duration(milliseconds: 50));
    });
    await tester.pump();

    expect(find.text('Cola (0)'), findsOneWidget);

    await tester.runAsync(() async {
      await UploadQueue(backgroundDb).enqueue(
        PendingUpload(
          sha256: 'background',
          localUri: 'file:///tmp/background.jpg',
          originalName: 'background.jpg',
          mime: 'image/jpeg',
          size: 1,
          takenAt: 1,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ),
      );
    });
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(seconds: 2, milliseconds: 100)),
    );
    await tester.pump();

    expect(find.text('Cola (1)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() async {
      await backgroundDb.close();
      await db.close();
      await dir.delete(recursive: true);
    });
  });
}

import 'dart:io';

import 'package:lazo_core/lazo_core.dart';
import 'package:lazo_mobile/data/local_db.dart';
import 'package:lazo_mobile/data/synced_store.dart';
import 'package:lazo_mobile/data/upload_queue.dart';
import 'package:lazo_mobile/sync/cleanup_verifier.dart';
import 'package:lazo_mobile/sync/sync_client.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:test/test.dart';

class _FakeClient extends SyncClient {
  final Set<String> onDesktop;
  final bool offline;
  _FakeClient(this.onDesktop, {this.offline = false})
    : super(const PairingInfo(host: 'x', port: 1, token: 't'));

  @override
  Future<CheckResponse> check(CheckRequest request) async {
    if (offline) throw const SocketException('sin conexión');
    return onDesktop.contains(request.sha256)
        ? CheckResponse.exists()
        : CheckResponse.needed('u');
  }
}

void main() {
  late Directory dir;
  late Database db;
  late UploadQueue queue;
  late SyncedStore synced;

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('lazo_cleanup_');
    db = await LocalDb(dir.path).open();
    queue = UploadQueue(db);
    synced = SyncedStore(db);
  });
  tearDown(() async {
    await db.close();
    await dir.delete(recursive: true);
  });

  Future<File> addSynced(String name) async {
    final file = File('${dir.path}/$name');
    await file.writeAsString(name);
    await file.setLastModified(DateTime(2026));
    await synced.markSynced(
      file.uri.toString(),
      'sha-$name',
      originalName: name,
      assetId: 'id-$name',
    );
    return file;
  }

  CleanupVerifier verifier(SyncClient client) => CleanupVerifier(
    client: client,
    queue: queue,
    synced: synced,
    describe: (_) async => (takenAt: 5000, mime: 'image/jpeg'),
  );

  test('solo permite borrar lo que conserva el ordenador', () async {
    await addSynced('buena.jpg');
    final lost = await addSynced('perdida.jpg');

    final check = await verifier(
      _FakeClient({'sha-buena.jpg'}),
    ).verify(await synced.syncedItems());

    expect(check.safe.map((e) => e['original_name']), ['buena.jpg']);
    expect(check.kept, 1);
    final pending = (await queue.pending()).single;
    expect(pending.localUri, lost.uri.toString());
    expect(pending.takenAt, 5000);
    expect(await synced.isSynced(lost.uri.toString()), isFalse);
  });

  test('conserva y reenvía un archivo editado tras sincronizar', () async {
    final file = await addSynced('editada.jpg');
    await file.setLastModified(DateTime.now().add(const Duration(minutes: 1)));

    final check = await verifier(
      _FakeClient({'sha-editada.jpg'}),
    ).verify(await synced.syncedItems());

    expect(check.safe, isEmpty);
    expect(await queue.pendingCount(), 1);
  });

  test('sin conexión con el ordenador falla y no cambia nada', () async {
    await addSynced('foto.jpg');
    await expectLater(
      verifier(
        _FakeClient({}, offline: true),
      ).verify(await synced.syncedItems()),
      throwsA(isA<SocketException>()),
    );
    expect(await synced.count(), 1);
    expect(await queue.pendingCount(), 0);
  });
}

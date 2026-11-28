import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:test/test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_mobile/data/local_db.dart';
import 'package:foto_sync_mobile/data/upload_queue.dart';
import 'package:foto_sync_mobile/sync/sync_client.dart';
import 'package:foto_sync_mobile/sync/upload_worker.dart';

class _FakeClient extends SyncClient {
  final List<int> received = [];
  _FakeClient() : super(const PairingInfo(host: 'x', port: 1, token: 't'));

  @override
  Future<CheckResponse> check(CheckRequest request) async => CheckResponse.needed('u-1');

  @override
  Future<ChunkAck> sendChunk(String uploadId, int index, List<int> bytes) async {
    received.addAll(bytes);
    return ChunkAck(index, index + 1);
  }

  @override
  Future<int> complete(String uploadId) async => 42;
}

void main() {
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  test('el worker sube por chunks y limpia la cola', () async {
    final dir = await Directory.systemTemp.createTemp('fs_worker_');
    final file = File('${dir.path}/foto.jpg');
    final bytes = utf8.encode('abcdef');
    await file.writeAsBytes(bytes);
    final db = await LocalDb(dir.path).open();
    final queue = UploadQueue(db);
    final hash = sha256.convert(bytes).toString();
    await queue.enqueue(PendingUpload(
      sha256: hash,
      localUri: file.uri.toString(),
      originalName: 'foto.jpg',
      mime: 'image/jpeg',
      size: bytes.length,
      takenAt: 1,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    ));
    final client = _FakeClient();
    final worker = UploadWorker(queue, client);
    await worker.runOnce();

    expect(client.received, bytes);
    expect((await queue.pending()).isEmpty, isTrue);
    await db.close();
  });

  test('un archivo desaparecido se marca como error', () async {
    final dir = await Directory.systemTemp.createTemp('fs_worker2_');
    final db = await LocalDb(dir.path).open();
    final queue = UploadQueue(db);
    await queue.enqueue(PendingUpload(
      sha256: 'abc',
      localUri: Uri.file('${dir.path}/no-existe.jpg').toString(),
      originalName: 'no-existe.jpg',
      mime: 'image/jpeg',
      size: 1,
      takenAt: 1,
      createdAt: DateTime.now().millisecondsSinceEpoch,
    ));
    final worker = UploadWorker(queue, _FakeClient());
    await worker.runOnce();
    final pending = await queue.pending();
    expect(pending.single.status, 'error');
    expect(pending.single.lastError, contains('no existe'));
    await db.close();
  });
}

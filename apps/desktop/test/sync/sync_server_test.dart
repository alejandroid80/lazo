import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/data/database.dart';
import 'package:foto_sync_desktop/data/media_repository.dart';
import 'package:foto_sync_desktop/sync/sync_server.dart';
import 'package:foto_sync_desktop/sync/upload_manager.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  setUpAll(() => sqfliteFfiInit());

  Future<(SyncServer, String)> setup() async {
    final db = await AppDatabase(inMemoryDatabasePath).open();
    final layout = PathLayout(await Directory.systemTemp.createTemp('fs_server_'));
    await layout.ensureStructure();
    final manager = UploadManager(db, layout, MediaRepository(db, layout));
    final server = SyncServer(manager, token: 'token-secreto', deviceName: 'PC');
    await server.start(port: 0);
    return (server, 'token-secreto');
  }

  test('health funciona sin token', () async {
    final (server, _) = await setup();
    final client = HttpClient();
    final req = await client.get('127.0.0.1', server.port, '/api/health');
    final res = await req.close();
    final body = jsonDecode(await res.transform(utf8.decoder).join()) as Map<String, Object?>;
    expect(res.statusCode, 200);
    expect(body['app'], 'fotosync');
    expect(body['version'], 1);
    await server.stop();
    client.close();
  });

  test('check sin token devuelve 401', () async {
    final (server, _) = await setup();
    final client = HttpClient();
    final req = await client.post('127.0.0.1', server.port, '/api/media/check');
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({'sha256': 'x', 'size': 1, 'originalName': 'a', 'mime': 'image/jpeg', 'takenAt': 1}));
    final res = await req.close();
    expect(res.statusCode, 401);
    await server.stop();
    client.close();
  });

  test('flujo completo check -> chunk -> complete', () async {
    final (server, token) = await setup();
    final client = HttpClient();
    final bytes = utf8.encode('abcdef');
    final hash = sha256.convert(bytes).toString();

    final checkReq = await client.post('127.0.0.1', server.port, '/api/media/check');
    checkReq.headers.add('Authorization', 'Bearer $token');
    checkReq.headers.contentType = ContentType.json;
    checkReq.write(jsonEncode({
      'sha256': hash,
      'size': bytes.length,
      'originalName': 'foto.jpg',
      'mime': 'image/jpeg',
      'takenAt': 1000,
    }));
    final checkRes = await checkReq.close();
    expect(checkRes.statusCode, 200);
    final decoded = jsonDecode(await checkRes.transform(utf8.decoder).join()) as Map<String, Object?>;
    expect(decoded['status'], 'needed');
    final uploadId = decoded['uploadId'] as String;

    final chunkReq = await client.post('127.0.0.1', server.port, '/api/media/upload/$uploadId/chunk/0');
    chunkReq.headers.add('Authorization', 'Bearer $token');
    chunkReq.headers.contentType = ContentType.parse('application/octet-stream');
    chunkReq.add(bytes);
    final chunkRes = await chunkReq.close();
    expect(chunkRes.statusCode, 200);
    expect(jsonDecode(await chunkRes.transform(utf8.decoder).join())['nextExpected'], 1);

    final completeReq = await client.post('127.0.0.1', server.port, '/api/media/upload/$uploadId/complete');
    completeReq.headers.add('Authorization', 'Bearer $token');
    final completeRes = await completeReq.close();
    expect(completeRes.statusCode, 200);
    expect(jsonDecode(await completeRes.transform(utf8.decoder).join())['mediaId'], greaterThan(0));

    await server.stop();
    client.close();
  });
}
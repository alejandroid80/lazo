import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_mobile/sync/sync_client.dart';

void main() {
  test('SyncClient envía el token y parsea check', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      expect(request.headers.value('Authorization'), 'Bearer tok');
      await request.drain<void>();
      request.response.headers.contentType = ContentType.json;
      request.response.write(
        jsonEncode({'status': 'needed', 'uploadId': 'u-1'}),
      );
      await request.response.close();
    });

    final client = SyncClient(
      PairingInfo(host: '127.0.0.1', port: server.port, token: 'tok'),
    );
    final result = await client.check(
      CheckRequest(
        sha256: 'abc',
        size: 1,
        originalName: 'a.jpg',
        mime: 'image/jpeg',
        takenAt: 1,
      ),
    );
    expect(result.status, CheckStatus.needed);
    expect(result.uploadId, 'u-1');
    await server.close();
  });

  test('SyncClient maneja respuestas HTTP de error que no son JSON', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((request) async {
      await request.drain<void>();
      request.response.statusCode = HttpStatus.internalServerError;
      request.response.headers.contentType = ContentType.text;
      request.response.write('Internal Server Error');
      await request.response.close();
    });

    final client = SyncClient(
      PairingInfo(host: '127.0.0.1', port: server.port, token: 'tok'),
    );
    await expectLater(
      client.complete('upload-1'),
      throwsA(isA<SyncException>()),
    );
    await server.close();
  });

  test('PairingInfo.parse acepta la URI escaneada', () {
    final info = PairingInfo.parse('fotosync://192.168.1.7:8080/pair?t=tok');
    expect(info.host, '192.168.1.7');
    expect(info.port, 8080);
    expect(info.token, 'tok');
  });
}

import 'dart:convert';
import 'dart:typed_data';
import 'dart:io';

import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import 'upload_manager.dart';

class SyncServer {
  UploadManager uploads;
  final String token;
  final String deviceName;
  HttpServer? _server;

  SyncServer(this.uploads, {required this.token, required this.deviceName});

  int get port => _server?.port ?? 0;

  Future<int> start({int port = 8765}) async {
    final router = Router()
      ..get('/api/health', _health)
      ..post('/api/media/check', _check)
      ..post('/api/media/upload/<uploadId>/chunk/<index>', _chunk)
      ..post('/api/media/upload/<uploadId>/complete', _complete);

    final handler = Pipeline()
        .addMiddleware(_jsonErrors)
        .addMiddleware(_authorize)
        .addHandler(router.call);

    _server = await shelf_io.serve(handler, InternetAddress.anyIPv4, port);
    return _server!.port;
  }

  Future<void> stop() async {
    await _server?.close(force: true);
    _server = null;
  }

  Middleware get _authorize =>
      (Handler inner) => (Request request) async {
        final path = request.url.path;
        if (path == 'api/health' || path == '/api/health') {
          return inner(request);
        }
        final header = request.headers['Authorization'] ?? '';
        if (header != 'Bearer $token') {
          return Response(
            401,
            body: jsonEncode({'error': 'token inválido'}),
            headers: {'Content-Type': 'application/json'},
          );
        }
        return inner(request);
      };

  Middleware get _jsonErrors =>
      (Handler inner) => (Request request) async {
        try {
          return await inner(request);
        } catch (error, stackTrace) {
          stderr.writeln(
            'Unhandled sync request ${request.method} ${request.url.path}: '
            '$error\n$stackTrace',
          );
          return Response(
            500,
            body: jsonEncode({'error': 'error interno del servidor'}),
            headers: {'Content-Type': 'application/json'},
          );
        }
      };

  Future<Response> _health(Request request) async {
    final body = HealthResponse('fotosync', protocolVersion, deviceName);
    return Response.ok(
      jsonEncode(body.toJson()),
      headers: {'Content-Type': 'application/json'},
    );
  }

  Future<Response> _check(Request request) async {
    try {
      final json =
          jsonDecode(await request.readAsString()) as Map<String, Object?>;
      final result = await uploads.check(CheckRequest.fromJson(json));
      return Response.ok(
        jsonEncode(result.toJson()),
        headers: {'Content-Type': 'application/json'},
      );
    } on SyncException catch (e) {
      return _error(e);
    }
  }

  Future<Response> _chunk(Request request) async {
    try {
      final uploadId = request.params['uploadId']!;
      final index = int.parse(request.params['index']!);
      final stream = request.read();
      final builder = BytesBuilder();
      await for (final part in stream) {
        builder.add(part);
      }
      final bytes = builder.takeBytes();
      final ack = await uploads.acceptChunk(uploadId, index, bytes);
      return Response.ok(
        jsonEncode(ack.toJson()),
        headers: {'Content-Type': 'application/json'},
      );
    } on FormatException {
      return Response(
        400,
        body: jsonEncode({'error': 'índice de chunk inválido'}),
        headers: {'Content-Type': 'application/json'},
      );
    } on SyncException catch (e) {
      return _error(e);
    }
  }

  Future<Response> _complete(Request request) async {
    try {
      final id = await uploads.complete(request.params['uploadId']!);
      return Response.ok(
        jsonEncode(CompleteResponse(id).toJson()),
        headers: {'Content-Type': 'application/json'},
      );
    } on SyncException catch (e) {
      return _error(e);
    }
  }

  Response _error(SyncException e) => Response(
    e.statusCode,
    body: jsonEncode({'error': e.message}),
    headers: {'Content-Type': 'application/json'},
  );
}

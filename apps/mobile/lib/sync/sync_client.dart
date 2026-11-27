import 'dart:convert';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:http/http.dart' as http;

class SyncClient {
  final PairingInfo pairing;
  SyncClient(this.pairing);

  Uri _uri(String path) => Uri(scheme: 'http', host: pairing.host, port: pairing.port, path: path);

  Map<String, String> get _jsonHeaders => {
        'Authorization': 'Bearer ${pairing.token}',
        'Content-Type': 'application/json',
      };

  Map<String, String> get _binaryHeaders => {
        'Authorization': 'Bearer ${pairing.token}',
        'Content-Type': 'application/octet-stream',
      };

  Future<HealthResponse> health() async {
    final response = await http.get(_uri('/api/health'));
    _check(response);
    return HealthResponse.fromJson(jsonDecode(response.body) as Map<String, Object?>);
  }

  Future<CheckResponse> check(CheckRequest request) async {
    final response = await http.post(_uri('/api/media/check'),
        headers: _jsonHeaders, body: jsonEncode(request.toJson()));
    _check(response);
    return CheckResponse.fromJson(jsonDecode(response.body) as Map<String, Object?>);
  }

  Future<ChunkAck> sendChunk(String uploadId, int index, List<int> bytes) async {
    final response = await http.post(
      _uri('/api/media/upload/$uploadId/chunk/$index'),
      headers: _binaryHeaders,
      body: bytes,
    );
    _check(response);
    return ChunkAck.fromJson(jsonDecode(response.body) as Map<String, Object?>);
  }

  Future<int> complete(String uploadId) async {
    final response = await http.post(
      _uri('/api/media/upload/$uploadId/complete'),
      headers: _jsonHeaders,
    );
    _check(response);
    return CompleteResponse.fromJson(jsonDecode(response.body) as Map<String, Object?>).mediaId;
  }

  void _check(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) return;
    final body = jsonDecode(response.body) as Map<String, Object?>;
    throw SyncException(response.statusCode, body['error'] as String? ?? 'error de red');
  }
}
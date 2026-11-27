const int protocolVersion = 1;
const int chunkSize = 1024 * 1024;

class CheckRequest {
  final String sha256;
  final int size;
  final String originalName;
  final String mime;
  final int takenAt;

  const CheckRequest({
    required this.sha256,
    required this.size,
    required this.originalName,
    required this.mime,
    required this.takenAt,
  });

  Map<String, Object?> toJson() => {
        'sha256': sha256,
        'size': size,
        'originalName': originalName,
        'mime': mime,
        'takenAt': takenAt,
      };

  factory CheckRequest.fromJson(Map<String, Object?> json) => CheckRequest(
        sha256: json['sha256'] as String,
        size: (json['size'] as num).toInt(),
        originalName: json['originalName'] as String,
        mime: json['mime'] as String,
        takenAt: (json['takenAt'] as num).toInt(),
      );
}

enum CheckStatus { exists, needed }

class CheckResponse {
  final CheckStatus status;
  final String? uploadId;

  const CheckResponse._(this.status, this.uploadId);

  factory CheckResponse.exists() => const CheckResponse._(CheckStatus.exists, null);
  factory CheckResponse.needed(String uploadId) => CheckResponse._(CheckStatus.needed, uploadId);

  Map<String, Object?> toJson() => {
        'status': status.name,
        'uploadId': uploadId,
      };

  factory CheckResponse.fromJson(Map<String, Object?> json) {
    final status = CheckStatus.values.byName(json['status'] as String);
    final id = json['uploadId'] as String?;
    return CheckResponse._(status, id);
  }
}

class ChunkAck {
  final int received;
  final int nextExpected;
  const ChunkAck(this.received, this.nextExpected);

  Map<String, Object?> toJson() => {'received': received, 'nextExpected': nextExpected};
  factory ChunkAck.fromJson(Map<String, Object?> json) =>
      ChunkAck((json['received'] as num).toInt(), (json['nextExpected'] as num).toInt());
}

class CompleteResponse {
  final int mediaId;
  const CompleteResponse(this.mediaId);
  Map<String, Object?> toJson() => {'status': 'ok', 'mediaId': mediaId};
  factory CompleteResponse.fromJson(Map<String, Object?> json) =>
      CompleteResponse((json['mediaId'] as num).toInt());
}

class HealthResponse {
  final String app;
  final int version;
  final String deviceName;
  const HealthResponse(this.app, this.version, this.deviceName);

  Map<String, Object?> toJson() => {'app': app, 'version': version, 'deviceName': deviceName};
  factory HealthResponse.fromJson(Map<String, Object?> json) => HealthResponse(
        json['app'] as String,
        (json['version'] as num).toInt(),
        json['deviceName'] as String,
      );
}

class PairingInfo {
  final String host;
  final int port;
  final String token;

  const PairingInfo({required this.host, required this.port, required this.token});

  Uri get uri => Uri(
        scheme: 'fotosync',
        host: host,
        port: port,
        path: '/pair',
        queryParameters: {'t': token},
      );

  @override
  String toString() => uri.toString();

  Map<String, Object?> toJson() => {'host': host, 'port': port, 'token': token};

  factory PairingInfo.fromJson(Map<String, Object?> json) => PairingInfo(
        host: json['host'] as String,
        port: (json['port'] as num).toInt(),
        token: json['token'] as String,
      );

  factory PairingInfo.parse(String raw) {
    final uri = Uri.parse(raw.trim());
    final token = uri.queryParameters['t'] ?? '';
    if (uri.scheme != 'fotosync' ||
        uri.path != '/pair' ||
        uri.host.isEmpty ||
        uri.port <= 0 ||
        token.isEmpty) {
      throw const FormatException('QR de emparejamiento no válido');
    }
    return PairingInfo(host: uri.host, port: uri.port, token: token);
  }
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';

void main() {
  test('CheckRequest serialize con claves del protocolo', () {
    final req = CheckRequest(
      sha256: 'abc',
      size: 42,
      originalName: 'foto.jpg',
      mime: 'image/jpeg',
      takenAt: 123,
    );
    expect(req.toJson(), {
      'sha256': 'abc',
      'size': 42,
      'originalName': 'foto.jpg',
      'mime': 'image/jpeg',
      'takenAt': 123,
    });
  });

  test('CheckResponse distingue exists de needed', () {
    expect(CheckResponse.exists().status, CheckStatus.exists);
    expect(CheckResponse.exists().uploadId, isNull);
    expect(CheckResponse.needed('u-9').uploadId, 'u-9');
    final decoded = CheckResponse.fromJson({'status': 'needed', 'uploadId': 'u-9'});
    expect(decoded.status, CheckStatus.needed);
  });

  test('PairingInfo genera y parsea la URI del QR', () {
    const info = PairingInfo(host: '192.168.1.7', port: 8080, token: 'tok');
    final raw = info.toString();
    expect(raw, contains('fotosync://192.168.1.7:8080/pair'));
    expect(raw, contains('t=tok'));
    final parsed = PairingInfo.parse(raw);
    expect(parsed.host, '192.168.1.7');
    expect(parsed.port, 8080);
    expect(parsed.token, 'tok');
  });

  test('PairingInfo rechaza una URI ajena', () {
    expect(() => PairingInfo.parse('https://example.com'), throwsFormatException);
  });

  test('el tamaño de chunk es 1 MiB', () {
    expect(chunkSize, 1024 * 1024);
    expect(protocolVersion, 1);
  });
}

import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_mobile/support/bug_report.dart';

void main() {
  test('builds a prefilled issue URL with only the report and versions', () {
    final uri = buildBugReportUri(
      description: 'La subida se queda en la cola & no termina',
      appVersion: '1.2.3',
      androidVersion: '17',
    );

    expect(uri.scheme, 'https');
    expect(uri.host, 'github.com');
    expect(uri.path, '/alejandroid80/lazo/issues/new');
    expect(uri.queryParameters['title'], 'Error en Lazo Android');
    expect(
      uri.queryParameters['body'],
      contains('La subida se queda en la cola & no termina'),
    );
    expect(uri.query, contains('%26'));
    expect(uri.queryParameters['body'], contains('Lazo: 1.2.3'));
    expect(uri.queryParameters['body'], contains('Android: 17'));
  });
}

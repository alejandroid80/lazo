Uri buildBugReportUri({
  required String description,
  required String appVersion,
  required String androidVersion,
}) {
  final body = [
    '## Descripción',
    '',
    description.trim(),
    '',
    '## Entorno',
    '- Lazo: $appVersion',
    '- Android: $androidVersion',
  ].join('\n');

  return Uri.https('github.com', '/alejandroid80/lazo/issues/new', {
    'title': 'Error en Lazo Android',
    'body': body,
  });
}

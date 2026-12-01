import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_mobile/ui/update_screen.dart';
import 'package:foto_sync_mobile/updates/mobile_updater.dart';

class _FakeMobileUpdater extends MobileUpdater {
  _FakeMobileUpdater(this.result) : super(readVersion: () async => '1.0.0');

  final UpdateCheckResult result;

  @override
  Future<String> currentVersion() async => '1.0.0';

  @override
  Future<UpdateCheckResult?> check() async => result;
}

UpdateCheckResult _updateResult() {
  return UpdateCheckResult(
    currentVersion: '1.0.0',
    release: GitHubRelease(
      tag: 'v1.1.0',
      version: '1.1.0',
      htmlUrl: Uri.parse(
        'https://github.com/alejandroid80/lazo/releases/tag/v1.1.0',
      ),
      notes: 'Novedades de la versión 1.1.0',
      publishedAt: DateTime(2026, 12, 1),
      assets: [
        ReleaseAsset(
          name: 'lazo-android-1.1.0.apk',
          url: Uri.parse('https://example.com/lazo-android-1.1.0.apk'),
          size: 100,
        ),
      ],
    ),
    asset: ReleaseAsset(
      name: 'lazo-android-1.1.0.apk',
      url: Uri.parse('https://example.com/lazo-android-1.1.0.apk'),
      size: 100,
    ),
  );
}

void main() {
  testWidgets('muestra la versión disponible y el botón de instalar', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: LazoTheme.dracula,
        home: UpdateScreen(updater: _FakeMobileUpdater(_updateResult())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Actualizaciones'), findsOneWidget);
    expect(find.textContaining('Versión instalada: 1.0.0'), findsOneWidget);
    expect(find.text('Nueva versión disponible: 1.1.0'), findsOneWidget);
    expect(find.text('Descargar e instalar'), findsOneWidget);
    expect(find.text('Ver en GitHub'), findsOneWidget);
  });

  testWidgets('indica cuando no hay actualizaciones', (tester) async {
    final result = UpdateCheckResult(
      currentVersion: '1.1.0',
      release: GitHubRelease(
        tag: 'v1.1.0',
        version: '1.1.0',
        htmlUrl: Uri.parse(
          'https://github.com/alejandroid80/lazo/releases/tag/v1.1.0',
        ),
        notes: '',
        publishedAt: null,
        assets: const [],
      ),
      asset: null,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: LazoTheme.dracula,
        home: UpdateScreen(updater: _FakeMobileUpdater(result)),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Estás al día'), findsOneWidget);
    expect(find.text('Descargar e instalar'), findsNothing);
  });
}

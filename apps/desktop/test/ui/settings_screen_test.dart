import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/ui/settings_screen.dart';
import 'package:foto_sync_desktop/updates/desktop_updater.dart';

class _FakeDesktopUpdater extends DesktopUpdater {
  _FakeDesktopUpdater(this.result)
    : super(readVersion: () async => '1.0.0', target: UpdateTarget.linux);

  final UpdateCheckResult? result;

  @override
  Future<String> currentVersion() async => '1.0.0';

  @override
  Future<UpdateCheckResult?> check() async => result;
}

UpdateCheckResult _updateResult({ReleaseAsset? asset}) {
  return UpdateCheckResult(
    currentVersion: '1.0.0',
    release: GitHubRelease(
      tag: 'v1.1.0',
      version: '1.1.0',
      htmlUrl: Uri.parse(
        'https://github.com/alejandroid80/lazo/releases/tag/v1.1.0',
      ),
      notes: 'Novedades de la versión 1.1.0',
      publishedAt: DateTime(2026, 12, 1, 10, 30),
      assets: [if (asset != null) asset],
    ),
    asset: asset,
  );
}

void main() {
  testWidgets('los ajustes mantienen sus controles en una ventana estrecha', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(640, 720));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(currentPath: '/tmp/lazo', onSave: (_) async {}),
      ),
    );

    expect(find.text('Ruta de la carpeta'), findsOneWidget);
    expect(find.text('Examinar'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('muestra la versión nueva y ofrece actualizar', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final updater = _FakeDesktopUpdater(
      _updateResult(
        asset: ReleaseAsset(
          name: 'lazo-linux-x64-1.1.0-1.tar.gz',
          url: Uri.parse('https://example.com/lazo-linux.tar.gz'),
          size: 100,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          currentPath: '/tmp/lazo',
          onSave: (_) async {},
          updater: updater,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Actualizaciones'), findsOneWidget);
    expect(find.textContaining('Versión instalada: 1.0.0'), findsOneWidget);
    expect(find.text('Nueva versión disponible: 1.1.0'), findsOneWidget);
    expect(find.text('Actualizar ahora'), findsOneWidget);
    expect(find.text('Ver en GitHub'), findsOneWidget);
  });

  testWidgets('indica cuando la versión instalada está al día', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final updater = _FakeDesktopUpdater(
      UpdateCheckResult(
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
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: SettingsScreen(
          currentPath: '/tmp/lazo',
          onSave: (_) async {},
          updater: updater,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Estás al día'), findsOneWidget);
    expect(find.text('Actualizar ahora'), findsNothing);
  });
}

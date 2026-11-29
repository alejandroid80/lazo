import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_desktop/ui/settings_screen.dart';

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
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/ui/pairing_dialog.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  testWidgets('muestra la URI de emparejamiento con host, puerto y token', (tester) async {
    const info = PairingInfo(host: '192.168.1.7', port: 8080, token: 'tok');
    await tester.pumpWidget(const MaterialApp(home: PairingDialog(info: info)));
    expect(find.textContaining('192.168.1.7:8080'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Escanea este QR con el móvil'), findsOneWidget);
  });
}
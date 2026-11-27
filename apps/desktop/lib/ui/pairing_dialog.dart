import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:qr_flutter/qr_flutter.dart';

class PairingDialog extends StatelessWidget {
  final PairingInfo info;
  const PairingDialog({super.key, required this.info});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emparejar móvil')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            QrImageView(data: info.toString(), version: QrVersions.auto, size: 240),
            const SizedBox(height: 16),
            const Text('Escanea este QR con el móvil'),
            const SizedBox(height: 8),
            SelectableText('${info.host}:${info.port}'),
          ],
        ),
      ),
    );
  }
}
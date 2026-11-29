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
      body: LayoutBuilder(
        builder: (context, constraints) {
          final instructions = Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.qr_code_2,
                size: 36,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(height: 20),
              Text(
                'Empareja tu móvil',
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 12),
              Text(
                'Escanea este código desde Lazo en Android para conectar '
                'ambos dispositivos en tu red local.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),
              _PairingStep(number: '1', text: 'Abre Lazo en tu móvil'),
              const SizedBox(height: 16),
              _PairingStep(number: '2', text: 'Escanea el código QR'),
              const SizedBox(height: 16),
              _PairingStep(
                number: '3',
                text: 'Mantén ambos dispositivos en la misma red local',
              ),
            ],
          );
          final qrPanel = Container(
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: QrImageView(
                    data: info.toString(),
                    version: QrVersions.auto,
                    size: 252,
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Escanea este QR con el móvil',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                SelectableText(
                  '${info.host}:${info.port}',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          );

          return Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(32),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 960),
                child: constraints.maxWidth < 760
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          instructions,
                          const SizedBox(height: 32),
                          Center(child: qrPanel),
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Expanded(child: instructions),
                          const SizedBox(width: 56),
                          qrPanel,
                        ],
                      ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _PairingStep extends StatelessWidget {
  final String number;
  final String text;

  const _PairingStep({required this.number, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 16,
          backgroundColor: Theme.of(context).colorScheme.primaryContainer,
          foregroundColor: Theme.of(context).colorScheme.onPrimaryContainer,
          child: Text(number, style: Theme.of(context).textTheme.labelLarge),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
        ),
      ],
    );
  }
}

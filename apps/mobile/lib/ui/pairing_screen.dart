import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'lazo_feedback.dart';

class PairingScreen extends StatefulWidget {
  final Future<void> Function(PairingInfo) onPaired;
  const PairingScreen({super.key, required this.onPaired});

  @override
  State<PairingScreen> createState() => _PairingScreenState();
}

class _PairingScreenState extends State<PairingScreen> {
  final _host = TextEditingController();
  final _port = TextEditingController(text: '8765');
  final _token = TextEditingController();
  bool _scanning = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() {
      _host.text = prefs.getString('host') ?? '';
      _port.text = (prefs.getInt('port') ?? 8765).toString();
      _token.text = prefs.getString('token') ?? '';
    });
  }

  Future<void> _save(PairingInfo info) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('host', info.host);
    await prefs.setInt('port', info.port);
    await prefs.setString('token', info.token);
    await widget.onPaired(info);
  }

  void _applyQr(String raw) {
    try {
      final info = PairingInfo.parse(raw);
      _save(info);
    } on FormatException {
      showLazoSnackBar(
        context,
        'El código QR no es válido.',
        icon: Icons.qr_code_2_rounded,
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Emparejar ordenador')),
      body: _scanning
          ? MobileScanner(onDetect: (capture) {
              final raw = capture.barcodes.isEmpty ? null : capture.barcodes.first.rawValue;
              if (raw == null) return;
              setState(() => _scanning = false);
              _applyQr(raw);
            })
          : Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  TextField(controller: _host, decoration: const InputDecoration(labelText: 'IP del ordenador')),
                  TextField(controller: _port, decoration: const InputDecoration(labelText: 'Puerto'),
                      keyboardType: TextInputType.number),
                  TextField(controller: _token, decoration: const InputDecoration(labelText: 'Token')),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () => _save(PairingInfo(
                      host: _host.text.trim(),
                      port: int.tryParse(_port.text.trim()) ?? 8765,
                      token: _token.text.trim(),
                    )),
                    child: const Text('Guardar'),
                  ),
                  TextButton(
                    onPressed: () => setState(() => _scanning = true),
                    child: const Text('Escanear QR'),
                  ),
                ],
              ),
            ),
    );
  }
}
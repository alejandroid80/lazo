import 'package:bonsoir/bonsoir.dart';

class DiscoveryService {
  final String deviceName;
  BonsoirBroadcast? _broadcast;

  DiscoveryService({required this.deviceName});

  Future<void> start(int port) async {
    final service = BonsoirService(
      name: 'FotoSync $deviceName',
      type: '_fotosync._tcp',
      port: port,
      attributes: {'device': deviceName, 'v': '1'},
    );
    _broadcast = BonsoirBroadcast(service: service);
    await _broadcast!.initialize();
    await _broadcast!.start();
  }

  Future<void> stop() async => _broadcast?.stop();
}
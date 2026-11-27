import 'dart:io';
import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path_provider/path_provider.dart';
import 'data/database.dart';
import 'data/media_repository.dart';
import 'data/album_repository.dart';
import 'ui/gallery_screen.dart';
import 'ui/thumbnail_cache.dart';
import 'sync/discovery.dart';
import 'sync/sync_server.dart';
import 'sync/upload_manager.dart';


Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final base = await getApplicationDocumentsDirectory();
  final layout = PathLayout(Directory('${base.path}/SincronizarFotos'));
  await layout.ensureStructure();
  final db = await AppDatabase(layout.databasePath).open();
  final media = MediaRepository(db, layout);
  final uploads = UploadManager(db, layout, media);

  final token = Platform.environment['FOTOSYNC_TOKEN'] ?? 'cambia-este-token';
  final deviceName = Platform.localHostname;
  final server = SyncServer(uploads, token: token, deviceName: deviceName);
  // El 8080 suele estar ocupado (p. ej. steamwebhelper); el puerto real se
  // publica igualmente por mDNS y viaja dentro del QR de emparejamiento.
  final port = await server.start(
    port: int.tryParse(Platform.environment['FOTOSYNC_PORT'] ?? '') ?? 8765,
  );

  final discovery = DiscoveryService(deviceName: deviceName);
  await discovery.start(port);

  final host = await _lanIp();
  final pairing = PairingInfo(host: host, port: port, token: token);

  runApp(MaterialApp(
    home: GalleryScreen(
      media: media,
      albums: AlbumRepository(db),
      cache: ThumbnailCache(layout),
      pairing: pairing,
    ),
  ));
}

Future<String> _lanIp() async {
  final interfaces = await NetworkInterface.list(type: InternetAddressType.IPv4, includeLoopback: false);
  for (final interface in interfaces) {
    for (final address in interface.addresses) {
      if (!address.isLoopback) return address.address;
    }
  }
  return '127.0.0.1';
}
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'data/album_repository.dart';
import 'data/database.dart';
import 'data/media_repository.dart';
import 'data/settings_store.dart';
import 'sync/discovery.dart';
import 'sync/sync_server.dart';
import 'sync/upload_manager.dart';
import 'ui/gallery_screen.dart';
import 'ui/thumbnail_cache.dart';
import 'updates/desktop_updater.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final supportDir = await getApplicationSupportDirectory();
  final docsDir = await getApplicationDocumentsDirectory();
  final fallback = '${docsDir.path}/SincronizarFotos';
  final store = SettingsStore(supportDir);
  final settings = await store.load(fallback);
  runApp(FotoSyncApp(store: store, initialSettings: settings));
}

class FotoSyncApp extends StatefulWidget {
  final SettingsStore store;
  final AppSettings initialSettings;
  const FotoSyncApp({
    super.key,
    required this.store,
    required this.initialSettings,
  });

  @override
  State<FotoSyncApp> createState() => _FotoSyncAppState();
}

class _FotoSyncAppState extends State<FotoSyncApp> {
  late AppSettings _settings;
  Database? _db;
  MediaRepository? _media;
  AlbumRepository? _albums;
  ThumbnailCache? _cache;
  SyncServer? _server;
  DiscoveryService? _discovery;
  PairingInfo? _pairing;
  final DesktopUpdater _updater = DesktopUpdater();
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings;
    _boot();
  }

  @override
  void dispose() {
    _shutdown();
    super.dispose();
  }

  Future<void> _shutdown() async {
    await _discovery?.stop();
    await _server?.stop();
    await _db?.close();
    _discovery = null;
    _server = null;
    _db = null;
  }

  Future<void> _boot() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await _shutdown();
      final layout = PathLayout(Directory(_settings.libraryPath));
      await layout.ensureStructure();
      final db = await AppDatabase(layout.databasePath).open();
      final media = MediaRepository(db, layout);
      final uploads = UploadManager(db, layout, media);
      final albums = AlbumRepository(db);
      final cache = ThumbnailCache(layout);

      final token =
          Platform.environment['FOTOSYNC_TOKEN'] ?? 'cambia-este-token';
      final deviceName = Platform.localHostname;
      SyncServer server;
      int port;
      if (_server != null) {
        server = _server!;
        server.uploads = uploads;
        port = server.port;
      } else {
        server = SyncServer(uploads, token: token, deviceName: deviceName);
        port = await server.start(
          port:
              int.tryParse(Platform.environment['FOTOSYNC_PORT'] ?? '') ?? 8765,
        );
      }

      final discovery = _discovery ?? DiscoveryService(deviceName: deviceName);
      if (_discovery == null) {
        await discovery.start(port);
      }

      final host = await _lanIp();
      final pairing = PairingInfo(host: host, port: port, token: token);

      if (!mounted) return;
      setState(() {
        _db = db;
        _media = media;
        _albums = albums;
        _cache = cache;
        _server = server;
        _discovery = discovery;
        _pairing = pairing;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = '$e';
      });
    }
  }

  Future<void> _changeLibrary(String newPath) async {
    final normalized = Directory(newPath).absolute.path;
    final next = _settings.copyWith(libraryPath: normalized);
    await widget.store.save(next);
    _settings = next;
    await _boot();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Lazo',
      theme: LazoTheme.dracula,
      themeMode: ThemeMode.dark,
      home: _buildHome(),
    );
  }

  Widget _buildHome() {
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'No se pudo iniciar Lazo',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Text(_error!, textAlign: TextAlign.center),
                const SizedBox(height: 16),
                FilledButton(onPressed: _boot, child: const Text('Reintentar')),
              ],
            ),
          ),
        ),
      );
    }
    return GalleryScreen(
      media: _media!,
      albums: _albums!,
      cache: _cache!,
      pairing: _pairing,
      libraryPath: _settings.libraryPath,
      onChangeLibrary: _changeLibrary,
      updater: _updater,
    );
  }
}

Future<String> _lanIp() async {
  final interfaces = await NetworkInterface.list(
    type: InternetAddressType.IPv4,
    includeLoopback: false,
  );
  for (final interface in interfaces) {
    for (final address in interface.addresses) {
      if (!address.isLoopback) return address.address;
    }
  }
  return '127.0.0.1';
}

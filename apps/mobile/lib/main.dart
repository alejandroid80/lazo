import 'package:flutter/material.dart';
import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'data/local_db.dart';
import 'data/synced_store.dart';
import 'data/upload_queue.dart';
import 'media/folder_selection.dart';
import 'media/media_observer.dart';
import 'sync/foreground_sync.dart';
import 'sync/sync_client.dart';
import 'sync/upload_worker.dart';
import 'ui/pairing_screen.dart';
import 'ui/status_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initForegroundTask();
  final dir = await getApplicationDocumentsDirectory();
  if (dir == null) return;
  final db = await LocalDb(dir.path).open();
  final queue = UploadQueue(db);
  final syncedStore = SyncedStore(db);
  final prefs = await SharedPreferences.getInstance();

  PairingInfo? pairing;
  final host = prefs.getString('host');
  final token = prefs.getString('token');
  if (host != null && token != null) {
    pairing = PairingInfo(host: host, port: prefs.getInt('port') ?? 8765, token: token);
  }

  runApp(FotoSyncApp(
    queue: queue,
    syncedStore: syncedStore,
    pairing: pairing,
    prefs: prefs,
  ));
}

class FotoSyncApp extends StatefulWidget {
  final UploadQueue queue;
  final SyncedStore syncedStore;
  final PairingInfo? pairing;
  final SharedPreferences prefs;
  const FotoSyncApp({super.key, required this.queue, required this.syncedStore, required this.pairing, required this.prefs});

  @override
  State<FotoSyncApp> createState() => _FotoSyncAppState();
}

class _FotoSyncAppState extends State<FotoSyncApp> {
  PairingInfo? _pairing;

  @override
  void initState() {
    super.initState();
    _pairing = widget.pairing;
    if (_pairing != null) startSyncService();
  }

  Future<int> _syncNow({bool rescan = false}) async {
    await widget.prefs.reload();
    final syncedStore = widget.syncedStore;
    if (rescan) {
      await FlutterForegroundTask.stopService();
      var serviceRunning = await FlutterForegroundTask.isRunningService;
      for (var i = 0; i < 20 && serviceRunning; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 150));
        serviceRunning = await FlutterForegroundTask.isRunningService;
      }
      await widget.queue.clear();
      await widget.prefs.remove('lastSeenMs');
    }
    final selected = FolderSelectionStore(widget.prefs).load();
    final lastSeen = rescan ? 0 : (widget.prefs.getInt('lastSeenMs') ?? 0);
    final observer = MediaObserver(widget.queue, lastSeen, selectedAlbumIds: selected);
    final syncedUris = await syncedStore.allUris();
    final newest = await observer.scan(syncedUris: syncedUris);
    await widget.prefs.setInt('lastSeenMs', newest);
    if (_pairing != null && !rescan) {
      await UploadWorker(widget.queue, SyncClient(_pairing!), synced: syncedStore).runOnce();
    }
    final pending = await widget.queue.pending();
    if (rescan && _pairing != null) {
      await startSyncService();
    }
    return pending.length;
  }

  @override
  Widget build(BuildContext context) {
    return WithForegroundTask(
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: LazoTheme.dracula,
        themeMode: ThemeMode.dark,
        home: _pairing == null
            ? PairingScreen(onPaired: _onPaired)
            : StatusScreen(
                queue: widget.queue,
                syncedStore: widget.syncedStore,
                syncNow: () async {
                  await _syncNow();
                },
                rescanNow: () => _syncNow(rescan: true),
                prefs: widget.prefs,
                onPair: () async {
                  await Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => PairingScreen(onPaired: _onPaired),
                  ));
                },
              ),
      ),
    );
  }

  Future<void> _onPaired(PairingInfo info) async {
    setState(() => _pairing = info);
    await startSyncService();
  }
}

import 'dart:io' show Directory;

import 'package:flutter_foreground_task/flutter_foreground_task.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/local_db.dart';
import '../data/synced_store.dart';
import '../data/upload_queue.dart';
import '../media/folder_selection.dart';
import '../media/media_observer.dart';
import '../sync/sync_client.dart';
import '../sync/upload_worker.dart';

// Sin esta anotación el compilador AOT poda la librería y el isolate de
// fondo de flutter_foreground_task falla con "Dart_LookupLibrary not found".
@pragma('vm:entry-point')
void startCallback() {
  FlutterForegroundTask.setTaskHandler(SyncTaskHandler());
}

Future<Directory> _getDocumentsDirectory() async {
  final appDocDir = await getApplicationDocumentsDirectory();
  return appDocDir;
}

class SyncTaskHandler extends TaskHandler {
  @override
  Future<void> onStart(DateTime timestamp, TaskStarter starter) async =>
      _scanAndUpload();

  @override
  Future<void> onRepeatEvent(DateTime timestamp) async => _scanAndUpload();

  @override
  Future<void> onDestroy(DateTime timestamp, bool isTimeout) async {}

  @override
  void onNotificationButtonPressed(String id) {}

  @override
  void onNotificationPressed() {}

  @override
  void onNotificationDismissed() {}

  Future<void> _scanAndUpload() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final host = prefs.getString('host');
    final token = prefs.getString('token');
    if (host == null || token == null) return;

    final pairing = PairingInfo(
      host: host,
      port: prefs.getInt('port') ?? 8765,
      token: token,
    );
    final dir = await _getDocumentsDirectory();
    // Keep the worker's closable handle separate from the UI isolate's connection.
    final db = await LocalDb(dir.path).open(singleInstance: false);
    final queue = UploadQueue(db);
    final lastSeen = prefs.getInt('lastSeenMs') ?? 0;
    final selected = FolderSelectionStore(prefs).load();
    final observer = MediaObserver(queue, lastSeen, selectedAlbumIds: selected);
    final syncedUris = await SyncedStore(db).allUris();
    // Sin Activity en este isolate: solo leer, nunca pedir permisos.
    final newest = await observer.scan(
      canRequestPermission: false,
      syncedUris: syncedUris,
    );
    await prefs.setInt('lastSeenMs', newest);
    await UploadWorker(
      queue,
      SyncClient(pairing),
      synced: SyncedStore(db),
    ).runOnce();
    await db.close();
  }
}

Future<void> initForegroundTask() async {
  FlutterForegroundTask.init(
    androidNotificationOptions: AndroidNotificationOptions(
      channelId: 'fotosync_sync',
      channelName: 'Sincronización de fotos',
      channelDescription: 'Estado de la sincronización con el ordenador',
      channelImportance: NotificationChannelImportance.LOW,
      priority: NotificationPriority.LOW,
    ),
    iosNotificationOptions: const IOSNotificationOptions(),
    foregroundTaskOptions: ForegroundTaskOptions(
      eventAction: ForegroundTaskEventAction.repeat(60000),
    ),
  );
}

Future<void> startSyncService() async {
  await FlutterForegroundTask.startService(
    notificationTitle: 'FotoSync',
    notificationText: 'Sincronizando fotos y vídeos',
    callback: startCallback,
  );
}

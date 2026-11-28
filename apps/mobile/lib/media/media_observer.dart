import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:photo_manager/photo_manager.dart';
import '../data/upload_queue.dart';

class MediaObserver {
  final UploadQueue queue;
  int _lastSeenMs;

  MediaObserver(this.queue, this._lastSeenMs);

  int get lastSeenMs => _lastSeenMs;

  /// En el isolate de fondo de flutter_foreground_task no hay Activity, y
  /// `requestPermissionExtend` revienta con un PlatformException. photo_manager
  /// documenta `setIgnorePermissionCheck` exactamente para este caso.
  Future<bool> _hasAccess(bool canRequestPermission) async {
    if (!canRequestPermission) {
      await PhotoManager.setIgnorePermissionCheck(true);
      return true;
    }
    try {
      final state = await PhotoManager.requestPermissionExtend();
      return state.isAuth || state.hasAccess;
    } catch (_) {
      return false;
    }
  }

  Future<int> scan({bool canRequestPermission = true}) async {
    if (!await _hasAccess(canRequestPermission)) return _lastSeenMs;

    final paths = await PhotoManager.getAssetPathList(hasAll: true, onlyAll: true);
    var newest = _lastSeenMs;
    for (final path in paths) {
      final count = await path.assetCountAsync;
      final assets = await path.getAssetListRange(start: 0, end: count);
      for (final asset in assets) {
        final ms = (asset.createDateSecond ?? asset.modifiedDateSecond ?? 0) * 1000;
        if (ms <= _lastSeenMs) continue;
        final file = await asset.file;
        if (file == null) continue;
        final name = asset.title ?? 'IMG_${asset.id}';
        await queue.enqueue(PendingUpload(
          sha256: '',
          localUri: file.uri.toString(),
          originalName: name,
          mime: asset.mimeType ?? 'image/jpeg',
          size: await file.length(),
          takenAt: ms,
          createdAt: DateTime.now().millisecondsSinceEpoch,
        ));
        if (ms > newest) newest = ms;
      }
    }
    _lastSeenMs = newest;
    return newest;
  }
}
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:photo_manager/photo_manager.dart';
import '../data/upload_queue.dart';

class MediaObserver {
  final UploadQueue queue;
  int _lastSeenMs;
  final List<String>? selectedAlbumIds;

  MediaObserver(this.queue, this._lastSeenMs, {this.selectedAlbumIds});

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

  static bool isDefaultCameraAlbum(AssetPathEntity path) {
    final name = path.name.toLowerCase();
    return name == 'camera' || name == 'dcim' || name.contains('dcim');
  }

  Future<List<AssetPathEntity>> _resolvePaths() async {
    final all = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      filterOption: FilterOptionGroup(),
    );
    final selected = selectedAlbumIds;
    if (selected == null) {
      final defaults = all.where(isDefaultCameraAlbum).toList();
      return defaults.isEmpty ? all.where((p) => p.isAll).toList() : defaults;
    }
    if (selected.isEmpty) return [];
    final byId = {for (final p in all) p.id: p};
    return selected.map((id) => byId[id]).whereType<AssetPathEntity>().toList();
  }

  Future<List<String>> resolvePathsForDebug() async {
    final paths = await _resolvePaths();
    return paths.map((p) => '${p.name}:${p.id}:${p.isAll}').toList();
  }

  Future<int> scan({bool canRequestPermission = true, Set<String> syncedUris = const {}}) async {
    if (!await _hasAccess(canRequestPermission)) return _lastSeenMs;

    final paths = await _resolvePaths();
    var newest = _lastSeenMs;
    for (final path in paths) {
      final count = await path.assetCountAsync;
      final assets = await path.getAssetListRange(start: 0, end: count);
      for (final asset in assets) {
        final ms = (asset.createDateSecond ?? asset.modifiedDateSecond ?? 0) * 1000;
        if (ms <= _lastSeenMs) continue;
        final file = await asset.file;
        if (file == null) continue;
        final uri = file.uri.toString();
        if (syncedUris.contains(uri)) {
          if (ms > newest) newest = ms;
          continue;
        }
        final name = asset.title ?? 'IMG_${asset.id}';
        await queue.enqueue(PendingUpload(
          sha256: '',
          localUri: uri,
          originalName: name,
          mime: asset.mimeType ?? 'image/jpeg',
          size: await file.length(),
          takenAt: ms,
          createdAt: DateTime.now().millisecondsSinceEpoch,
          assetId: asset.id,
        ));
        if (ms > newest) newest = ms;
      }
    }
    _lastSeenMs = newest;
    return newest;
  }
}
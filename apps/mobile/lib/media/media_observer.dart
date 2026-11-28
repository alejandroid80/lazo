import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:photo_manager/photo_manager.dart';

import '../data/upload_queue.dart';

Future<List<AssetPathEntity>> loadMediaPaths() {
  return PhotoManager.getAssetPathList(type: RequestType.common);
}

Future<void> forEachAssetPage<T>({
  required int count,
  required Future<List<T>> Function(int start, int end) loadPage,
  required Future<void> Function(T asset) onAsset,
  int pageSize = 200,
}) async {
  if (pageSize <= 0) {
    throw ArgumentError.value(
      pageSize,
      'pageSize',
      'Must be greater than zero',
    );
  }
  for (var start = 0; start < count; start += pageSize) {
    final end = start + pageSize < count ? start + pageSize : count;
    final assets = await loadPage(start, end);
    for (final asset in assets) {
      await onAsset(asset);
    }
  }
}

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
    final all = await loadMediaPaths();
    final selected = selectedAlbumIds;
    if (selected == null) {
      final defaults = all.where(isDefaultCameraAlbum).toList();
      final resolved = defaults.isEmpty
          ? all.where((p) => p.isAll).toList()
          : defaults;
      return resolved;
    }
    if (selected.isEmpty) return [];
    final byId = {for (final p in all) p.id: p};
    final resolved = selected
        .map((id) => byId[id])
        .whereType<AssetPathEntity>()
        .toList();
    return resolved;
  }

  Future<int> scan({
    bool canRequestPermission = true,
    Set<String> syncedUris = const {},
  }) async {
    if (!await _hasAccess(canRequestPermission)) return _lastSeenMs;

    final paths = await _resolvePaths();
    var newest = _lastSeenMs;
    for (final path in paths) {
      final count = await path.assetCountAsync;
      await forEachAssetPage<AssetEntity>(
        count: count,
        loadPage: (start, end) =>
            path.getAssetListRange(start: start, end: end),
        onAsset: (asset) async {
          final ms =
              (asset.createDateSecond ?? asset.modifiedDateSecond ?? 0) * 1000;
          if (ms <= _lastSeenMs) return;
          final file = await asset.file;
          if (file == null) return;
          final uri = file.uri.toString();
          if (syncedUris.contains(uri)) {
            if (ms > newest) newest = ms;
            return;
          }
          final name = asset.title ?? 'IMG_${asset.id}';
          await queue.enqueue(
            PendingUpload(
              sha256: '',
              localUri: uri,
              originalName: name,
              mime: asset.mimeType ?? 'image/jpeg',
              size: await file.length(),
              takenAt: ms,
              createdAt: DateTime.now().millisecondsSinceEpoch,
              assetId: asset.id,
            ),
          );
          if (ms > newest) newest = ms;
        },
      );
    }
    _lastSeenMs = newest;
    return newest;
  }
}

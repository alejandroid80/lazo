import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/synced_store.dart';
import '../data/upload_queue.dart';
import '../media/folder_selection.dart';
import 'folders_screen.dart';
import 'lazo_feedback.dart';
import 'synced_cleanup_screen.dart';

class StatusScreen extends StatefulWidget {
  final UploadQueue queue;
  final SyncedStore syncedStore;
  final Future<void> Function() syncNow;
  final Future<int> Function()? rescanNow;
  final VoidCallback onPair;
  final SharedPreferences prefs;
  const StatusScreen({
    super.key,
    required this.queue,
    required this.syncedStore,
    required this.syncNow,
    this.rescanNow,
    required this.onPair,
    required this.prefs,
  });

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  List<PendingUpload> _pending = [];
  List<Map<String, Object?>> _synced = [];
  bool _loading = true;
  bool _reloading = false;
  bool _checkingForChanges = false;
  Timer? _queueRefreshTimer;
  late double _tileExtent;
  final Map<int, Offset> _activePointers = {};
  double? _pinchStartDistance;
  double? _pinchStartExtent;

  static const List<double> _legacyTileExtents = [92, 128, 168, 220];
  static const double _minTileExtent = 92;
  static const double _maxTileExtent = 220;

  @override
  void initState() {
    super.initState();
    final savedExtent = widget.prefs.getDouble('thumbExtent');
    final legacyLevel = (widget.prefs.getInt('thumbLevel') ?? 1).clamp(
      0,
      _legacyTileExtents.length - 1,
    );
    _tileExtent =
        savedExtent?.clamp(_minTileExtent, _maxTileExtent).toDouble() ??
        _legacyTileExtents[legacyLevel];
    _ensureMediaPermission();
    _reload();
    _queueRefreshTimer = Timer.periodic(
      const Duration(seconds: 2),
      (_) => _refreshCounts(),
    );
  }

  @override
  void dispose() {
    _queueRefreshTimer?.cancel();
    super.dispose();
  }

  void _startPinch() {
    final points = _activePointers.values.take(2).toList();
    if (points.length != 2) return;
    final distance = (points[0] - points[1]).distance;
    if (distance == 0) return;
    _pinchStartDistance = distance;
    _pinchStartExtent = _tileExtent;
  }

  void _onPointerDown(PointerDownEvent event) {
    _activePointers[event.pointer] = event.localPosition;
    if (_activePointers.length == 2) {
      _startPinch();
      setState(() {});
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    if (!_activePointers.containsKey(event.pointer)) return;
    _activePointers[event.pointer] = event.localPosition;
    if (_activePointers.length < 2) return;
    if (_pinchStartDistance == null) {
      _startPinch();
      return;
    }
    final points = _activePointers.values.take(2).toList();
    final distance = (points[0] - points[1]).distance;
    final nextExtent = (_pinchStartExtent! * distance / _pinchStartDistance!)
        .clamp(_minTileExtent, _maxTileExtent)
        .toDouble();
    if ((nextExtent - _tileExtent).abs() < 0.5) return;
    setState(() => _tileExtent = nextExtent);
  }

  void _onPointerEnd(PointerEvent event) {
    final wasPinching = _activePointers.length >= 2;
    _activePointers.remove(event.pointer);
    final isPinching = _activePointers.length >= 2;
    if (wasPinching && !isPinching) {
      _pinchStartDistance = null;
      _pinchStartExtent = null;
      unawaited(widget.prefs.setDouble('thumbExtent', _tileExtent));
    } else if (isPinching) {
      _startPinch();
    }
    if (wasPinching != isPinching) setState(() {});
  }

  Future<void> _ensureMediaPermission() async {
    try {
      await PhotoManager.requestPermissionExtend();
    } catch (_) {}
  }

  Future<void> _reload() async {
    if (_reloading) return;
    _reloading = true;
    try {
      final pending = await widget.queue.pending();
      final synced = await _loadSynced();
      if (!mounted) return;
      setState(() {
        _pending = pending;
        _synced = synced;
        _loading = false;
      });
    } finally {
      _reloading = false;
    }
  }

  Future<void> _refreshCounts() async {
    if (!mounted || _loading || _reloading || _checkingForChanges) return;
    _checkingForChanges = true;
    try {
      final pendingCount = await widget.queue.pendingCount();
      final syncedCount = await widget.syncedStore.count();
      if (pendingCount != _pending.length || syncedCount != _synced.length) {
        await _reload();
      }
    } finally {
      _checkingForChanges = false;
    }
  }

  Future<List<Map<String, Object?>>> _loadSynced() async {
    return widget.syncedStore.syncedItems();
  }

  Future<void> _openCleanup() async {
    if (!mounted) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SyncedCleanupScreen(synced: widget.syncedStore),
      ),
    );
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Lazo'),
          actions: [
            IconButton(
              icon: const Icon(Icons.bug_report_outlined),
              tooltip: 'Diagnóstico',
              onPressed: _showDebug,
            ),
            IconButton(
              icon: const Icon(Icons.folder_open),
              tooltip: 'Carpetas a sincronizar',
              onPressed: () async {
                final changedResult = await Navigator.of(context).push<bool>(
                  MaterialPageRoute(
                    builder: (_) => FoldersScreen(
                      store: FolderSelectionStore(widget.prefs),
                    ),
                  ),
                );
                final changed = changedResult ?? false;
                int? pendingCount;
                if (changed && widget.rescanNow != null) {
                  pendingCount = await widget.rescanNow!();
                }
                await _reload();
                if (pendingCount != null && mounted) {
                  await _showRescanResult(pendingCount);
                }
              },
            ),
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Reescanear carpetas seleccionadas',
              onPressed: widget.rescanNow == null
                  ? null
                  : () async {
                      final pendingCount = await widget.rescanNow!();
                      await _reload();
                      if (mounted) {
                        await _showRescanResult(pendingCount);
                      }
                    },
            ),
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Borrar sincronizadas',
              onPressed: _openCleanup,
            ),
            IconButton(icon: const Icon(Icons.link), onPressed: widget.onPair),
          ],
          bottom: TabBar(
            tabs: [
              Tab(text: 'Cola (${_pending.length})'),
              Tab(text: 'Sincronizadas (${_synced.length})'),
            ],
          ),
        ),
        floatingActionButton: FloatingActionButton(
          onPressed: () async {
            await widget.syncNow();
            _reload();
          },
          child: const Icon(Icons.sync),
        ),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : TabBarView(children: [_buildPending(), _buildSynced()]),
      ),
    );
  }

  Widget _buildPending() {
    if (_pending.isEmpty) {
      return const Center(
        child: Text('No hay fotos pendientes de sincronizar'),
      );
    }
    return _buildGrid(
      itemCount: _pending.length,
      itemBuilder: (context, index) {
        final item = _pending[index];
        final isError = item.status == 'error';
        return _MediaTile(
          assetId: item.assetId,
          localUri: item.localUri,
          title: item.originalName,
          subtitle:
              '${item.status}${item.lastError == null ? '' : ' · ${item.lastError}'}',
          synced: false,
          isError: isError,
        );
      },
    );
  }

  Widget _buildSynced() {
    if (_synced.isEmpty) {
      return const Center(
        child: Text('Aún no hay fotos sincronizadas con el PC'),
      );
    }
    return _buildGrid(
      itemCount: _synced.length,
      itemBuilder: (context, index) {
        final item = _synced[index];
        final name = (item['original_name'] as String?)?.trim();
        final uri = item['local_uri'] as String? ?? '';
        final title = (name == null || name.isEmpty)
            ? uri.split('/').last
            : name;
        final syncedAt = item['synced_at'] as int?;
        final when = syncedAt == null
            ? ''
            : _formatDate(DateTime.fromMillisecondsSinceEpoch(syncedAt));
        return _MediaTile(
          assetId: item['asset_id'] as String?,
          localUri: item['local_uri'] as String?,
          title: title,
          subtitle: when.isEmpty
              ? 'Sincronizada con el PC'
              : 'Sincronizada · $when',
          synced: true,
          isError: false,
        );
      },
    );
  }

  Widget _buildGrid({
    required int itemCount,
    required Widget Function(BuildContext, int) itemBuilder,
  }) {
    return Listener(
      onPointerDown: _onPointerDown,
      onPointerMove: _onPointerMove,
      onPointerUp: _onPointerEnd,
      onPointerCancel: _onPointerEnd,
      child: GridView.builder(
        physics: _activePointers.length >= 2
            ? const NeverScrollableScrollPhysics()
            : null,
        padding: const EdgeInsets.all(8),
        gridDelegate: SliverGridDelegateWithMaxCrossAxisExtent(
          maxCrossAxisExtent: _tileExtent,
          mainAxisSpacing: 8,
          crossAxisSpacing: 8,
          childAspectRatio: 0.78,
        ),
        itemCount: itemCount,
        itemBuilder: itemBuilder,
      ),
    );
  }

  String _formatDate(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }

  Future<void> _showRescanResult(int pendingCount) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => LazoAlertDialog(
        icon: Icons.check_circle_outline,
        accentColor: LazoPalette.success,
        title: 'Reescaneo completado',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 16),
              decoration: BoxDecoration(
                color: LazoPalette.primaryContainer,
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                children: [
                  Text(
                    '$pendingCount',
                    style: Theme.of(context).textTheme.displaySmall?.copyWith(
                      color: LazoPalette.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    pendingCount == 1
                        ? 'elemento pendiente'
                        : 'elementos pendientes',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: LazoPalette.foreground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'La cola ya refleja las carpetas seleccionadas.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: LazoPalette.foregroundMuted,
              ),
            ),
          ],
        ),
        actions: [
          FilledButton.icon(
            onPressed: () => Navigator.pop(ctx),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Listo'),
          ),
        ],
      ),
    );
  }

  Future<void> _showDebug() async {
    await widget.prefs.reload();
    final selected = widget.prefs.getStringList('selectedAlbumIds');
    final lastSeen = widget.prefs.getInt('lastSeenMs');
    final pending = await widget.queue.pending();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => LazoAlertDialog(
        icon: Icons.sync_rounded,
        title: 'Estado de sincronización',
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _StatusInfoRow(label: 'En la cola', value: '${pending.length}'),
            const Divider(height: 20),
            _StatusInfoRow(
              label: 'Carpetas incluidas',
              value: selected == null ? 'Todas' : '${selected.length}',
            ),
            const Divider(height: 20),
            _StatusInfoRow(
              label: 'Último análisis',
              value: lastSeen == null
                  ? 'Sin registro'
                  : _formatDate(
                      DateTime.fromMillisecondsSinceEpoch(lastSeen),
                    ),
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Listo'),
          ),
        ],
      ),
    );
  }
}

class _StatusInfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _StatusInfoRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: LazoPalette.foregroundMuted,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: LazoPalette.foreground,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MediaTile extends StatefulWidget {
  final String? assetId;
  final String? localUri;
  final String title;
  final String subtitle;
  final bool synced;
  final bool isError;
  const _MediaTile({
    required this.assetId,
    required this.localUri,
    required this.title,
    required this.subtitle,
    required this.synced,
    required this.isError,
  });

  @override
  State<_MediaTile> createState() => _MediaTileState();
}

class _MediaTileState extends State<_MediaTile> {
  late Future<Uint8List?> _thumbFuture;

  @override
  void initState() {
    super.initState();
    _thumbFuture = _loadThumb();
  }

  @override
  void didUpdateWidget(covariant _MediaTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.assetId != widget.assetId ||
        oldWidget.localUri != widget.localUri) {
      _thumbFuture = _loadThumb();
    }
  }

  Future<Uint8List?> _loadThumb() async {
    final id = widget.assetId;
    if (id != null && id.isNotEmpty) {
      try {
        final asset = await AssetEntity.fromId(id);
        if (asset != null) {
          final data = await asset.thumbnailDataWithSize(
            const ThumbnailSize.square(300),
          );
          if (data != null) return data;
        }
      } catch (_) {}
    }
    final uri = widget.localUri;
    if (uri != null && uri.isNotEmpty) {
      try {
        final file = File.fromUri(Uri.parse(uri));
        if (await file.exists()) {
          return await file.readAsBytes();
        }
      } catch (_) {}
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final icon = widget.synced ? Icons.cloud_outlined : Icons.cloud_off;
    final iconColor = widget.synced
        ? LazoPalette.success
        : (widget.isError ? LazoPalette.error : colorScheme.primary);
    final label = widget.synced ? 'Sincronizada con el PC' : 'No sincronizada';
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                FutureBuilder<Uint8List?>(
                  future: _thumbFuture,
                  builder: (context, snapshot) {
                    final data = snapshot.data;
                    if (data != null) {
                      return Image.memory(data, fit: BoxFit.cover);
                    }
                    return Container(
                      color: colorScheme.surfaceContainerHigh,
                      alignment: Alignment.center,
                      child: Icon(
                        snapshot.connectionState == ConnectionState.waiting
                            ? Icons.image_outlined
                            : Icons.broken_image_outlined,
                        color: colorScheme.onSurfaceVariant,
                        size: 32,
                      ),
                    );
                  },
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: Container(
                    decoration: BoxDecoration(
                      color: colorScheme.surface.withValues(alpha: 0.88),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.all(2),
                    child: Icon(
                      icon,
                      size: 18,
                      color: iconColor,
                      semanticLabel: label,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 6, 6, 2),
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelMedium
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 0, 6, 6),
            child: Text(
              widget.subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: widget.isError
                    ? colorScheme.error
                    : colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

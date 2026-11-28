import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/local_db.dart';
import '../data/synced_store.dart';
import '../data/upload_queue.dart';
import '../media/folder_selection.dart';
import 'folders_screen.dart';
import 'synced_cleanup_screen.dart';

class StatusScreen extends StatefulWidget {
  final UploadQueue queue;
  final Future<void> Function() syncNow;
  final VoidCallback onPair;
  final SharedPreferences prefs;
  const StatusScreen({super.key, required this.queue, required this.syncNow, required this.onPair, required this.prefs});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  List<PendingUpload> _pending = [];
  List<Map<String, Object?>> _synced = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final pending = await widget.queue.pending();
    final synced = await _loadSynced();
    if (!mounted) return;
    setState(() {
      _pending = pending;
      _synced = synced;
      _loading = false;
    });
  }

  Future<List<Map<String, Object?>>> _loadSynced() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final db = await LocalDb(dir.path).open();
      final items = await SyncedStore(db).syncedItems();
      await db.close();
      return items;
    } catch (_) {
      return [];
    }
  }

  Future<void> _openCleanup() async {
    final dir = await getApplicationDocumentsDirectory();
    final db = await LocalDb(dir.path).open();
    final store = SyncedStore(db);
    if (!mounted) {
      await db.close();
      return;
    }
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SyncedCleanupScreen(synced: store),
    ));
    await db.close();
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('FotoSync'),
          actions: [
            IconButton(
              icon: const Icon(Icons.folder_open),
              tooltip: 'Carpetas a sincronizar',
              onPressed: () async {
                await Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => FoldersScreen(store: FolderSelectionStore(widget.prefs)),
                ));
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
            : TabBarView(
                children: [
                  _buildPending(),
                  _buildSynced(),
                ],
              ),
      ),
    );
  }

  Widget _buildPending() {
    if (_pending.isEmpty) {
      return const Center(child: Text('No hay fotos pendientes de sincronizar'));
    }
    return ListView.builder(
      itemCount: _pending.length,
      itemBuilder: (context, index) {
        final item = _pending[index];
        final isError = item.status == 'error';
        return ListTile(
          leading: Icon(
            Icons.cloud_off,
            color: isError ? Colors.red : Colors.grey,
            semanticLabel: 'No sincronizada',
          ),
          title: Text(item.originalName),
          subtitle: Text(
            '${item.status}${item.lastError == null ? '' : ' · ${item.lastError}'}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: isError ? const Icon(Icons.error_outline, color: Colors.red) : Text('${item.nextChunk}'),
        );
      },
    );
  }

  Widget _buildSynced() {
    if (_synced.isEmpty) {
      return const Center(child: Text('Aún no hay fotos sincronizadas con el PC'));
    }
    return ListView.builder(
      itemCount: _synced.length,
      itemBuilder: (context, index) {
        final item = _synced[index];
        final name = (item['original_name'] as String?)?.trim();
        final uri = item['local_uri'] as String? ?? '';
        final title = (name == null || name.isEmpty) ? uri.split('/').last : name;
        final syncedAt = item['synced_at'] as int?;
        final when = syncedAt == null ? '' : _formatDate(DateTime.fromMillisecondsSinceEpoch(syncedAt));
        return ListTile(
          leading: const Icon(
            Icons.cloud_outlined,
            color: Colors.green,
            semanticLabel: 'Sincronizada con el PC',
          ),
          title: Text(title),
          subtitle: Text(when.isEmpty ? 'Sincronizada con el PC' : 'Sincronizada con el PC · $when'),
        );
      },
    );
  }

  String _formatDate(DateTime dt) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${dt.year}-${two(dt.month)}-${two(dt.day)} ${two(dt.hour)}:${two(dt.minute)}';
  }
}

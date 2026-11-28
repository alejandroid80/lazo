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
  List<PendingUpload> _items = [];
  Set<String> _syncedUris = {};

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final items = await widget.queue.pending();
    final synced = await _openSyncedUris();
    if (!mounted) return;
    setState(() {
      _items = items;
      _syncedUris = synced;
    });
  }

  Future<Set<String>> _openSyncedUris() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final db = await LocalDb(dir.path).open();
      final uris = await SyncedStore(db).allUris();
      await db.close();
      return uris;
    } catch (_) {
      return {};
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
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
            onPressed: () async {
              final dir = await getApplicationDocumentsDirectory();
              final db = await LocalDb(dir.path).open();
              final store = SyncedStore(db);
              if (!context.mounted) {
                await db.close();
                return;
              }
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SyncedCleanupScreen(synced: store),
              ));
              await db.close();
              _reload();
            },
          ),
          IconButton(icon: const Icon(Icons.link), onPressed: widget.onPair),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () async {
          await widget.syncNow();
          _reload();
        },
        child: const Icon(Icons.sync),
      ),
      body: _items.isEmpty
          ? const Center(child: Text('Todo sincronizado'))
          : ListView.builder(
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                final synced = _syncedUris.contains(item.localUri);
                return ListTile(
                  leading: Icon(
                    synced ? Icons.cloud_done : Icons.cloud_off,
                    color: synced ? Colors.green : Colors.grey,
                    semanticLabel: synced ? 'Sincronizada' : 'No sincronizada',
                  ),
                  title: Text(item.originalName),
                  subtitle: Text('${item.status}${item.lastError == null ? '' : ' · ${item.lastError}'}'),
                  trailing: Text('${item.nextChunk}'),
                );
              },
            ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import '../data/upload_queue.dart';

class StatusScreen extends StatefulWidget {
  final UploadQueue queue;
  final Future<void> Function() syncNow;
  final VoidCallback onPair;
  const StatusScreen({super.key, required this.queue, required this.syncNow, required this.onPair});

  @override
  State<StatusScreen> createState() => _StatusScreenState();
}

class _StatusScreenState extends State<StatusScreen> {
  List<PendingUpload> _items = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final items = await widget.queue.pending();
    if (!mounted) return;
    setState(() => _items = items);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FotoSync'),
        actions: [IconButton(icon: const Icon(Icons.link), onPressed: widget.onPair)],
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
                return ListTile(
                  title: Text(item.originalName),
                  subtitle: Text('${item.status}${item.lastError == null ? '' : ' · ${item.lastError}'}'),
                  trailing: Text('${item.nextChunk}'),
                );
              },
            ),
    );
  }
}
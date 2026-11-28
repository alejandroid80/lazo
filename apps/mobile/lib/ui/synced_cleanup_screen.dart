import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';
import '../data/synced_store.dart';

class SyncedCleanupScreen extends StatefulWidget {
  final SyncedStore synced;
  const SyncedCleanupScreen({super.key, required this.synced});

  @override
  State<SyncedCleanupScreen> createState() => _SyncedCleanupScreenState();
}

class _SyncedCleanupScreenState extends State<SyncedCleanupScreen> {
  bool _loading = true;
  bool _deleting = false;
  List<Map<String, Object?>> _items = [];
  final Set<String> _selectedUris = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final items = await widget.synced.syncedItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      _selectedUris
        ..clear()
        ..addAll(items.map((e) => e['local_uri'] as String));
      _loading = false;
    });
  }

  Future<void> _deleteSelected() async {
    final selected = _items.where((e) => _selectedUris.contains(e['local_uri'] as String)).toList();
    if (selected.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Borrar fotos sincronizadas'),
        content: Text(
          'Se van a borrar ${selected.length} foto(s)/vídeo(s) ya sincronizadas del móvil. '
          'Esta acción no se puede deshacer en la app.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Borrar')),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _deleting = true);
    final ids = <String>[];
    for (final item in selected) {
      final assetId = item['asset_id'] as String?;
      if (assetId != null && assetId.isNotEmpty) ids.add(assetId);
    }

    var deletedCount = 0;
    try {
      if (ids.isNotEmpty) {
        final deletedIds = await PhotoManager.editor.deleteWithIds(ids);
        final deletedSet = deletedIds.toSet();
        for (final item in selected) {
          final assetId = item['asset_id'] as String?;
          final localUri = item['local_uri'] as String;
          if (assetId != null && deletedSet.contains(assetId)) {
            await widget.synced.removeByLocalUri(localUri);
            deletedCount++;
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error al borrar: $e')));
      }
    }

    if (!mounted) return;
    setState(() => _deleting = false);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Borradas $deletedCount foto(s)/vídeo(s).')));
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Borrar sincronizadas')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(child: Text('No hay fotos marcadas como sincronizadas.'))
              : Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Text(
                        'Selecciona las fotos ya sincronizadas con el PC que quieres borrar del móvil. '
                        'Solo se borran las que Android permite eliminar.',
                      ),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _items.length,
                        itemBuilder: (context, index) {
                          final item = _items[index];
                          final uri = item['local_uri'] as String;
                          final name = (item['original_name'] as String?)?.trim();
                          final title = (name == null || name.isEmpty) ? uri.split('/').last : name;
                          final checked = _selectedUris.contains(uri);
                          return CheckboxListTile(
                            value: checked,
                            title: Text(title),
                            subtitle: Text(item['sha256'] as String),
                            onChanged: _deleting
                                ? null
                                : (v) => setState(() {
                                      if (v == true) {
                                        _selectedUris.add(uri);
                                      } else {
                                        _selectedUris.remove(uri);
                                      }
                                    }),
                          );
                        },
                      ),
                    ),
                    SafeArea(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            onPressed: _deleting || _selectedUris.isEmpty ? null : _deleteSelected,
                            icon: _deleting
                                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                                : const Icon(Icons.delete_outline),
                            label: Text(_deleting ? 'Borrando…' : 'Borrar seleccionadas (${_selectedUris.length})'),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

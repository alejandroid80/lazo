import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import '../media/folder_selection.dart';
import '../media/media_observer.dart';

class FoldersScreen extends StatefulWidget {
  final FolderSelectionStore store;
  const FoldersScreen({super.key, required this.store});

  @override
  State<FoldersScreen> createState() => _FoldersScreenState();
}

class _FoldersScreenState extends State<FoldersScreen> {
  bool _loading = true;
  List<AssetPathEntity> _albums = [];
  Map<String, Future<String?>> _duplicateAlbumPaths = {};
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final state = await PhotoManager.requestPermissionExtend();
    if (!state.isAuth && !state.hasAccess) {
      if (!mounted) return;
      setState(() {
        _albums = [];
        _selected = {};
        _loading = false;
      });
      return;
    }
    final albums = await loadMediaPaths();
    albums.sort((a, b) {
      final nameOrder = a.name.toLowerCase().compareTo(b.name.toLowerCase());
      return nameOrder != 0 ? nameOrder : a.id.compareTo(b.id);
    });
    final duplicateNames = <String, int>{};
    for (final album in albums) {
      final name = album.name.toLowerCase();
      duplicateNames.update(name, (count) => count + 1, ifAbsent: () => 1);
    }
    final duplicateAlbumPaths = <String, Future<String?>>{
      for (final album in albums)
        if (duplicateNames[album.name.toLowerCase()]! > 1)
          album.id: _loadAlbumRelativePath(album),
    };
    final saved = widget.store.load();
    final selected = saved == null
        ? albums
              .where(MediaObserver.isDefaultCameraAlbum)
              .map((a) => a.id)
              .toSet()
        : saved.toSet();
    if (!mounted) return;
    setState(() {
      _albums = albums;
      _duplicateAlbumPaths = duplicateAlbumPaths;
      _selected = selected;
      _loading = false;
    });
  }

  Future<String?> _loadAlbumRelativePath(AssetPathEntity album) =>
      album.relativePathAsync;

  Future<void> _save() async {
    final changed = await widget.store.save(_selected.toList());
    if (mounted) Navigator.of(context).pop(changed);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          _loading
              ? 'Carpetas a sincronizar'
              : 'Carpetas a sincronizar (${_selected.length})',
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.clear_all),
            tooltip: 'Deseleccionar todas',
            onPressed: _loading || _selected.isEmpty
                ? null
                : () => setState(_selected.clear),
          ),
          TextButton(
            onPressed: _loading ? null : _save,
            child: const Text('Guardar'),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _albums.isEmpty
          ? const Center(
              child: Text(
                'No se encontraron carpetas de medios o falta permiso.',
              ),
            )
          : Column(
              children: [
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Selecciona las carpetas del móvil que quieres sincronizar. Por defecto se marca la cámara/DCIM.',
                  ),
                ),
                Expanded(
                  child: ListView.builder(
                    itemCount: _albums.length,
                    itemBuilder: (context, index) {
                      final album = _albums[index];
                      final checked = _selected.contains(album.id);
                      final duplicatePath = _duplicateAlbumPaths[album.id];
                      return FutureBuilder<int>(
                        future: album.assetCountAsync,
                        builder: (context, snap) {
                          final count = snap.data;
                          final subtitle = [
                            if (album.isAll) 'Todas las fotos',
                            if (MediaObserver.isDefaultCameraAlbum(album))
                              'Cámara/DCIM',
                            if (count != null) '$count elementos',
                          ].join(' · ');
                          return CheckboxListTile(
                            key: ValueKey(album.id),
                            value: checked,
                            title: Text(album.name),
                            subtitle: duplicatePath == null
                                ? (subtitle.isEmpty ? null : Text(subtitle))
                                : Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (subtitle.isNotEmpty) Text(subtitle),
                                      FutureBuilder<String?>(
                                        future: duplicatePath,
                                        builder: (context, pathSnap) {
                                          if (pathSnap.hasError) {
                                            return const Text(
                                              'No se pudo cargar la ruta',
                                            );
                                          }
                                          final path = pathSnap.data
                                              ?.replaceFirst(
                                                RegExp(r'/+$'),
                                                '',
                                              );
                                          if (path == null || path.isEmpty) {
                                            return const SizedBox.shrink();
                                          }
                                          return Text(path);
                                        },
                                      ),
                                    ],
                                  ),
                            onChanged: (v) {
                              setState(() {
                                if (v == true) {
                                  _selected.add(album.id);
                                } else {
                                  _selected.remove(album.id);
                                }
                              });
                            },
                          );
                        },
                      );
                    },
                  ),
                ),
              ],
            ),
    );
  }
}

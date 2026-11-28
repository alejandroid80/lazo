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
      setState(() { _albums = []; _selected = {}; _loading = false; });
      return;
    }
    final albums = await PhotoManager.getAssetPathList(type: RequestType.common);
    final saved = widget.store.load();
    final selected = saved == null
        ? albums.where(MediaObserver.isDefaultCameraAlbum).map((a) => a.id).toSet()
        : saved.toSet();
    if (!mounted) return;
    setState(() { _albums = albums; _selected = selected; _loading = false; });
  }

  Future<void> _save() async {
    await widget.store.save(_selected.toList());
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Carpetas a sincronizar'),
        actions: [
          TextButton(onPressed: _loading ? null : _save, child: const Text('Guardar')),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _albums.isEmpty
              ? const Center(child: Text('No se encontraron carpetas de medios o falta permiso.'))
              : Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Selecciona las carpetas del móvil que quieres sincronizar. Por defecto se marca la cámara/DCIM.'),
                    ),
                    Expanded(
                      child: ListView.builder(
                        itemCount: _albums.length,
                        itemBuilder: (context, index) {
                          final album = _albums[index];
                          final checked = _selected.contains(album.id);
                          return FutureBuilder<int>(
                            future: album.assetCountAsync,
                            builder: (context, snap) {
                              final count = snap.data;
                              final subtitle = [
                                if (album.isAll) 'Todas las fotos',
                                if (MediaObserver.isDefaultCameraAlbum(album)) 'Cámara/DCIM',
                                if (count != null) '$count elementos',
                              ].join(' · ');
                              return CheckboxListTile(
                                value: checked,
                                title: Text(album.name),
                                subtitle: subtitle.isEmpty ? null : Text(subtitle),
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

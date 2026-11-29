import 'dart:io';

import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:foto_sync_desktop/data/album_repository.dart';
import 'package:foto_sync_desktop/data/media_repository.dart';
import 'package:foto_sync_desktop/ui/thumbnail_cache.dart';

class AlbumScreen extends StatefulWidget {
  final AlbumRepository albums;
  final MediaRepository media;
  final ThumbnailCache cache;
  final int? albumId;
  final String? albumName;

  const AlbumScreen({
    super.key,
    required this.albums,
    required this.media,
    required this.cache,
    this.albumId,
    this.albumName,
  });

  @override
  State<AlbumScreen> createState() => _AlbumScreenState();
}

class _AlbumScreenState extends State<AlbumScreen> {
  String _query = '';
  late Future<List<Album>> _albumsFuture;
  late Future<List<MediaItem>> _mediaFuture;

  @override
  void initState() {
    super.initState();
    if (widget.albumId == null) {
      _albumsFuture = widget.albums.list();
    } else {
      _mediaFuture = widget.media.list(albumId: widget.albumId!);
    }
  }

  void _reload() {
    setState(() {
      if (widget.albumId == null) {
        _albumsFuture = widget.albums.list();
      } else {
        _mediaFuture = widget.media.list(albumId: widget.albumId!);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: widget.albumName != null
            ? Text(widget.albumName!)
            : const Text('Álbumes'),
      ),
      body: Column(
        children: [
          if (widget.albumId == null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Tus álbumes',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    decoration: const InputDecoration(
                      labelText: 'Buscar en álbumes',
                      hintText: 'Buscar fotos y vídeos',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) => setState(() => _query = value.trim()),
                  ),
                ],
              ),
            ),
            Expanded(
              child: FutureBuilder(
                future: _albumsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _loadError(
                      'No se pudieron cargar los álbumes.',
                      _reload,
                    );
                  }
                  final albums = (snapshot.data ?? [])
                      .where(
                        (album) => album.name.toLowerCase().contains(
                          _query.toLowerCase(),
                        ),
                      )
                      .toList();
                  if (albums.isEmpty) {
                    return Center(
                      child: Text(
                        _query.isEmpty
                            ? 'No hay álbumes'
                            : 'No hay álbumes que coincidan con la búsqueda',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
                    itemCount: albums.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final album = albums[index];
                      return Card(
                        child: ListTile(
                          leading: const Icon(Icons.photo_album_outlined),
                          title: Text(album.name),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => AlbumScreen(
                                  albums: widget.albums,
                                  media: widget.media,
                                  cache: widget.cache,
                                  albumId: album.id,
                                  albumName: album.name,
                                ),
                              ),
                            );
                            if (mounted) {
                              setState(() {
                                _albumsFuture = widget.albums.list();
                              });
                            }
                          },
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ] else ...[
            Expanded(
              child: FutureBuilder(
                future: _mediaFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (snapshot.hasError) {
                    return _loadError(
                      'No se pudieron cargar los elementos de este álbum.',
                      _reload,
                    );
                  }
                  final items = snapshot.data ?? [];
                  if (items.isEmpty) {
                    return Center(
                      child: Text(
                        'No hay medios en este álbum',
                        style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    );
                  }
                  return GridView.builder(
                    padding: const EdgeInsets.all(20),
                    gridDelegate:
                        const SliverGridDelegateWithMaxCrossAxisExtent(
                          maxCrossAxisExtent: 220,
                          mainAxisSpacing: 14,
                          crossAxisSpacing: 14,
                        ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return FutureBuilder<File>(
                        future: widget.cache.get(
                          item,
                          widget.media.absolutePath(item),
                        ),
                        builder: (context, thumbSnapshot) {
                          final thumb = thumbSnapshot.data;
                          return Card(
                            clipBehavior: Clip.antiAlias,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: SizedBox.expand(
                                    child: thumb == null
                                        ? Center(
                                            child: Icon(
                                              Icons.image_outlined,
                                              size: 36,
                                              color: Theme.of(context)
                                                  .colorScheme
                                                  .onSurfaceVariant,
                                            ),
                                          )
                                        : Image.file(thumb, fit: BoxFit.cover),
                                  ),
                                ),
                                Padding(
                                  padding: const EdgeInsets.all(10),
                                  child: Text(
                                    item.originalName,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ],
      ),
      floatingActionButton: widget.albumId != null
          ? FloatingActionButton(
              onPressed: () => _showRenameDialog(context),
              tooltip: 'Renombrar',
              child: const Icon(Icons.edit),
            )
          : null,
    );
  }

  Widget _loadError(String message, VoidCallback onRetry) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            message,
            style: Theme.of(context).textTheme.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 12),
          FilledButton.tonal(
            onPressed: onRetry,
            child: const Text('Reintentar'),
          ),
        ],
      ),
    );
  }

  void _showRenameDialog(BuildContext context) {
    final nameController = TextEditingController(text: widget.albumName ?? '');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Renombrar álbum'),
        content: TextField(controller: nameController),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () {
              widget.albums.rename(widget.albumId!, nameController.text);
              Navigator.of(context).pop();
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }
}

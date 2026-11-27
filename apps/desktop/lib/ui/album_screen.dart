import 'dart:io';
import 'package:flutter/material.dart';
import 'package:foto_sync_desktop/data/album_repository.dart';
import 'package:foto_sync_desktop/data/media_repository.dart';
import 'package:foto_sync_desktop/ui/thumbnail_cache.dart';

class AlbumScreen extends StatelessWidget {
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
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: albumName != null
            ? Text(albumName!)
            : const Text('Álbumes'),
      ),
      body: Column(
        children: [
          if (albumId == null) ...[
            Padding(
              padding: const EdgeInsets.all(8.0),
              child: TextField(
                decoration: const InputDecoration(
                  labelText: 'Buscar en álbumes',
                  hintText: 'Buscar fotos y vídeos',
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: FutureBuilder(
                future: albums.list(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final albumList = snapshot.data ?? [];
                  if (albumList.isEmpty) {
                    return const Center(child: Text('No hay álbumes'));
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.all(8.0),
                    itemCount: albumList.length,
                    itemBuilder: (context, index) {
                      final album = albumList[index];
                      return ListTile(
                        title: Text(album.name),
                        onTap: () {
                          // Navigate to album details
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ] else ...[
            Expanded(
              child: FutureBuilder(
                future: media.list(albumId: albumId!),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final items = snapshot.data ?? [];
                  if (items.isEmpty) {
                    return const Center(child: Text('No hay medios en este álbum'));
                  }
                  return GridView.builder(
                    padding: const EdgeInsets.all(8.0),
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 3,
                      childAspectRatio: 1 / 1,
                    ),
                    itemCount: items.length,
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return FutureBuilder<File>(
                        future: cache.get(item, media.absolutePath(item)),
                        builder: (context, thumbSnapshot) {
                          if (thumbSnapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }
                          final thumb = thumbSnapshot.data;
                          return Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (thumb != null)
                                Image.file(
                                  thumb,
                                  width: 80,
                                  height: 80,
                                  fit: BoxFit.cover,
                                )
                              else
                                const Icon(Icons.image, size: 80),
                              const SizedBox(height: 4),
                              Text(
                                item.originalName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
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
      floatingActionButton: albumId != null
          ? FloatingActionButton(
              onPressed: () => _showRenameDialog(context),
              tooltip: 'Renombrar',
              child: const Icon(Icons.edit),
            )
          : null,
    );
  }

  void _showRenameDialog(BuildContext context) {
    final nameController = TextEditingController(text: albumName ?? '');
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
              albums.rename(albumId!, nameController.text);
              Navigator.of(context).pop();
            },
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }
}
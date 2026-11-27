import 'dart:io';
import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import '../data/album_repository.dart';
import '../data/media_repository.dart';
import 'album_screen.dart';
import 'pairing_dialog.dart';
import 'thumbnail_cache.dart';

class GalleryScreen extends StatefulWidget {
  final MediaRepository media;
  final AlbumRepository albums;
  final ThumbnailCache cache;
  final PairingInfo? pairing;
  const GalleryScreen({
    super.key,
    required this.media,
    required this.albums,
    required this.cache,
    this.pairing,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  String _query = '';
  bool _onlyFavorites = false;
  int? _albumId;
  List<MediaItem> _items = [];
  List<Album> _albums = [];

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final items = await widget.media.list(query: _query.isEmpty ? null : _query, favorite: _onlyFavorites ? true : null, albumId: _albumId);
    final albums = await widget.albums.list();
    if (!mounted) return;
    setState(() {
      _items = items;
      _albums = albums;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('FotoSync'),
        actions: [
          IconButton(
            icon: Icon(_onlyFavorites ? Icons.star : Icons.star_border),
            onPressed: () {
              setState(() => _onlyFavorites = !_onlyFavorites);
              _reload();
            },
          ),
          IconButton(
            icon: const Icon(Icons.album),
            onPressed: () async {
              await Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => AlbumScreen(albums: widget.albums, media: widget.media, cache: widget.cache),
              ));
              _reload();
            },
          ),
          if (widget.pairing != null)
            IconButton(
              icon: const Icon(Icons.qr_code),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PairingDialog(info: widget.pairing!),
              )),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              decoration: const InputDecoration(
                labelText: 'Buscar por nombre',
                prefixIcon: Icon(Icons.search),
                border: OutlineInputBorder(),
              ),
              onChanged: (value) {
                _query = value;
                _reload();
              },
            ),
          ),
          if (_albums.isNotEmpty)
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _albums.length + 1,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return FilterChip(
                      label: const Text('Todas'),
                      selected: _albumId == null,
                      onSelected: (_) {
                        setState(() => _albumId = null);
                        _reload();
                      },
                    );
                  }
                  final album = _albums[index - 1];
                  return FilterChip(
                    label: Text(album.name),
                    selected: _albumId == album.id,
                    onSelected: (_) {
                      setState(() => _albumId = album.id);
                      _reload();
                    },
                  );
                },
              ),
            ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(12),
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 200,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
              ),
              itemCount: _items.length,
              itemBuilder: (context, index) {
                final item = _items[index];
                return FutureBuilder<File>(
                  future: widget.cache.get(item, widget.media.absolutePath(item)),
                  builder: (context, snapshot) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: snapshot.hasData
                              ? Image.file(snapshot.data!, fit: BoxFit.cover, width: double.infinity)
                              : const Center(child: CircularProgressIndicator()),
                        ),
                        Row(
                          children: [
                            Expanded(child: Text(item.originalName, overflow: TextOverflow.ellipsis)),
                            IconButton(
                              icon: Icon(item.favorite ? Icons.star : Icons.star_border),
                              onPressed: () async {
                                await widget.media.setFavorite(item.id!, !item.favorite);
                                _reload();
                              },
                            ),
                          ],
                        ),
                      ],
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
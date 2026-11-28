import 'dart:io';
import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import '../data/album_repository.dart';
import '../data/media_repository.dart';
import 'album_screen.dart';
import 'pairing_dialog.dart';
import 'settings_screen.dart';
import 'thumbnail_cache.dart';

class GalleryScreen extends StatefulWidget {
  final MediaRepository media;
  final AlbumRepository albums;
  final ThumbnailCache cache;
  final PairingInfo? pairing;
  final String? libraryPath;
  final Future<void> Function(String newPath)? onChangeLibrary;
  const GalleryScreen({
    super.key,
    required this.media,
    required this.albums,
    required this.cache,
    this.pairing,
    this.libraryPath,
    this.onChangeLibrary,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  String _query = '';
  bool _onlyFavorites = false;
  int? _albumId;
  bool _loading = true;
  List<MediaItem> _items = [];
  List<Album> _albums = [];
  final _searchController = TextEditingController();

  bool get _filtered => _query.isNotEmpty || _onlyFavorites || _albumId != null;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final items = await widget.media.list(query: _query.isEmpty ? null : _query, favorite: _onlyFavorites ? true : null, albumId: _albumId);
    final albums = await widget.albums.list();
    if (!mounted) return;
    setState(() {
      _items = items;
      _albums = albums;
      _loading = false;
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
              tooltip: 'Emparejar móvil',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PairingDialog(info: widget.pairing!),
              )),
            ),
          if (widget.libraryPath != null && widget.onChangeLibrary != null)
            IconButton(
              icon: const Icon(Icons.settings),
              tooltip: 'Ajustes',
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SettingsScreen(
                  currentPath: widget.libraryPath!,
                  onSave: widget.onChangeLibrary!,
                ),
              )),
            ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                labelText: 'Buscar por nombre',
                prefixIcon: const Icon(Icons.search),
                border: const OutlineInputBorder(),
                helperText: widget.libraryPath == null ? null : 'Biblioteca: ${widget.libraryPath}',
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
                separatorBuilder: (_, _) => const SizedBox(width: 8),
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
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _items.isEmpty
                    ? _buildEmptyState()
                    : GridView.builder(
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
                                        ? ClipRRect(
                                            borderRadius: BorderRadius.circular(8),
                                            child: Image.file(
                                              snapshot.data!,
                                              fit: BoxFit.cover,
                                              width: double.infinity,
                                              height: double.infinity,
                                              errorBuilder: (_, __, ___) => Container(
                                                color: Colors.grey.shade300,
                                                alignment: Alignment.center,
                                                child: const Icon(Icons.broken_image_outlined),
                                              ),
                                            ),
                                          )
                                        : snapshot.hasError
                                            ? Container(
                                                color: Colors.grey.shade300,
                                                alignment: Alignment.center,
                                                child: const Icon(Icons.broken_image_outlined),
                                              )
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

  Widget _buildEmptyState() {
    if (_filtered) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('No hay fotos que coincidan con este filtro'),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () {
                setState(() {
                  _query = '';
                  _onlyFavorites = false;
                  _albumId = null;
                  _searchController.clear();
                });
                _reload();
              },
              child: const Text('Quitar filtros'),
            ),
          ],
        ),
      );
    }

    final canPair = widget.pairing != null;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.photo_library_outlined, size: 72, color: Colors.grey.shade400),
            const SizedBox(height: 16),
            const Text('Tu biblioteca está vacía', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            const Text(
              'Empareja el móvil para que suba sus fotos y vídeos por WiFi. '
              'Se guardarán aquí, organizadas por fecha.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (canPair)
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => PairingDialog(info: widget.pairing!),
                )),
                icon: const Icon(Icons.qr_code),
                label: const Text('Emparejar móvil'),
              )
            else
              const Text('No se pudo detectar la IP de la red local.', textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
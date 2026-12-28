import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lazo_core/lazo_core.dart';

import '../data/album_repository.dart';
import '../data/media_repository.dart';
import '../updates/desktop_updater.dart';
import 'album_screen.dart';
import 'pairing_dialog.dart';
import 'settings_screen.dart';
import 'system_open.dart';
import 'thumbnail_cache.dart';
import 'video_player_view.dart';

enum _NavSection { all, favorites, album, yearMonth }

class GalleryScreen extends StatefulWidget {
  final MediaRepository media;
  final AlbumRepository albums;
  final ThumbnailCache cache;
  final PairingInfo? pairing;
  final String? libraryPath;
  final Future<void> Function(String newPath)? onChangeLibrary;
  final VideoPlaybackEngine Function()? videoPlaybackFactory;
  final DesktopUpdater? updater;
  const GalleryScreen({
    super.key,
    required this.media,
    required this.albums,
    required this.cache,
    this.pairing,
    this.libraryPath,
    this.onChangeLibrary,
    this.videoPlaybackFactory,
    this.updater,
  });

  @override
  State<GalleryScreen> createState() => _GalleryScreenState();
}

class _GalleryScreenState extends State<GalleryScreen> {
  String _query = '';
  String _orderBy = 'taken_desc';
  _NavSection _section = _NavSection.all;
  int? _albumId;
  String? _yearMonth;
  bool _loading = true;
  bool _refreshing = false;
  bool _selectionMode = false;
  final Set<int> _selectedIds = {};
  List<MediaItem> _items = [];
  List<Album> _albums = [];
  List<String> _yearMonths = [];
  final _searchController = TextEditingController();

  bool get _filtered => _query.isNotEmpty || _section != _NavSection.all;

  @override
  void initState() {
    super.initState();
    _reload();
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdates());
  }

  Future<void> _checkUpdates() async {
    final updater = widget.updater;
    if (updater == null) return;
    UpdateCheckResult? result;
    try {
      result = await updater.check();
    } catch (_) {
      return;
    }
    if (!mounted || result == null || !result.isNewer) return;
    final messenger = ScaffoldMessenger.of(context);
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            'Nueva versión de Lazo disponible: ${result.release.version}',
          ),
          duration: const Duration(seconds: 12),
          action: SnackBarAction(label: 'Ver', onPressed: _openSettings),
        ),
      );
  }

  Future<void> _openSettings() async {
    final path = widget.libraryPath;
    final onSave = widget.onChangeLibrary;
    if (path == null || onSave == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SettingsScreen(
          currentPath: path,
          onSave: onSave,
          updater: widget.updater,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    final items = await widget.media.list(
      query: _query.isEmpty ? null : _query,
      favorite: _section == _NavSection.favorites ? true : null,
      albumId: _section == _NavSection.album ? _albumId : null,
      yearMonth: _section == _NavSection.yearMonth ? _yearMonth : null,
      orderBy: _orderBy,
    );
    final albums = await widget.albums.list();
    final yms = await widget.media.listYearMonths();
    if (!mounted) return;
    final visibleIds = items.map((e) => e.id).whereType<int>().toSet();
    setState(() {
      _items = items;
      _albums = albums;
      _yearMonths = yms;
      _loading = false;
      _selectedIds.removeWhere((id) => !visibleIds.contains(id));
      if (_selectedIds.isEmpty) _selectionMode = false;
    });
  }

  /// Vuelve a leer la biblioteca para mostrar lo recién sincronizado, sin
  /// perder la sección, la búsqueda ni el orden actuales.
  Future<void> _refresh() async {
    if (_refreshing) return;
    setState(() => _refreshing = true);
    String message;
    try {
      await _reload();
      message = 'Vista actualizada.';
    } catch (_) {
      message = 'No se pudo actualizar la vista.';
    }
    if (!mounted) return;
    setState(() => _refreshing = false);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), duration: const Duration(seconds: 2)),
      );
  }

  void _selectAll() {
    setState(() {
      _section = _NavSection.all;
      _albumId = null;
      _yearMonth = null;
    });
    _reload();
  }

  void _selectFavorites() {
    setState(() {
      _section = _NavSection.favorites;
      _albumId = null;
      _yearMonth = null;
    });
    _reload();
  }

  void _selectAlbum(int id) {
    setState(() {
      _section = _NavSection.album;
      _albumId = id;
      _yearMonth = null;
    });
    _reload();
  }

  void _selectYearMonth(String ym) {
    setState(() {
      _section = _NavSection.yearMonth;
      _yearMonth = ym;
      _albumId = null;
    });
    _reload();
  }

  void _toggleSelection(MediaItem item) {
    final id = item.id;
    if (id == null) return;
    setState(() {
      if (_selectedIds.contains(id)) {
        _selectedIds.remove(id);
        if (_selectedIds.isEmpty) _selectionMode = false;
      } else {
        _selectedIds.add(id);
        _selectionMode = true;
      }
    });
  }

  void _clearSelection() {
    setState(() {
      _selectionMode = false;
      _selectedIds.clear();
    });
  }

  Future<void> _deleteSelected() async {
    final selected = _items
        .where((i) => i.id != null && _selectedIds.contains(i.id))
        .toList();
    if (selected.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Eliminar fotos'),
        content: Text(
          '¿Eliminar ${selected.length} foto(s) de la biblioteca? Esta acción borra los archivos.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    for (final item in selected) {
      await widget.media.deleteMedia(item);
    }
    _clearSelection();
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: _selectionMode
            ? IconButton(
                icon: const Icon(Icons.close),
                onPressed: _clearSelection,
                tooltip: 'Cancelar selección',
              )
            : null,
        title: _selectionMode
            ? Text('${_selectedIds.length} seleccionada(s)')
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset(
                    'packages/lazo_core/assets/lazo-icon.png',
                    height: 42,
                    fit: BoxFit.contain,
                    semanticLabel: 'Lazo',
                  ),
                  const SizedBox(width: 12),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lazo',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        'Biblioteca local',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
        actions: _selectionMode
            ? [
                IconButton(
                  icon: const Icon(Icons.select_all),
                  tooltip: 'Seleccionar todo',
                  onPressed: () => setState(
                    () => _selectedIds.addAll(
                      _items.map((e) => e.id).whereType<int>(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Eliminar seleccionadas',
                  onPressed: _deleteSelected,
                ),
              ]
            : [
                Tooltip(
                  message: 'Cargar las fotos recién sincronizadas',
                  child: TextButton.icon(
                    onPressed: _refreshing ? null : _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Actualizar'),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.album),
                  tooltip: 'Gestionar álbumes',
                  onPressed: () async {
                    await Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => AlbumScreen(
                          albums: widget.albums,
                          media: widget.media,
                          cache: widget.cache,
                        ),
                      ),
                    );
                    _reload();
                  },
                ),
                if (widget.pairing != null)
                  IconButton(
                    icon: const Icon(Icons.qr_code),
                    tooltip: 'Emparejar móvil',
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => PairingDialog(info: widget.pairing!),
                      ),
                    ),
                  ),
                if (widget.libraryPath != null &&
                    widget.onChangeLibrary != null)
                  IconButton(
                    icon: const Icon(Icons.settings),
                    tooltip: 'Ajustes',
                    onPressed: _openSettings,
                  ),
              ],
      ),
      body: Row(
        children: [
          SizedBox(width: 260, child: _buildSidebar(context)),
          const VerticalDivider(width: 1),
          Expanded(child: _buildMain(context)),
        ],
      ),
    );
  }

  Widget _buildSidebar(BuildContext context) {
    final yearGroups = <String, List<String>>{};
    for (final ym in _yearMonths) {
      final year = ym.split('-').first;
      yearGroups.putIfAbsent(year, () => []).add(ym);
    }
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      child: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'Biblioteca',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          _navTile(
            Icons.photo_library_outlined,
            'Todas las fotos',
            _section == _NavSection.all,
            _selectAll,
          ),
          _navTile(
            Icons.star_outline,
            'Favoritas',
            _section == _NavSection.favorites,
            _selectFavorites,
          ),
          const Divider(),
          ExpansionTile(
            leading: const Icon(Icons.collections_bookmark_outlined),
            title: const Text('Álbumes'),
            initiallyExpanded: true,
            children: _albums.isEmpty
                ? [
                    ListTile(
                      dense: true,
                      title: Text(
                        'Sin álbumes',
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ]
                : _albums
                      .map(
                        (a) => _navTile(
                          Icons.photo_album_outlined,
                          a.name,
                          _section == _NavSection.album && _albumId == a.id,
                          () => _selectAlbum(a.id!),
                          indent: 16,
                        ),
                      )
                      .toList(),
          ),
          ExpansionTile(
            leading: const Icon(Icons.calendar_month_outlined),
            title: const Text('Por fecha'),
            initiallyExpanded: false,
            children: yearGroups.entries.map((e) {
              return ExpansionTile(
                tilePadding: const EdgeInsets.only(left: 32, right: 16),
                title: Text(e.key),
                children: e.value.map((ym) {
                  final parts = ym.split('-');
                  final label = parts.length == 2
                      ? '${parts[1]}/${parts[0]}'
                      : ym;
                  return _navTile(
                    Icons.date_range_outlined,
                    label,
                    _section == _NavSection.yearMonth && _yearMonth == ym,
                    () => _selectYearMonth(ym),
                    indent: 32,
                  );
                }).toList(),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _navTile(
    IconData icon,
    String label,
    bool selected,
    VoidCallback onTap, {
    double indent = 0,
  }) {
    return ListTile(
      dense: true,
      contentPadding: EdgeInsets.only(left: 16 + indent, right: 16),
      leading: Icon(icon, size: 20),
      title: Text(label, overflow: TextOverflow.ellipsis),
      selected: selected,
      onTap: onTap,
    );
  }

  Widget _buildMain(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _sectionTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Text(
                    '${_items.length} ${_items.length == 1 ? 'elemento' : 'elementos'}',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              if (widget.libraryPath != null) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    Icon(
                      Icons.folder_outlined,
                      size: 16,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.libraryPath!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 16),
              LayoutBuilder(
                builder: (context, constraints) {
                  final search = TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      labelText: 'Buscar por nombre',
                      prefixIcon: Icon(Icons.search),
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      _query = value;
                      _reload();
                    },
                  );
                  Widget sortField(double width) {
                    return SizedBox(
                      width: width,
                      child: DropdownButtonFormField<String>(
                        initialValue: _orderBy,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Ordenar por',
                          prefixIcon: Icon(Icons.sort),
                          border: OutlineInputBorder(),
                        ),
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _orderBy = value);
                          _reload();
                        },
                        items: const [
                          DropdownMenuItem(
                            value: 'taken_desc',
                            child: Text('Fecha ↓'),
                          ),
                          DropdownMenuItem(
                            value: 'taken_asc',
                            child: Text('Fecha ↑'),
                          ),
                          DropdownMenuItem(
                            value: 'name_asc',
                            child: Text('Nombre A-Z'),
                          ),
                          DropdownMenuItem(
                            value: 'name_desc',
                            child: Text('Nombre Z-A'),
                          ),
                        ],
                      ),
                    );
                  }

                  if (constraints.maxWidth < 520) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        search,
                        const SizedBox(height: 8),
                        sortField(constraints.maxWidth),
                      ],
                    );
                  }
                  return Row(
                    children: [
                      Expanded(child: search),
                      const SizedBox(width: 12),
                      sortField(220),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _items.isEmpty
              ? _buildEmptyState()
              : GridView.builder(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 220,
                    mainAxisSpacing: 14,
                    crossAxisSpacing: 14,
                  ),
                  itemCount: _items.length,
                  itemBuilder: (context, index) => _buildTile(context, index),
                ),
        ),
      ],
    );
  }

  String get _sectionTitle {
    switch (_section) {
      case _NavSection.all:
        return 'Todas las fotos';
      case _NavSection.favorites:
        return 'Favoritas';
      case _NavSection.album:
        for (final album in _albums) {
          if (album.id == _albumId) return album.name;
        }
        return 'Álbum';
      case _NavSection.yearMonth:
        final parts = (_yearMonth ?? '').split('-');
        return parts.length == 2 ? '${parts[1]}/${parts[0]}' : 'Por fecha';
    }
  }

  Widget _buildTile(BuildContext context, int index) {
    final item = _items[index];
    final selected = item.id != null && _selectedIds.contains(item.id);
    return GestureDetector(
      onSecondaryTapDown: (details) =>
          _showContextMenu(context, item, details.globalPosition),
      onLongPress: () => _toggleSelection(item),
      onTap: () {
        if (_selectionMode) {
          _toggleSelection(item);
        } else {
          _openViewer(index);
        }
      },
      child: Stack(
        children: [
          Container(
            decoration: BoxDecoration(
              color: selected
                  ? Theme.of(context).colorScheme.surfaceContainerHighest
                  : Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outlineVariant,
                width: selected ? 2 : 1,
              ),
            ),
            padding: const EdgeInsets.all(6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: FutureBuilder<File>(
                    future: widget.cache.get(
                      item,
                      widget.media.absolutePath(item),
                    ),
                    builder: (context, snapshot) {
                      final image = snapshot.hasData
                          ? ClipRRect(
                              borderRadius: BorderRadius.circular(8),
                              child: Image.file(
                                snapshot.data!,
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                errorBuilder: (_, _, _) => Container(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .surfaceContainerHigh,
                                  alignment: Alignment.center,
                                  child: Icon(
                                    Icons.broken_image_outlined,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                                ),
                              ),
                            )
                          : snapshot.hasError
                          ? Container(
                              decoration: BoxDecoration(
                                color: Theme.of(context)
                                    .colorScheme
                                    .surfaceContainerHigh,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              alignment: Alignment.center,
                              child: Icon(
                                Icons.broken_image_outlined,
                                color: Theme.of(context)
                                    .colorScheme
                                    .onSurfaceVariant,
                              ),
                            )
                          : const Center(child: CircularProgressIndicator());
                      return Stack(
                        fit: StackFit.expand,
                        children: [
                          image,
                          if (_selectionMode)
                            Positioned(
                              top: 6,
                              left: 6,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: Theme.of(context).colorScheme.surface
                                      .withValues(alpha: 0.88),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Icon(
                                  selected
                                      ? Icons.check_circle
                                      : Icons.radio_button_unchecked,
                                  color: selected
                                      ? LazoPalette.success
                                      : Theme.of(context).colorScheme.onSurface,
                                ),
                              ),
                            ),
                          if (selected)
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(
                                  color: Theme.of(context).colorScheme.primary,
                                  width: 3,
                                ),
                                borderRadius: BorderRadius.circular(8),
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(left: 6),
                        child: Text(
                          item.originalName,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      icon: Icon(
                        item.favorite ? Icons.star : Icons.star_border,
                      ),
                      tooltip: item.favorite
                          ? 'Quitar de favoritos'
                          : 'Marcar favorito',
                      onPressed: () async {
                        await widget.media.setFavorite(
                          item.id!,
                          !item.favorite,
                        );
                        _reload();
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openViewer(int index) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _PhotoViewerScreen(
          items: List<MediaItem>.from(_items),
          initialIndex: index,
          media: widget.media,
          cache: widget.cache,
          videoPlaybackFactory: widget.videoPlaybackFactory,
        ),
      ),
    );
    _reload();
  }

  Future<void> _addToAlbumFlow(List<MediaItem> targets) async {
    final ids = targets.map((e) => e.id).whereType<int>().toList();
    if (ids.isEmpty) return;
    final albums = await widget.albums.list();
    if (!mounted) return;
    final choice = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Añadir a álbum'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(ctx, '__new__'),
            child: const ListTile(
              leading: Icon(Icons.create_new_folder_outlined),
              title: Text('Álbum nuevo…'),
            ),
          ),
          if (albums.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8),
              child: Text('No hay álbumes existentes'),
            )
          else
            ...albums.map(
              (a) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, 'album:${a.id}'),
                child: ListTile(
                  leading: const Icon(Icons.photo_album_outlined),
                  title: Text(a.name),
                ),
              ),
            ),
        ],
      ),
    );
    if (choice == null) return;

    int? albumId;
    if (choice == '__new__') {
      final controller = TextEditingController();
      if (!context.mounted) return;
      final name = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Nuevo álbum'),
          content: TextField(
            controller: controller,
            autofocus: true,
            decoration: const InputDecoration(labelText: 'Nombre'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, controller.text.trim()),
              child: const Text('Crear'),
            ),
          ],
        ),
      );
      if (name == null || name.isEmpty) return;
      albumId = await widget.albums.create(name);
    } else if (choice.startsWith('album:')) {
      albumId = int.tryParse(choice.substring('album:'.length));
    }
    if (albumId == null) return;
    for (final id in ids) {
      await widget.albums.addMedia(albumId, id);
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${ids.length} foto(s) añadida(s) al álbum.')),
      );
    }
    _reload();
  }

  Future<void> _showContextMenu(
    BuildContext context,
    MediaItem item,
    Offset position,
  ) async {
    final overlay = Overlay.of(context).context.findRenderObject() as RenderBox;
    final selected = await showMenu<String>(
      context: context,
      position: RelativeRect.fromRect(
        position & const Size(40, 40),
        Offset.zero & overlay.size,
      ),
      items: const [
        PopupMenuItem(value: 'open', child: Text('Abrir')),
        PopupMenuItem(value: 'add_album', child: Text('Añadir a álbum…')),
        PopupMenuItem(value: 'copy_path', child: Text('Copiar ruta')),
        PopupMenuItem(value: 'show_folder', child: Text('Mostrar en carpeta')),
        PopupMenuDivider(),
        PopupMenuItem(value: 'delete', child: Text('Eliminar')),
      ],
    );
    if (selected == null) return;
    final path = widget.media.absolutePath(item);
    final targets =
        (_selectionMode && item.id != null && _selectedIds.contains(item.id))
        ? _items
              .where((i) => i.id != null && _selectedIds.contains(i.id))
              .toList()
        : <MediaItem>[item];
    switch (selected) {
      case 'open':
        if (item.mime.startsWith('video/')) {
          final index = _items.indexWhere(
            (candidate) => candidate.sha256 == item.sha256,
          );
          if (index >= 0) {
            await _openViewer(index);
            break;
          }
        }
        final ok = await SystemOpen.open(path);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo abrir el archivo.')),
          );
        }
        break;
      case 'add_album':
        await _addToAlbumFlow(targets);
        break;
      case 'copy_path':
        await Clipboard.setData(ClipboardData(text: path));
        if (context.mounted)
          ScaffoldMessenger.of(context)
              .showSnackBar(const SnackBar(content: Text('Ruta copiada.')));
        break;
      case 'show_folder':
        final ok = await SystemOpen.open(File(path).parent.path);
        if (!ok && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('No se pudo abrir la carpeta.')),
          );
        }
        break;
      case 'delete':
        if (!context.mounted) return;
        final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Eliminar foto(s)'),
            content: Text(
              '¿Eliminar ${targets.length} foto(s) de la biblioteca? Esta acción borra los archivos.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Eliminar'),
              ),
            ],
          ),
        );
        if (ok == true) {
          for (final t in targets) {
            await widget.media.deleteMedia(t);
          }
          _clearSelection();
          _reload();
        }
        break;
    }
  }

  Widget _buildEmptyState() {
    if (_filtered) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 56,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 12),
            const Text('No hay fotos que coincidan con este filtro'),
            const SizedBox(height: 16),
            FilledButton.tonal(
              onPressed: () {
                _searchController.clear();
                _query = '';
                _selectAll();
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
            Icon(
              Icons.photo_library_outlined,
              size: 72,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            const Text(
              'Tu biblioteca está vacía',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Empareja el móvil para que suba sus fotos y vídeos por WiFi. Se guardarán aquí, organizadas por fecha.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (canPair)
              FilledButton.icon(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => PairingDialog(info: widget.pairing!),
                  ),
                ),
                icon: const Icon(Icons.qr_code),
                label: const Text('Emparejar móvil'),
              )
            else
              const Text(
                'No se pudo detectar la IP de la red local.',
                textAlign: TextAlign.center,
              ),
          ],
        ),
      ),
    );
  }
}

class _PhotoViewerScreen extends StatefulWidget {
  final List<MediaItem> items;
  final int initialIndex;
  final MediaRepository media;
  final ThumbnailCache cache;
  final VideoPlaybackEngine Function()? videoPlaybackFactory;
  const _PhotoViewerScreen({
    required this.items,
    required this.initialIndex,
    required this.media,
    required this.cache,
    this.videoPlaybackFactory,
  });

  @override
  State<_PhotoViewerScreen> createState() => _PhotoViewerScreenState();
}

class _PhotoViewerScreenState extends State<_PhotoViewerScreen> {
  late int _index;
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, widget.items.length - 1);
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  void _prev() {
    if (_index > 0) setState(() => _index--);
  }

  void _next() {
    if (_index < widget.items.length - 1) setState(() => _index++);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.items[_index];
    final path = widget.media.absolutePath(item);
    return Scaffold(
      backgroundColor: LazoPalette.backgroundDarkest,
      appBar: AppBar(
        backgroundColor: LazoPalette.backgroundDarkest,
        foregroundColor: LazoPalette.foreground,
        title: Text(
          '${item.originalName}  (${_index + 1}/${widget.items.length})',
        ),
      ),
      body: KeyboardListener(
        focusNode: _focusNode,
        autofocus: true,
        onKeyEvent: (event) {
          if (event is! KeyDownEvent) return;
          if (event.logicalKey == LogicalKeyboardKey.arrowLeft) _prev();
          if (event.logicalKey == LogicalKeyboardKey.arrowRight) _next();
          if (event.logicalKey == LogicalKeyboardKey.escape)
            Navigator.of(context).pop();
        },
        child: Stack(
          children: [
            Positioned.fill(
              child: item.mime.startsWith('video/')
                  ? VideoPlayerView(
                      key: ValueKey(item.sha256),
                      path: path,
                      engineFactory: widget.videoPlaybackFactory,
                    )
                  : InteractiveViewer(
                      minScale: 1,
                      maxScale: 5,
                      child: Image.file(
                        File(path),
                        fit: BoxFit.contain,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(
                            Icons.broken_image_outlined,
                            color: Theme.of(context).colorScheme.error,
                            size: 64,
                          ),
                        ),
                      ),
                    ),
            ),
            if (_index > 0)
              Positioned(
                left: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: IconButton.filledTonal(
                    onPressed: _prev,
                    icon: const Icon(Icons.chevron_left, size: 32),
                  ),
                ),
              ),
            if (_index < widget.items.length - 1)
              Positioned(
                right: 16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: IconButton.filledTonal(
                    onPressed: _next,
                    icon: const Icon(Icons.chevron_right, size: 32),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

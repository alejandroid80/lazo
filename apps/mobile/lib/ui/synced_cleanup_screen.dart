import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lazo_core/lazo_core.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/synced_store.dart';
import '../sync/cleanup_verifier.dart';
import 'drag_select_area.dart';
import 'lazo_feedback.dart';
import 'media_thumbnail.dart';

class SyncedCleanupScreen extends StatefulWidget {
  final SyncedStore synced;
  final SharedPreferences? prefs;

  /// Sin él (móvil sin emparejar) no se permite borrar nada.
  final CleanupVerifier? verifier;
  const SyncedCleanupScreen({
    super.key,
    required this.synced,
    this.prefs,
    this.verifier,
  });

  @override
  State<SyncedCleanupScreen> createState() => _SyncedCleanupScreenState();
}

class _SyncedCleanupScreenState extends State<SyncedCleanupScreen> {
  static const _viewModeKey = 'cleanupViewMode';

  bool _loading = true;
  bool _deleting = false;
  bool _gridView = false;
  List<Map<String, Object?>> _items = [];
  final Set<String> _selectedUris = {};
  final _scrollController = ScrollController();

  /// Arrastre en curso: elemento inicial, si marca o desmarca, y la selección
  /// que había antes, para que retroceder con el dedo deshaga lo abarcado.
  int _dragAnchor = 0;
  bool _dragSelects = true;
  Set<String> _beforeDrag = {};

  @override
  void initState() {
    super.initState();
    _gridView = widget.prefs?.getString(_viewModeKey) == 'grid';
    _load();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  String _uriAt(int index) => _items[index]['local_uri'] as String;

  void _startDrag(int index) {
    _dragAnchor = index;
    _dragSelects = !_selectedUris.contains(_uriAt(index));
    _beforeDrag = {..._selectedUris};
    _dragTo(index);
  }

  void _dragTo(int index) {
    final first = index < _dragAnchor ? index : _dragAnchor;
    final last = index < _dragAnchor ? _dragAnchor : index;
    final range = [for (var i = first; i <= last; i++) _uriAt(i)];
    setState(() {
      _selectedUris
        ..clear()
        ..addAll(_beforeDrag);
      _dragSelects
          ? _selectedUris.addAll(range)
          : _selectedUris.removeAll(range);
    });
  }

  void _toggleAll() {
    setState(() {
      if (_selectedUris.length == _items.length) {
        _selectedUris.clear();
      } else {
        _selectedUris.addAll(_items.map((e) => e['local_uri'] as String));
      }
    });
  }

  /// Nombre del archivo; nunca identificadores internos.
  String _titleOf(Map<String, Object?> item) {
    final name = (item['original_name'] as String?)?.trim();
    if (name != null && name.isNotEmpty) return name;
    final segments = Uri.parse(item['local_uri'] as String).pathSegments;
    return segments.isEmpty ? 'Sin nombre' : segments.last;
  }

  void _toggleView() {
    if (_deleting) return;
    setState(() => _gridView = !_gridView);
    unawaited(
      widget.prefs?.setString(_viewModeKey, _gridView ? 'grid' : 'list'),
    );
  }

  Future<void> _load() async {
    final items = await widget.synced.syncedItems();
    if (!mounted) return;
    setState(() {
      _items = items;
      _selectedUris.clear();
      _loading = false;
    });
  }

  Future<void> _deleteSelected() async {
    var selected = _items
        .where((e) => _selectedUris.contains(e['local_uri'] as String))
        .toList();
    if (selected.isEmpty) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => LazoAlertDialog(
        icon: Icons.delete_outline_rounded,
        accentColor: LazoPalette.errorText,
        title: '¿Borrar elementos sincronizados?',
        content: Text(
          'Se eliminará${selected.length == 1 ? '' : 'n'} '
          '${selected.length} ${selected.length == 1 ? 'elemento' : 'elementos'} '
          'del móvil. Esta acción no se puede deshacer.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: LazoPalette.errorContainer,
              foregroundColor: LazoPalette.errorText,
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Borrar'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    setState(() => _deleting = true);
    final verifier = widget.verifier;
    var kept = 0;
    try {
      if (verifier == null) throw StateError('móvil sin emparejar');
      final check = await verifier.verify(selected);
      selected = check.safe;
      kept = check.kept;
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      showLazoSnackBar(
        context,
        'No se ha borrado nada: no se pudo comprobar que el ordenador '
        'conserva los archivos. Abre Lazo en el ordenador e inténtalo de nuevo.',
        icon: Icons.error_outline_rounded,
        isError: true,
      );
      await _load();
      return;
    }
    final keptMessage = kept == 0
        ? ''
        : ' ${kept == 1 ? 'Se conserva 1 elemento que no está completo' : 'Se conservan $kept elementos que no están completos'} '
              'en el ordenador; vuelve a sincronizar.';

    final ids = <String>[];
    for (final item in selected) {
      final assetId = item['asset_id'] as String?;
      if (assetId != null && assetId.isNotEmpty) ids.add(assetId);
    }

    var deletedCount = 0;
    String? deletionError;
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
      deletionError = e.toString();
    }

    if (!mounted) return;
    setState(() => _deleting = false);
    if (deletionError != null) {
      showLazoSnackBar(
        context,
        'No se pudo completar el borrado: $deletionError',
        icon: Icons.error_outline_rounded,
        isError: true,
      );
    } else if (deletedCount == 0) {
      showLazoSnackBar(
        context,
        kept > 0 ? 'No se ha borrado nada.$keptMessage' : 'No se eliminó ningún elemento. Comprueba los permisos de Android.',
        icon: Icons.info_outline_rounded,
        isError: true,
      );
    } else {
      showLazoSnackBar(
        context,
        'Se han borrado $deletedCount elementos del móvil.$keptMessage',
        icon: Icons.delete_outline_rounded,
      );
    }
    await _load();
  }

  Widget _buildList() {
    return ListView.builder(
      controller: _scrollController,
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        final uri = item['local_uri'] as String;
        final title = _titleOf(item);
        final checked = _selectedUris.contains(uri);
        return DragSelectItem(
          index: index,
          child: CheckboxListTile(
            value: checked,
            secondary: SizedBox(
              width: 56,
              height: 56,
              child: MediaThumbnail(
                assetId: item['asset_id'] as String?,
                localUri: uri,
                size: 160,
                borderRadius: BorderRadius.circular(8),
                placeholderIconSize: 24,
              ),
            ),
            controlAffinity: ListTileControlAffinity.trailing,
            title: Text(title),
            onChanged: _deleting
                ? null
                : (v) => setState(() {
                    if (v == true) {
                      _selectedUris.add(uri);
                    } else {
                      _selectedUris.remove(uri);
                    }
                  }),
          ),
        );
      },
    );
  }

  Widget _buildGrid() {
    return GridView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 128,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        childAspectRatio: 0.78,
      ),
      itemCount: _items.length,
      itemBuilder: (context, index) {
        final item = _items[index];
        final uri = item['local_uri'] as String;
        final title = _titleOf(item);
        final checked = _selectedUris.contains(uri);
        return DragSelectItem(
          index: index,
          child: _CleanupGridTile(
            assetId: item['asset_id'] as String?,
            localUri: uri,
            title: title,
            selected: checked,
            enabled: !_deleting,
            onToggle: () => setState(() {
              if (checked) {
                _selectedUris.remove(uri);
              } else {
                _selectedUris.add(uri);
              }
            }),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Borrar sincronizadas'),
        actions: [
          if (_items.isNotEmpty)
            IconButton(
              tooltip: _selectedUris.length == _items.length
                  ? 'Quitar la selección'
                  : 'Seleccionar todas',
              icon: Icon(
                _selectedUris.length == _items.length
                    ? Icons.deselect
                    : Icons.select_all,
              ),
              onPressed: _deleting ? null : _toggleAll,
            ),
          IconButton(
            tooltip: _gridView ? 'Vista de lista' : 'Vista de cuadrícula',
            icon: Icon(
              _gridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
            ),
            onPressed: _deleting ? null : _toggleView,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
          ? const Center(
              child: Text('No hay fotos marcadas como sincronizadas.'),
            )
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Text(
                    'Selecciona las fotos ya sincronizadas con el PC que quieres borrar del móvil. '
                    'Mantén pulsada una y arrastra para seleccionar varias.',
                  ),
                ),
                Expanded(
                  child: DragSelectArea(
                    controller: _scrollController,
                    enabled: !_deleting,
                    onStart: _startDrag,
                    onUpdate: _dragTo,
                    child: _gridView ? _buildGrid() : _buildList(),
                  ),
                ),
                SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _deleting || _selectedUris.isEmpty
                            ? null
                            : _deleteSelected,
                        icon: _deleting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.delete_outline),
                        label: Text(
                          _deleting
                              ? 'Borrando…'
                              : 'Borrar seleccionadas (${_selectedUris.length})',
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

class _CleanupGridTile extends StatelessWidget {
  final String? assetId;
  final String localUri;
  final String title;
  final bool selected;
  final bool enabled;
  final VoidCallback onToggle;

  const _CleanupGridTile({
    required this.assetId,
    required this.localUri,
    required this.title,
    required this.selected,
    required this.enabled,
    required this.onToggle,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onToggle : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  MediaThumbnail(
                    assetId: assetId,
                    localUri: localUri,
                    size: 160,
                  ),
                  Positioned(
                    top: 4,
                    right: 4,
                    child: Container(
                      decoration: BoxDecoration(
                        color: colorScheme.surface.withValues(alpha: 0.88),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.all(2),
                      child: Icon(
                        selected
                            ? Icons.check_box
                            : Icons.check_box_outline_blank,
                        size: 18,
                        color: selected
                            ? LazoPalette.primary
                            : colorScheme.onSurfaceVariant,
                        semanticLabel: selected
                            ? 'Seleccionada'
                            : 'No seleccionada',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 6, 6),
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

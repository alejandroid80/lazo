import 'dart:io';

import 'package:flutter/material.dart';

import '../updates/desktop_updater.dart';
import 'update_section.dart';

class SettingsScreen extends StatefulWidget {
  final String currentPath;
  final Future<void> Function(String newPath) onSave;
  final DesktopUpdater? updater;
  const SettingsScreen({
    super.key,
    required this.currentPath,
    required this.onSave,
    this.updater,
  });

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _controller;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.currentPath);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _pickDirectory() async {
    final initial = Directory(_controller.text.trim());
    final chosen = await showDialog<String>(
      context: context,
      builder: (_) => _DirectoryPickerDialog(
        initial: initial.existsSync()
            ? initial
            : Directory(Platform.environment['HOME'] ?? '/'),
      ),
    );
    if (chosen != null) _controller.text = chosen;
  }

  Future<void> _save() async {
    final path = _controller.text.trim();
    if (path.isEmpty) {
      setState(() => _error = 'La ruta no puede estar vacía.');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.onSave(path);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted)
        setState(() {
          _saving = false;
          _error = '$e';
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ajustes',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Elige dónde se guardan las fotos y vídeos que llegan desde tu móvil.',
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 28),
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Theme.of(context).colorScheme.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.folder_special_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          const SizedBox(width: 12),
                          Text(
                            'Carpeta de respaldo',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Aquí se guardan las fotos y vídeos sincronizados, organizados por fecha. '
                        'Cambiar la carpeta reinicia la biblioteca activa; los archivos de la carpeta anterior no se borran.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 24),
                      LayoutBuilder(
                        builder: (context, constraints) {
                          final pathField = TextField(
                            controller: _controller,
                            decoration: InputDecoration(
                              labelText: 'Ruta de la carpeta',
                              border: const OutlineInputBorder(),
                              errorText: _error,
                            ),
                            onChanged: (_) {
                              if (_error != null) {
                                setState(() => _error = null);
                              }
                            },
                          );
                          final browseButton = OutlinedButton.icon(
                            onPressed: _saving ? null : _pickDirectory,
                            icon: const Icon(Icons.folder_open),
                            label: const Text('Examinar'),
                          );
                          if (constraints.maxWidth < 560) {
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                pathField,
                                const SizedBox(height: 12),
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: browseButton,
                                ),
                              ],
                            );
                          }
                          return Row(
                            children: [
                              Expanded(child: pathField),
                              const SizedBox(width: 12),
                              browseButton,
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 24),
                      Align(
                        alignment: Alignment.centerRight,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: _saving
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.save),
                          label: Text(_saving ? 'Guardando…' : 'Guardar'),
                        ),
                      ),
                    ],
                  ),
                ),
                if (widget.updater != null) ...[
                  const SizedBox(height: 24),
                  UpdateSection(updater: widget.updater!),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DirectoryPickerDialog extends StatefulWidget {
  final Directory initial;
  const _DirectoryPickerDialog({required this.initial});

  @override
  State<_DirectoryPickerDialog> createState() => _DirectoryPickerDialogState();
}

class _DirectoryPickerDialogState extends State<_DirectoryPickerDialog> {
  late Directory _current;
  late Future<List<Directory>> _dirs;

  @override
  void initState() {
    super.initState();
    _current = widget.initial;
    _dirs = _list(_current);
  }

  Future<List<Directory>> _list(Directory dir) async {
    try {
      final entries = await dir
          .list()
          .where((e) => e is Directory)
          .cast<Directory>()
          .toList();
      entries.sort(
        (a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()),
      );
      return entries
          .where(
            (d) => !d.path.split(Platform.pathSeparator).last.startsWith('.'),
          )
          .toList();
    } catch (_) {
      return [];
    }
  }

  void _go(Directory dir) {
    setState(() {
      _current = dir;
      _dirs = _list(dir);
    });
  }

  @override
  Widget build(BuildContext context) {
    final parent = _current.parent;
    return AlertDialog(
      title: const Text('Seleccionar carpeta'),
      content: SizedBox(
        width: 560,
        height: 420,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_current.path, style: Theme.of(context).textTheme.bodySmall),
            const SizedBox(height: 8),
            Expanded(
              child: FutureBuilder<List<Directory>>(
                future: _dirs,
                builder: (context, snap) {
                  final dirs = snap.data ?? const <Directory>[];
                  return ListView(
                    children: [
                      if (parent.path != _current.path)
                        ListTile(
                          leading: const Icon(Icons.arrow_upward),
                          title: const Text('..'),
                          onTap: () => _go(parent),
                        ),
                      for (final d in dirs)
                        ListTile(
                          leading: const Icon(Icons.folder),
                          title: Text(
                            d.path.split(Platform.pathSeparator).last,
                          ),
                          onTap: () => _go(d),
                        ),
                      if (snap.connectionState == ConnectionState.waiting)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (snap.connectionState != ConnectionState.waiting &&
                          dirs.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Text('Sin subcarpetas visibles.'),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, _current.path),
          child: const Text('Usar esta carpeta'),
        ),
      ],
    );
  }
}

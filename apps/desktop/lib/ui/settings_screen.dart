import 'dart:io';
import 'package:flutter/material.dart';

class SettingsScreen extends StatefulWidget {
  final String currentPath;
  final Future<void> Function(String newPath) onSave;
  const SettingsScreen({super.key, required this.currentPath, required this.onSave});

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
        initial: initial.existsSync() ? initial : Directory(Platform.environment['HOME'] ?? '/'),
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
    setState(() { _saving = true; _error = null; });
    try {
      await widget.onSave(path);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() { _saving = false; _error = '$e'; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Ajustes')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Carpeta de respaldo', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          const Text(
            'Aquí se guardan las fotos y vídeos sincronizados, organizados por fecha. '
            'Cambiar la carpeta reinicia la biblioteca activa; los archivos de la carpeta anterior no se borran.',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _controller,
                  decoration: InputDecoration(
                    labelText: 'Ruta de la carpeta',
                    border: const OutlineInputBorder(),
                    errorText: _error,
                  ),
                  onChanged: (_) { if (_error != null) setState(() => _error = null); },
                ),
              ),
              const SizedBox(width: 12),
              OutlinedButton.icon(
                onPressed: _saving ? null : _pickDirectory,
                icon: const Icon(Icons.folder_open),
                label: const Text('Examinar'),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.save),
              label: Text(_saving ? 'Guardando…' : 'Guardar'),
            ),
          ),
        ],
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
      final entries = await dir.list().where((e) => e is Directory).cast<Directory>().toList();
      entries.sort((a, b) => a.path.toLowerCase().compareTo(b.path.toLowerCase()));
      return entries.where((d) => !d.path.split(Platform.pathSeparator).last.startsWith('.')).toList();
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
                          title: Text(d.path.split(Platform.pathSeparator).last),
                          onTap: () => _go(d),
                        ),
                      if (snap.connectionState == ConnectionState.waiting)
                        const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (snap.connectionState != ConnectionState.waiting && dirs.isEmpty)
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
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancelar')),
        FilledButton(onPressed: () => Navigator.pop(context, _current.path), child: const Text('Usar esta carpeta')),
      ],
    );
  }
}

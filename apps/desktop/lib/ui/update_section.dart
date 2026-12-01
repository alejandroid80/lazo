import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';

import '../updates/desktop_updater.dart';
import 'system_open.dart';

/// Tarjeta de ajustes para comprobar e instalar nuevas versiones desde GitHub.
class UpdateSection extends StatefulWidget {
  final DesktopUpdater updater;

  const UpdateSection({super.key, required this.updater});

  @override
  State<UpdateSection> createState() => _UpdateSectionState();
}

class _UpdateSectionState extends State<UpdateSection> {
  String? _currentVersion;
  DateTime? _checkedAt;
  UpdateCheckResult? _result;
  String? _error;
  bool _checking = false;
  bool _downloading = false;
  bool _installing = false;
  int _received = 0;
  int _total = 0;
  double? _progress;

  @override
  void initState() {
    super.initState();
    _loadVersion();
    unawaited(_check());
  }

  Future<void> _loadVersion() async {
    try {
      final version = await widget.updater.currentVersion();
      if (mounted) setState(() => _currentVersion = version);
    } catch (_) {
      if (mounted) setState(() => _currentVersion = null);
    }
  }

  Future<void> _check() async {
    if (_checking || _downloading || _installing) return;
    setState(() {
      _checking = true;
      _error = null;
      _progress = null;
      _received = 0;
      _total = 0;
    });
    try {
      final result = await widget.updater.check();
      if (!mounted) return;
      setState(() {
        _result = result;
        _checkedAt = DateTime.now();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  Future<void> _install() async {
    final result = _result;
    if (result == null || result.asset == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Actualizar Lazo'),
        content: Text(
          'Se descargará Lazo ${result.release.version}. '
          'Al terminar, la aplicación se cerrará, se instalará la nueva '
          'versión y se volverá a abrir.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Actualizar'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() {
      _downloading = true;
      _error = null;
      _progress = null;
      _received = 0;
      _total = 0;
    });
    try {
      final file = await widget.updater.download(
        result,
        onProgress: (received, total) {
          if (!mounted) return;
          setState(() {
            _received = received;
            _total = total;
            _progress = total > 0 ? (received / total).clamp(0, 1) : null;
          });
        },
      );
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _installing = true;
      });
      final install = await widget.updater.install(file);
      if (!mounted) return;
      await _showApplyingDialog(install);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _downloading = false;
        _installing = false;
        _error = _messageFor(e);
      });
    }
  }

  Future<void> _showApplyingDialog(DesktopInstallResult install) async {
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        icon: const Icon(Icons.system_update_alt, size: 32),
        title: const Text('Actualización lista'),
        content: Text(install.message),
        actions: [
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              exit(0);
            },
            child: const Text('Cerrar ahora'),
          ),
        ],
      ),
    );
  }

  Future<void> _openRelease() async {
    final url = _result?.release.htmlUrl;
    if (url == null) return;
    final opened = await SystemOpen.open(url.toString());
    if (!opened && mounted) {
      setState(
        () =>
            _error = 'No se pudo abrir el navegador. Visita ${url.toString()}',
      );
    }
  }

  String _messageFor(Object error) {
    if (error is UpdateException) return error.message;
    return 'No se pudo completar la operación: $error';
  }

  String _formatDate(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)}';
  }

  String _formatTime(DateTime date) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.hour)}:${two(date.minute)}';
  }

  String get _progressLabel {
    if (_total <= 0) return 'Descargando…';
    final mb = (_received / (1024 * 1024)).toStringAsFixed(1);
    final totalMb = (_total / (1024 * 1024)).toStringAsFixed(1);
    final percent = ((_received / _total) * 100).clamp(0, 100).round();
    return 'Descargando… $mb de $totalMb MB ($percent %)';
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.system_update_alt, color: colorScheme.primary),
              const SizedBox(width: 12),
              Text(
                'Actualizaciones',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            'Comprueba la última versión publicada en GitHub y actualiza Lazo '
            'sin salir de la aplicación.',
            style: Theme.of(context).textTheme.bodyMedium
                ?.copyWith(color: colorScheme.onSurfaceVariant, height: 1.5),
          ),
          const SizedBox(height: 20),
          _buildStatus(context),
          if (_result != null) ...[
            const SizedBox(height: 12),
            _buildRelease(context, _result!),
          ] else if (!_checking && _error == null && _checkedAt != null) ...[
            const SizedBox(height: 12),
            Text(
              'El repositorio no tiene releases publicadas todavía.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(
              _error!,
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: colorScheme.error),
            ),
          ],
          if (_downloading) ...[
            const SizedBox(height: 16),
            LinearProgressIndicator(value: _progress),
            const SizedBox(height: 8),
            Text(
              _progressLabel,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
          if (_installing) ...[
            const SizedBox(height: 16),
            Row(
              children: [
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                const SizedBox(width: 12),
                Text(
                  'Preparando la instalación…',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          Wrap(
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _checking || _downloading || _installing
                    ? null
                    : _check,
                icon: _checking
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                label: Text(
                  _checking ? 'Comprobando…' : 'Buscar actualizaciones',
                ),
              ),
              if (_result?.isNewer == true && _result?.asset != null)
                FilledButton.icon(
                  onPressed: _checking || _downloading || _installing
                      ? null
                      : _install,
                  icon: const Icon(Icons.download),
                  label: const Text('Actualizar ahora'),
                ),
              if (_result != null)
                TextButton.icon(
                  onPressed: _downloading || _installing ? null : _openRelease,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Ver en GitHub'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatus(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final muted = Theme.of(context).textTheme.bodyMedium
        ?.copyWith(color: colorScheme.onSurfaceVariant);

    if (_currentVersion != null) {
      final checked = _checkedAt == null
          ? ''
          : ' · comprobado a las ${_formatTime(_checkedAt!)}';
      return Text('Versión instalada: $_currentVersion$checked', style: muted);
    }
    return Text('Leyendo la versión instalada…', style: muted);
  }

  Widget _buildRelease(BuildContext context, UpdateCheckResult result) {
    final colorScheme = Theme.of(context).colorScheme;
    final release = result.release;
    if (!result.isNewer) {
      return Row(
        children: [
          Icon(Icons.check_circle_outline, color: colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              'Estás al día. La última versión publicada es la '
              '${release.version}.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ),
        ],
      );
    }

    final target = switch (widget.updater.target) {
      UpdateTarget.android => 'Android',
      UpdateTarget.linux => 'Linux',
      UpdateTarget.windows => 'Windows',
    };
    if (result.asset == null) {
      return Text(
        'La versión ${release.version} ya está publicada, pero esta release '
        'no incluye un instalador para $target. Puedes descargarla desde '
        'GitHub.',
        style: Theme.of(context).textTheme.bodyMedium,
      );
    }

    final published = release.publishedAt;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colorScheme.primaryContainer.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nueva versión disponible: ${release.version}',
            style: Theme.of(context).textTheme.titleMedium
                ?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (published != null) ...[
            const SizedBox(height: 2),
            Text(
              'Publicada el ${_formatDate(published)}',
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colorScheme.onSurfaceVariant),
            ),
          ],
          if (release.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              release.notes,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colorScheme.onSurfaceVariant, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

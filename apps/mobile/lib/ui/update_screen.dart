import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../updates/mobile_updater.dart';
import 'lazo_feedback.dart';

/// Pantalla para buscar e instalar nuevas versiones de Lazo en Android.
class UpdateScreen extends StatefulWidget {
  final MobileUpdater updater;

  const UpdateScreen({super.key, required this.updater});

  @override
  State<UpdateScreen> createState() => _UpdateScreenState();
}

class _UpdateScreenState extends State<UpdateScreen> {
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
  File? _apk;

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
    });
    try {
      final result = await widget.updater.check();
      if (!mounted) return;
      setState(() {
        _result = result;
        _checkedAt = DateTime.now();
        _progress = null;
        _received = 0;
        _total = 0;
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
    setState(() {
      _error = null;
      _installing = true;
    });
    try {
      var apk = _apk;
      if (apk == null) {
        setState(() {
          _downloading = true;
          _progress = null;
          _received = 0;
          _total = 0;
        });
        apk = await widget.updater.download(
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
        _apk = apk;
        if (!mounted) return;
        setState(() => _downloading = false);
      }

      final outcome = await widget.updater.install(apk);
      if (!mounted) return;
      if (outcome == MobileInstallOutcome.needsPermission) {
        await _showPermissionDialog();
      } else {
        showLazoSnackBar(
          context,
          'Se ha abierto el instalador de Android. Sigue las indicaciones '
          'del sistema para terminar.',
          icon: Icons.android,
        );
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = _messageFor(e));
    } finally {
      if (mounted) {
        setState(() {
          _downloading = false;
          _installing = false;
        });
      }
    }
  }

  Future<void> _showPermissionDialog() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => LazoAlertDialog(
        icon: Icons.verified_user_outlined,
        title: 'Permite instalar Lazo',
        content: const Text(
          'Android necesita que autorices a Lazo para instalar aplicaciones. '
          'Activa el permiso en los ajustes que se han abierto y vuelve a '
          'pulsar «Instalar actualización».',
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Entendido'),
          ),
        ],
      ),
    );
  }

  Future<void> _openRelease() async {
    final url = _result?.release.htmlUrl;
    if (url == null) return;
    final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      setState(() => _error = 'No se pudo abrir el navegador.');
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

  String get _progressLabel {
    if (_total <= 0) return 'Descargando…';
    final mb = (_received / (1024 * 1024)).toStringAsFixed(1);
    final totalMb = (_total / (1024 * 1024)).toStringAsFixed(1);
    final percent = ((_received / _total) * 100).clamp(0, 100).round();
    return 'Descargando… $mb de $totalMb MB ($percent %)';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Actualizaciones')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.system_update_alt, size: 28),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Actualizar Lazo',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Compara tu versión con la última publicada en GitHub y '
                    'descarga el APK oficial desde la propia app.',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: LazoPalette.foregroundMuted,
                      height: 1.45,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _buildStatus(context),
                  if (_result != null) ...[
                    const SizedBox(height: 12),
                    _buildRelease(context, _result!),
                  ] else if (!_checking &&
                      _error == null &&
                      _checkedAt != null) ...[
                    const SizedBox(height: 12),
                    const Text(
                      'El repositorio no tiene releases publicadas todavía.',
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _error!,
                      style: Theme.of(context).textTheme.bodyMedium
                          ?.copyWith(color: LazoPalette.errorText),
                    ),
                  ],
                  if (_downloading) ...[
                    const SizedBox(height: 16),
                    LinearProgressIndicator(value: _progress),
                    const SizedBox(height: 8),
                    Text(
                      _progressLabel,
                      style: Theme.of(context).textTheme.bodySmall
                          ?.copyWith(color: LazoPalette.foregroundMuted),
                    ),
                  ],
                  if (_installing && !_downloading) ...[
                    const SizedBox(height: 16),
                    const Row(
                      children: [
                        SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                        SizedBox(width: 12),
                        Text('Abriendo el instalador…'),
                      ],
                    ),
                  ],
                  const SizedBox(height: 20),
                  FilledButton.icon(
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
                  if (_result?.isNewer == true && _result?.asset != null) ...[
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: _checking || _downloading || _installing
                          ? null
                          : _install,
                      icon: _apk == null
                          ? const Icon(Icons.download)
                          : const Icon(Icons.install_mobile),
                      label: Text(
                        _apk == null
                            ? 'Descargar e instalar'
                            : 'Instalar actualización',
                      ),
                    ),
                  ],
                  if (_result != null) ...[
                    const SizedBox(height: 4),
                    TextButton.icon(
                      onPressed: _downloading || _installing
                          ? null
                          : _openRelease,
                      icon: const Icon(Icons.open_in_new),
                      label: const Text('Ver en GitHub'),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatus(BuildContext context) {
    if (_currentVersion == null) {
      return Text(
        'Leyendo la versión instalada…',
        style: Theme.of(context).textTheme.bodyMedium
            ?.copyWith(color: LazoPalette.foregroundMuted),
      );
    }
    final checked = _checkedAt == null ? '' : ' · comprobado ahora mismo';
    return Text(
      'Versión instalada: $_currentVersion$checked',
      style: Theme.of(context).textTheme.bodyMedium
          ?.copyWith(color: LazoPalette.foregroundMuted),
    );
  }

  Widget _buildRelease(BuildContext context, UpdateCheckResult result) {
    final release = result.release;
    if (!result.isNewer) {
      return Row(
        children: [
          const Icon(Icons.check_circle_outline, color: LazoPalette.success),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Estás al día. La última versión publicada es la '
              '${release.version}.',
            ),
          ),
        ],
      );
    }

    if (result.asset == null) {
      return Text(
        'La versión ${release.version} ya está publicada, pero esta release '
        'no incluye un APK. Puedes descargarla desde GitHub.',
      );
    }

    final published = release.publishedAt;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LazoPalette.primaryContainer,
        borderRadius: BorderRadius.circular(14),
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
                  ?.copyWith(color: LazoPalette.foregroundMuted),
            ),
          ],
          if (release.notes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              release.notes,
              maxLines: 6,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: LazoPalette.foregroundMuted, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}

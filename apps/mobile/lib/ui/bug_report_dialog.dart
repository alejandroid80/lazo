import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../support/bug_report.dart';
import 'lazo_feedback.dart';

class BugReportDialog extends StatefulWidget {
  final Future<String> Function()? readAppVersion;
  final Future<String> Function()? readAndroidVersion;
  final Future<bool> Function(Uri uri)? openIssue;

  const BugReportDialog({
    super.key,
    this.readAppVersion,
    this.readAndroidVersion,
    this.openIssue,
  });

  @override
  State<BugReportDialog> createState() => _BugReportDialogState();
}

class _BugReportDialogState extends State<BugReportDialog> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  bool _isSubmitting = false;
  String? _errorMessage;

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  Future<String> _readAppVersion() async {
    return (await PackageInfo.fromPlatform()).version;
  }

  Future<String> _readAndroidVersion() async {
    return (await DeviceInfoPlugin().androidInfo).version.release;
  }

  Future<bool> _openIssue(Uri uri) {
    return launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _submit() async {
    if (_isSubmitting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      final appVersion = await (widget.readAppVersion ?? _readAppVersion)();
      final androidVersion =
          await (widget.readAndroidVersion ?? _readAndroidVersion)();
      final uri = buildBugReportUri(
        description: _descriptionController.text,
        appVersion: appVersion,
        androidVersion: androidVersion,
      );
      final opened = await (widget.openIssue ?? _openIssue)(uri);
      if (!mounted) return;
      if (!opened) {
        setState(() {
          _errorMessage = 'No se pudo abrir GitHub. Inténtalo de nuevo.';
        });
        return;
      }
      Navigator.of(context).pop();
    } on PlatformException {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'No se pudo preparar el reporte. Inténtalo de nuevo.';
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LazoAlertDialog(
      icon: Icons.bug_report_outlined,
      title: 'Reportar un error',
      content: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Describe lo ocurrido. Se abrirá GitHub para que revises y '
              'envíes el reporte. Necesitas una cuenta con acceso al '
              'repositorio; no incluyas información privada.',
              style: Theme.of(context).textTheme.bodyMedium
                  ?.copyWith(color: LazoPalette.foregroundMuted),
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('bug-report-description'),
              controller: _descriptionController,
              enabled: !_isSubmitting,
              minLines: 3,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: '¿Qué ha ocurrido?',
                alignLabelWithHint: true,
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Describe el error para continuar.';
                }
                return null;
              },
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: LazoPalette.errorText),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton.icon(
          onPressed: _isSubmitting ? null : _submit,
          icon: _isSubmitting
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.open_in_new),
          label: Text(_isSubmitting ? 'Preparando…' : 'Abrir GitHub'),
        ),
      ],
    );
  }
}

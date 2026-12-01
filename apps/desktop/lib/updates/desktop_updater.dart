import 'dart:io';

import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Resultado de aplicar una actualización en el escritorio.
class DesktopInstallResult {
  const DesktopInstallResult({required this.message, this.appMustExit = false});

  final String message;

  /// El instalador se aplica cuando la app termina; hay que cerrarla.
  final bool appMustExit;
}

/// Comprueba, descarga e instala las releases de Lazo en Linux y Windows.
class DesktopUpdater {
  DesktopUpdater({
    GitHubUpdateChecker? checker,
    http.Client? client,
    UpdateTarget? target,
    Future<String> Function()? readVersion,
    Future<Directory> Function()? tempDirectory,
  }) : _checker = checker ?? GitHubUpdateChecker(client: client),
       _client = client ?? http.Client(),
       _target =
           target ??
           (Platform.isWindows ? UpdateTarget.windows : UpdateTarget.linux),
       _readVersion = readVersion,
       _tempDirectory = tempDirectory;

  final GitHubUpdateChecker _checker;
  final http.Client _client;
  final UpdateTarget _target;
  final Future<String> Function()? _readVersion;
  final Future<Directory> Function()? _tempDirectory;

  UpdateTarget get target => _target;

  Future<String> currentVersion() async {
    if (_readVersion != null) return normalizeVersion(await _readVersion());
    final info = await PackageInfo.fromPlatform();
    return normalizeVersion(info.version);
  }

  /// Última release publicada, o `null` si aún no hay ninguna.
  Future<UpdateCheckResult?> check() async {
    return _checker.check(
      currentVersion: await currentVersion(),
      target: _target,
    );
  }

  /// Descarga el instalador y verifica su SHA-256 cuando la release lo publica.
  Future<File> download(
    UpdateCheckResult result, {
    void Function(int received, int total)? onProgress,
  }) async {
    final asset = result.asset;
    if (asset == null) {
      throw const UpdateException(
        'Esta versión no incluye un instalador para tu sistema.',
      );
    }
    final directory = Directory(
      '${(await _directory()).path}${Platform.pathSeparator}lazo-update',
    );
    if (await directory.exists()) {
      await directory.delete(recursive: true);
    }
    await directory.create(recursive: true);
    final destination = File(
      '${directory.path}${Platform.pathSeparator}${_safeName(asset.name)}',
    );

    await downloadReleaseAsset(
      client: _client,
      asset: asset,
      destination: destination,
      onProgress: onProgress,
    );

    String? expected;
    try {
      expected = await expectedSha256(
        client: _client,
        release: result.release,
        asset: asset,
      );
    } on Exception {
      expected = null;
    }
    if (expected != null) {
      final actual = await sha256File(destination);
      if (actual != expected) {
        await destination.delete();
        throw const UpdateException(
          'El archivo descargado no coincide con la suma de comprobación '
          'publicada. Se ha cancelado la actualización.',
        );
      }
    }
    return destination;
  }

  /// Aplica la actualización descargada.
  Future<DesktopInstallResult> install(File file) async {
    if (_target == UpdateTarget.windows) return _installWindows(file);
    return _installLinux(file);
  }

  Future<Directory> _directory() async {
    if (_tempDirectory != null) return _tempDirectory();
    return getTemporaryDirectory();
  }

  Future<DesktopInstallResult> _installLinux(File archive) async {
    final base = await _directory();
    final stage = Directory(
      '${base.path}${Platform.pathSeparator}lazo-update-extract',
    );
    if (await stage.exists()) {
      await stage.delete(recursive: true);
    }
    await stage.create(recursive: true);

    final extract = await _run('tar', ['-xzf', archive.path, '-C', stage.path]);
    if (extract.exitCode != 0) {
      throw UpdateException(
        'No se pudo extraer el paquete de actualización. '
        '${_processMessage(extract)}',
      );
    }

    final installer = await _findInstaller(stage);
    if (installer == null) {
      throw const UpdateException(
        'El paquete de actualización no contiene el instalador de Lazo.',
      );
    }

    final log = File('${base.path}${Platform.pathSeparator}update.log');
    final script = File('${base.path}${Platform.pathSeparator}lazo-update.sh');
    await script.writeAsString('''
#!/bin/sh
log=${_shellQuote(log.path)}
installer=${_shellQuote(installer.path)}
installed="\$HOME/.local/opt/lazo/lazo_desktop"
while kill -0 $pid 2>/dev/null; do
  sleep 1
done
if sh "\$installer" >>"\$log" 2>&1; then
  if [ -x "\$installed" ]; then
    nohup "\$installed" >/dev/null 2>&1 &
  fi
else
  if command -v xdg-open >/dev/null 2>&1; then
    xdg-open "\$log" >/dev/null 2>&1 &
  fi
fi
rm -f ${_shellQuote(archive.path)}
rm -rf ${_shellQuote(stage.path)}
rm -f "\$0"
''');
    await Process.start(
      'sh',
      [script.path],
      mode: ProcessStartMode.detached,
      runInShell: false,
    );

    return const DesktopInstallResult(
      message:
          'La actualización se aplicará al cerrar Lazo. La aplicación se '
          'abrirá de nuevo automáticamente.',
      appMustExit: true,
    );
  }

  Future<DesktopInstallResult> _installWindows(File archive) async {
    final executable = File(Platform.resolvedExecutable);
    final installDirectory = executable.parent;

    final probe = File(
      '${installDirectory.path}${Platform.pathSeparator}.lazo-update-probe',
    );
    try {
      await probe.writeAsString('probe');
      await probe.delete();
    } on FileSystemException {
      throw const UpdateException(
        'No se puede escribir en la carpeta de instalación de Lazo. '
        'Mueve la aplicación a una carpeta con permisos de escritura o '
        'descarga la nueva versión desde GitHub.',
      );
    }

    final safeArchive = archive.path.replaceAll('%', '%%');
    final safeDirectory = installDirectory.path.replaceAll('%', '%%');
    final safeExecutable = executable.path.replaceAll('%', '%%');
    final log = File(
      '${archive.parent.path}${Platform.pathSeparator}update.log',
    ).path.replaceAll('%', '%%');
    final script = File(
      '${archive.parent.path}${Platform.pathSeparator}lazo-update.cmd',
    );
    await script.writeAsString('''
@echo off
setlocal
timeout /t 2 /nobreak >nul
:wait
tasklist /FI "IMAGENAME eq lazo_desktop.exe" /NH 2>nul | find /I "lazo_desktop.exe" >nul
if not errorlevel 1 (
  timeout /t 1 /nobreak >nul
  goto wait
)
tar -xf "$safeArchive" -C "$safeDirectory" > "$log" 2>&1
if errorlevel 1 (
  start "" explorer.exe /select,"$safeArchive"
) else (
  start "" "$safeExecutable"
)
del "$safeArchive" >nul 2>&1
del "%~f0" >nul 2>&1
''');

    await Process.start(
      'cmd.exe',
      ['/c', script.path],
      mode: ProcessStartMode.detached,
      runInShell: false,
    );

    return const DesktopInstallResult(
      message:
          'La actualización se aplicará al cerrar Lazo. La aplicación se '
          'abrirá de nuevo automáticamente.',
      appMustExit: true,
    );
  }

  Future<File?> _findInstaller(Directory root) async {
    await for (final entity in root.list(recursive: true)) {
      if (entity is File &&
          entity.path.endsWith(
            '${Platform.pathSeparator}apps${Platform.pathSeparator}'
            'desktop${Platform.pathSeparator}linux${Platform.pathSeparator}'
            'install.sh',
          )) {
        return entity;
      }
    }
    return null;
  }

  Future<ProcessResult> _run(String executable, List<String> arguments) async {
    try {
      return await Process.run(executable, arguments);
    } on ProcessException catch (e) {
      throw UpdateException('No se pudo ejecutar $executable: ${e.message}');
    }
  }

  String _processMessage(ProcessResult result) {
    final output = '${result.stderr}'.trim();
    final fallback = '${result.stdout}'.trim();
    final message = output.isNotEmpty ? output : fallback;
    return message.isEmpty ? '' : message;
  }

  String _shellQuote(String value) {
    return "'${value.replaceAll("'", "'\\''")}'";
  }

  String _safeName(String name) {
    return name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  }
}

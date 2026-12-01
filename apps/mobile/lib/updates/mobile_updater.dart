import 'dart:io';

import 'package:flutter/services.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';

/// Resultado de intentar abrir el instalador de Android.
enum MobileInstallOutcome {
  /// Se abrió el instalador del sistema.
  started,

  /// Falta permitir instalar apps desde Lazo; se abrieron los ajustes.
  needsPermission,
}

/// Puente con Android para abrir el instalador del sistema.
class ApkInstaller {
  const ApkInstaller();

  static const MethodChannel _channel = MethodChannel('lazo/updater');

  Future<bool> canInstallPackages() async {
    try {
      return await _channel.invokeMethod<bool>('canInstallPackages') ?? true;
    } on PlatformException {
      return true;
    }
  }

  Future<void> openInstallSettings() async {
    await _channel.invokeMethod<void>('openInstallSettings');
  }

  Future<void> install(String path) async {
    await _channel.invokeMethod<void>('installApk', {'path': path});
  }
}

/// Comprueba, descarga e instala las releases de Lazo en Android.
class MobileUpdater {
  MobileUpdater({
    GitHubUpdateChecker? checker,
    http.Client? client,
    Future<String> Function()? readVersion,
    Future<Directory> Function()? cacheDirectory,
    ApkInstaller? installer,
  }) : _checker = checker ?? GitHubUpdateChecker(client: client),
       _client = client ?? http.Client(),
       _readVersion = readVersion,
       _cacheDirectory = cacheDirectory,
       _installer = installer ?? const ApkInstaller();

  final GitHubUpdateChecker _checker;
  final http.Client _client;
  final Future<String> Function()? _readVersion;
  final Future<Directory> Function()? _cacheDirectory;
  final ApkInstaller _installer;

  Future<String> currentVersion() async {
    if (_readVersion != null) return normalizeVersion(await _readVersion());
    final info = await PackageInfo.fromPlatform();
    return normalizeVersion(info.version);
  }

  /// Última release publicada, o `null` si aún no hay ninguna.
  Future<UpdateCheckResult?> check() async {
    return _checker.check(
      currentVersion: await currentVersion(),
      target: UpdateTarget.android,
    );
  }

  /// Descarga el APK y verifica su SHA-256 cuando la release lo publica.
  Future<File> download(
    UpdateCheckResult result, {
    void Function(int received, int total)? onProgress,
  }) async {
    final asset = result.asset;
    if (asset == null) {
      throw const UpdateException(
        'Esta versión no incluye un APK para Android.',
      );
    }
    final base = _cacheDirectory != null
        ? await _cacheDirectory()
        : await getTemporaryDirectory();
    final directory = Directory(
      '${base.path}${Platform.pathSeparator}lazo-update',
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
          'El APK descargado no coincide con la suma de comprobación '
          'publicada. Se ha cancelado la actualización.',
        );
      }
    }
    return destination;
  }

  /// Abre el instalador de Android para el APK descargado.
  Future<MobileInstallOutcome> install(File apk) async {
    try {
      if (!await _installer.canInstallPackages()) {
        await _installer.openInstallSettings();
        return MobileInstallOutcome.needsPermission;
      }
      await _installer.install(apk.path);
      return MobileInstallOutcome.started;
    } on PlatformException catch (e) {
      throw UpdateException(
        'No se pudo abrir el instalador de Android'
        '${e.message == null ? '.' : ': ${e.message}'}',
      );
    }
  }

  String _safeName(String name) {
    return name.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
  }
}

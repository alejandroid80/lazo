import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_mobile/updates/mobile_updater.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

class _FakeApkInstaller extends ApkInstaller {
  _FakeApkInstaller({this.allowed = true});

  final bool allowed;
  bool openedSettings = false;
  String? installedPath;

  @override
  Future<bool> canInstallPackages() async => allowed;

  @override
  Future<void> openInstallSettings() async {
    openedSettings = true;
  }

  @override
  Future<void> install(String path) async {
    installedPath = path;
  }
}

Map<String, Object?> _releaseJson() => {
  'tag_name': 'v1.1.0',
  'html_url': 'https://github.com/alejandroid80/lazo/releases/tag/v1.1.0',
  'body': 'Novedades',
  'published_at': '2026-12-01T09:31:06Z',
  'assets': [
    {
      'name': 'lazo-android-1.1.0.apk',
      'browser_download_url': 'https://example.com/lazo-android-1.1.0.apk',
      'size': 4,
    },
  ],
};

http.Client _client() {
  return MockClient((request) async {
    if (request.url.host == 'api.github.com') {
      return http.Response(
        jsonEncode(_releaseJson()),
        200,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return http.Response.bytes([1, 2, 3, 4], 200);
  });
}

void main() {
  late Directory temp;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('lazo-mobile-update-test-');
  });
  tearDown(() async {
    await temp.delete(recursive: true);
  });

  test('detecta el APK de la última release', () async {
    final updater = MobileUpdater(
      client: _client(),
      readVersion: () async => '1.0.0',
      cacheDirectory: () async => temp,
    );

    final result = await updater.check();

    expect(result, isNotNull);
    expect(result!.isNewer, isTrue);
    expect(result.asset?.name, 'lazo-android-1.1.0.apk');
  });

  test('descarga el APK en la caché de la app', () async {
    final updater = MobileUpdater(
      client: _client(),
      readVersion: () async => '1.0.0',
      cacheDirectory: () async => temp,
    );
    final result = await updater.check();
    final progress = <int>[];

    final file = await updater.download(
      result!,
      onProgress: (received, total) => progress.add(received),
    );

    expect(file.path, contains('lazo-update'));
    expect(await file.readAsBytes(), [1, 2, 3, 4]);
    expect(progress.last, 4);
  });

  test('abre el instalador cuando hay permiso', () async {
    final installer = _FakeApkInstaller();
    final updater = MobileUpdater(
      client: _client(),
      readVersion: () async => '1.0.0',
      cacheDirectory: () async => temp,
      installer: installer,
    );
    final file = File('${temp.path}/lazo-android-1.1.0.apk');

    final outcome = await updater.install(file);

    expect(outcome, MobileInstallOutcome.started);
    expect(installer.installedPath, file.path);
    expect(installer.openedSettings, isFalse);
  });

  test('pide permiso de instalación si Android lo bloquea', () async {
    final installer = _FakeApkInstaller(allowed: false);
    final updater = MobileUpdater(
      client: _client(),
      readVersion: () async => '1.0.0',
      cacheDirectory: () async => temp,
      installer: installer,
    );

    final outcome = await updater.install(File('${temp.path}/update.apk'));

    expect(outcome, MobileInstallOutcome.needsPermission);
    expect(installer.openedSettings, isTrue);
    expect(installer.installedPath, isNull);
  });
}

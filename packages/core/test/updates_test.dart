import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, Object?> _releaseJson({
  String tag = 'v1.2.0',
  List<Map<String, Object?>> assets = const [],
}) {
  return {
    'tag_name': tag,
    'html_url': 'https://github.com/alejandroid80/lazo/releases/tag/$tag',
    'body': '## Cambios\n- Mejoras',
    'published_at': '2026-12-01T09:31:06Z',
    'assets': assets,
  };
}

Map<String, Object?> _asset(String name) => {
  'name': name,
  'browser_download_url':
      'https://github.com/alejandroid80/lazo/releases/download/v1.2.0/$name',
  'size': 4,
};

void main() {
  group('compareVersions', () {
    test('ordena versiones numéricas y normaliza la v inicial', () {
      expect(compareVersions('1.0.1', '1.0.0'), greaterThan(0));
      expect(compareVersions('v1.10.0', '1.9.9'), greaterThan(0));
      expect(compareVersions('1.0', '1.0.0'), 0);
      expect(compareVersions('1.0.0+3', '1.0.0+1'), 0);
      expect(compareVersions('0.9.9', '1.0.0'), lessThan(0));
    });

    test('un preestreno es anterior a la versión final', () {
      expect(compareVersions('1.0.0-beta.2', '1.0.0'), lessThan(0));
      expect(compareVersions('1.0.0', '1.0.0-beta.2'), greaterThan(0));
      expect(compareVersions('1.0.0-beta.2', '1.0.0-beta.1'), greaterThan(0));
    });
  });

  group('GitHubRelease', () {
    test('elige el asset compatible con cada plataforma', () {
      final release = GitHubRelease.fromJson(
        _releaseJson(
          assets: [
            _asset('lazo-android-1.2.0.apk'),
            _asset('lazo-linux-x64-1.2.0-1.tar.gz'),
            _asset('lazo-windows-x64.zip'),
            _asset('SHA256SUMS.txt'),
          ],
        ),
      );

      expect(release.version, '1.2.0');
      expect(
        release.assetFor(UpdateTarget.android)?.name,
        'lazo-android-1.2.0.apk',
      );
      expect(
        release.assetFor(UpdateTarget.linux)?.name,
        'lazo-linux-x64-1.2.0-1.tar.gz',
      );
      expect(
        release.assetFor(UpdateTarget.windows)?.name,
        'lazo-windows-x64.zip',
      );
    });

    test('devuelve null si la release no trae instalador de la plataforma', () {
      final release = GitHubRelease.fromJson(
        _releaseJson(assets: [_asset('lazo-android-1.2.0.apk')]),
      );
      expect(release.assetFor(UpdateTarget.linux), isNull);
      expect(release.assetFor(UpdateTarget.windows), isNull);
    });
  });

  group('GitHubUpdateChecker', () {
    test('detecta una versión más nueva y su asset de Android', () async {
      late http.Request captured;
      final checker = GitHubUpdateChecker(
        client: MockClient((request) async {
          captured = request;
          return http.Response(
            jsonEncode(
              _releaseJson(assets: [_asset('lazo-android-1.2.0.apk')]),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }),
      );

      final result = await checker.check(
        currentVersion: '1.1.0',
        target: UpdateTarget.android,
      );

      expect(
        captured.url.toString(),
        'https://api.github.com/repos/alejandroid80/lazo/releases/latest',
      );
      expect(captured.headers['User-Agent'], 'lazo-app');
      expect(result, isNotNull);
      expect(result!.isNewer, isTrue);
      expect(result.canInstall, isTrue);
      expect(result.asset?.name, 'lazo-android-1.2.0.apk');
    });

    test(
      'no propone actualizar si la versión instalada ya es la última',
      () async {
        final checker = GitHubUpdateChecker(
          client: MockClient((request) async {
            return http.Response(
              jsonEncode(_releaseJson(tag: 'v1.2.0', assets: [])),
              200,
            );
          }),
        );

        final result = await checker.check(
          currentVersion: '1.2.0',
          target: UpdateTarget.linux,
        );

        expect(result, isNotNull);
        expect(result!.isNewer, isFalse);
        expect(result.canInstall, isFalse);
      },
    );

    test('un 404 significa que aún no hay releases', () async {
      final checker = GitHubUpdateChecker(
        client: MockClient((request) async => http.Response('{}', 404)),
      );

      expect(
        await checker.check(
          currentVersion: '1.0.0',
          target: UpdateTarget.windows,
        ),
        isNull,
      );
    });

    test('traduce los fallos de conexión a un mensaje claro', () async {
      final checker = GitHubUpdateChecker(
        client: MockClient((request) async {
          throw http.ClientException('sin red');
        }),
      );

      expect(
        () => checker.check(
          currentVersion: '1.0.0',
          target: UpdateTarget.android,
        ),
        throwsA(
          isA<UpdateException>().having(
            (e) => e.message,
            'message',
            contains('No se pudo conectar con GitHub'),
          ),
        ),
      );
    });
  });

  group('descarga', () {
    late Directory temp;
    setUp(() async {
      temp = await Directory.systemTemp.createTemp('lazo-update-test-');
    });
    tearDown(() async {
      await temp.delete(recursive: true);
    });

    test('guarda el asset e informa del progreso', () async {
      final client = MockClient(
        (request) async => http.Response.bytes([1, 2, 3, 4], 200),
      );
      final destination = File('${temp.path}/update.apk');
      final progress = <int>[];

      await downloadReleaseAsset(
        client: client,
        asset: ReleaseAsset(
          name: 'update.apk',
          url: Uri.parse('https://example.com/update.apk'),
          size: 4,
        ),
        destination: destination,
        onProgress: (received, total) => progress.add(received),
      );

      expect(await destination.readAsBytes(), [1, 2, 3, 4]);
      expect(progress.last, 4);
    });

    test('lee el SHA-256 del asset desde SHA256SUMS.txt', () async {
      const hash =
          'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';
      final checksums = ReleaseAsset(
        name: 'SHA256SUMS.txt',
        url: Uri.parse('https://example.com/SHA256SUMS.txt'),
        size: 100,
      );
      final apk = ReleaseAsset(
        name: 'lazo-android-1.2.0.apk',
        url: Uri.parse('https://example.com/lazo-android-1.2.0.apk'),
        size: 4,
      );
      final release = GitHubRelease(
        tag: 'v1.2.0',
        version: '1.2.0',
        htmlUrl: Uri.parse('https://github.com/alejandroid80/lazo'),
        notes: '',
        publishedAt: null,
        assets: [apk, checksums],
      );
      final client = MockClient((request) async {
        return http.Response('$hash  lazo-android-1.2.0.apk\n', 200);
      });

      expect(
        await expectedSha256(client: client, release: release, asset: apk),
        hash,
      );
    });
  });
}

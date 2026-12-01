import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

/// Plataforma para la que se busca un instalador dentro de una release.
enum UpdateTarget { android, linux, windows }

/// Error legible al comprobar o descargar una actualización.
class UpdateException implements Exception {
  const UpdateException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Asset publicado en una release de GitHub.
class ReleaseAsset {
  const ReleaseAsset({
    required this.name,
    required this.url,
    required this.size,
  });

  final String name;
  final Uri url;
  final int size;

  static ReleaseAsset? tryParse(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    final name = json['name'];
    final rawUrl = json['browser_download_url'];
    if (name is! String || name.isEmpty || rawUrl is! String) return null;
    final url = Uri.tryParse(rawUrl);
    if (url == null || !url.hasScheme) return null;
    final size = json['size'];
    return ReleaseAsset(name: name, url: url, size: size is int ? size : 0);
  }
}

/// Release de GitHub con la información necesaria para actualizar Lazo.
class GitHubRelease {
  const GitHubRelease({
    required this.tag,
    required this.version,
    required this.htmlUrl,
    required this.notes,
    required this.publishedAt,
    required this.assets,
  });

  /// Etiqueta original, por ejemplo `v1.0.1`.
  final String tag;

  /// Versión normalizada sin la `v` inicial ni metadatos de compilación.
  final String version;
  final Uri htmlUrl;
  final String notes;
  final DateTime? publishedAt;
  final List<ReleaseAsset> assets;

  factory GitHubRelease.fromJson(Map<String, dynamic> json) {
    final tag = json['tag_name'];
    if (tag is! String || tag.trim().isEmpty) {
      throw const FormatException('La release no incluye una etiqueta válida.');
    }
    final assets = <ReleaseAsset>[];
    final rawAssets = json['assets'];
    if (rawAssets is List) {
      for (final raw in rawAssets) {
        final asset = ReleaseAsset.tryParse(raw);
        if (asset != null) assets.add(asset);
      }
    }
    final rawHtmlUrl = json['html_url'];
    final htmlUrl = rawHtmlUrl is String ? Uri.tryParse(rawHtmlUrl) : null;
    return GitHubRelease(
      tag: tag.trim(),
      version: normalizeVersion(tag),
      htmlUrl: htmlUrl != null && htmlUrl.hasScheme
          ? htmlUrl
          : Uri.https('github.com', '/alejandroid80/lazo/releases'),
      notes: (json['body'] as String?)?.trim() ?? '',
      publishedAt: DateTime.tryParse((json['published_at'] as String?) ?? ''),
      assets: assets,
    );
  }

  /// Primer asset compatible con [target].
  ReleaseAsset? assetFor(UpdateTarget target) {
    for (final asset in assets) {
      final name = asset.name.toLowerCase();
      final matches = switch (target) {
        UpdateTarget.android => name.endsWith('.apk'),
        UpdateTarget.linux =>
          name.contains('linux') &&
              (name.endsWith('.tar.gz') || name.endsWith('.tgz')),
        UpdateTarget.windows =>
          name.contains('windows') && name.endsWith('.zip'),
      };
      if (matches) return asset;
    }
    return null;
  }
}

/// Resultado de comparar la versión instalada con la última release.
class UpdateCheckResult {
  const UpdateCheckResult({
    required this.currentVersion,
    required this.release,
    required this.asset,
  });

  final String currentVersion;
  final GitHubRelease release;

  /// Asset descargable para esta plataforma, si la release lo incluye.
  final ReleaseAsset? asset;

  bool get isNewer => compareVersions(release.version, currentVersion) > 0;

  bool get canInstall => isNewer && asset != null;
}

/// Consulta las releases de GitHub y compara versiones.
class GitHubUpdateChecker {
  GitHubUpdateChecker({
    http.Client? client,
    this.repository = 'alejandroid80/lazo',
    Uri? apiBase,
    this.timeout = const Duration(seconds: 20),
  }) : _client = client ?? http.Client(),
       _apiBase = apiBase ?? Uri.https('api.github.com', '/');

  final http.Client _client;
  final Uri _apiBase;
  final String repository;
  final Duration timeout;

  /// Última release publicada, o `null` si el repositorio aún no tiene ninguna.
  Future<GitHubRelease?> latestRelease() async {
    final uri = _apiBase.resolve('repos/$repository/releases/latest');
    http.Response response;
    try {
      response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'application/vnd.github+json',
              'X-GitHub-Api-Version': '2022-11-28',
              'User-Agent': 'lazo-app',
            },
          )
          .timeout(timeout);
    } on TimeoutException catch (_) {
      throw const UpdateException(
        'GitHub tardó demasiado en responder. Inténtalo de nuevo.',
      );
    } on SocketException catch (_) {
      throw const UpdateException(
        'No se pudo conectar con GitHub. Comprueba tu conexión.',
      );
    } on http.ClientException catch (_) {
      throw const UpdateException(
        'No se pudo conectar con GitHub. Comprueba tu conexión.',
      );
    }

    if (response.statusCode == 404) return null;
    if (response.statusCode == 403 || response.statusCode == 429) {
      throw const UpdateException(
        'GitHub ha limitado las comprobaciones. Espera unos minutos y '
        'vuelve a intentarlo.',
      );
    }
    if (response.statusCode != 200) {
      throw UpdateException(
        'GitHub respondió con un error (HTTP ${response.statusCode}).',
      );
    }

    try {
      final decoded = jsonDecode(utf8.decode(response.bodyBytes));
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException('Respuesta inesperada de GitHub.');
      }
      return GitHubRelease.fromJson(decoded);
    } on FormatException catch (e) {
      throw UpdateException('No se pudo leer la release: ${e.message}');
    }
  }

  /// Comprueba si [currentVersion] tiene una release más reciente.
  ///
  /// Devuelve `null` solo cuando el repositorio no tiene releases.
  Future<UpdateCheckResult?> check({
    required String currentVersion,
    required UpdateTarget target,
  }) async {
    final release = await latestRelease();
    if (release == null) return null;
    return UpdateCheckResult(
      currentVersion: normalizeVersion(currentVersion),
      release: release,
      asset: release.assetFor(target),
    );
  }

  void close() => _client.close();
}

/// Descarga [asset] en [destination] e informa del progreso.
Future<File> downloadReleaseAsset({
  required http.Client client,
  required ReleaseAsset asset,
  required File destination,
  void Function(int received, int total)? onProgress,
  Duration timeout = const Duration(minutes: 10),
}) async {
  final response = await client.send(http.Request('GET', asset.url));
  if (response.statusCode != 200) {
    throw UpdateException('La descarga falló (HTTP ${response.statusCode}).');
  }
  final declared = response.contentLength;
  final total = declared != null && declared > 0 ? declared : asset.size;
  final sink = destination.openWrite();
  var received = 0;
  try {
    await for (final chunk in response.stream.timeout(timeout)) {
      sink.add(chunk);
      received += chunk.length;
      onProgress?.call(received, total);
    }
    await sink.flush();
    await sink.close();
  } catch (_) {
    try {
      await sink.close();
    } catch (_) {}
    try {
      await destination.delete();
    } catch (_) {}
    rethrow;
  }
  return destination;
}

/// SHA-256 publicado en `SHA256SUMS.txt` para [asset], si existe.
Future<String?> expectedSha256({
  required http.Client client,
  required GitHubRelease release,
  required ReleaseAsset asset,
}) async {
  ReleaseAsset? checksums;
  for (final candidate in release.assets) {
    if (candidate.name.toLowerCase() == 'sha256sums.txt') {
      checksums = candidate;
      break;
    }
  }
  if (checksums == null) return null;

  final response = await client.get(checksums.url);
  if (response.statusCode != 200) {
    throw UpdateException(
      'No se pudo descargar la lista de comprobación (HTTP '
      '${response.statusCode}).',
    );
  }
  final text = utf8.decode(response.bodyBytes, allowMalformed: true);
  for (final line in const LineSplitter().convert(text)) {
    final parts = line.trim().split(RegExp(r'\s+'));
    if (parts.length < 2) continue;
    final hash = parts.first.toLowerCase();
    if (!RegExp(r'^[0-9a-f]{64}$').hasMatch(hash)) continue;
    final name = parts.sublist(1).join(' ').replaceFirst(RegExp(r'^\*'), '');
    if (name == asset.name) return hash;
  }
  return null;
}

/// Quita la `v` inicial y los metadatos `+build` de una versión.
String normalizeVersion(String raw) {
  var value = raw.trim();
  if (value.startsWith('v') || value.startsWith('V')) {
    value = value.substring(1);
  }
  final build = value.indexOf('+');
  if (build >= 0) value = value.substring(0, build);
  return value;
}

/// Compara dos versiones semánticas. Devuelve <0, 0 o >0.
///
/// Acepta `v` inicial, metadatos `+build` y sufijos de preestreno (`-beta.1`).
int compareVersions(String a, String b) {
  final left = _parseVersion(a);
  final right = _parseVersion(b);
  final length = left.main.length > right.main.length
      ? left.main.length
      : right.main.length;
  for (var i = 0; i < length; i++) {
    final l = i < left.main.length ? left.main[i] : 0;
    final r = i < right.main.length ? right.main[i] : 0;
    if (l != r) return l.compareTo(r);
  }
  final leftPre = left.pre;
  final rightPre = right.pre;
  if (leftPre == null && rightPre == null) return 0;
  if (leftPre == null) return 1;
  if (rightPre == null) return -1;
  final preLength = leftPre.length > rightPre.length
      ? leftPre.length
      : rightPre.length;
  for (var i = 0; i < preLength; i++) {
    if (i >= leftPre.length) return -1;
    if (i >= rightPre.length) return 1;
    final l = leftPre[i];
    final r = rightPre[i];
    final lNumber = int.tryParse(l);
    final rNumber = int.tryParse(r);
    if (lNumber != null && rNumber != null && lNumber != rNumber) {
      return lNumber.compareTo(rNumber);
    }
    if (lNumber != null && rNumber == null) return -1;
    if (lNumber == null && rNumber != null) return 1;
    final text = l.compareTo(r);
    if (text != 0) return text;
  }
  return 0;
}

_ParsedVersion _parseVersion(String raw) {
  var value = normalizeVersion(raw);
  String? pre;
  final dash = value.indexOf('-');
  if (dash >= 0) {
    pre = value.substring(dash + 1);
    value = value.substring(0, dash);
  }
  final main = <int>[];
  for (final part in value.split('.')) {
    final match = RegExp(r'^\d+').firstMatch(part);
    main.add(match == null ? 0 : int.parse(match.group(0)!));
  }
  return _ParsedVersion(
    main,
    pre == null || pre.isEmpty ? null : pre.split('.'),
  );
}

class _ParsedVersion {
  const _ParsedVersion(this.main, this.pre);

  final List<int> main;
  final List<String>? pre;
}

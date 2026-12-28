import 'dart:convert';
import 'dart:io';
import 'package:path/path.dart' as p;

class AppSettings {
  final String libraryPath;
  const AppSettings({required this.libraryPath});

  AppSettings copyWith({String? libraryPath}) =>
      AppSettings(libraryPath: libraryPath ?? this.libraryPath);

  Map<String, dynamic> toJson() => {'libraryPath': libraryPath};

  static AppSettings fromJson(Map<String, dynamic> json, String fallbackPath) {
    final raw = json['libraryPath'];
    final path = raw is String && raw.trim().isNotEmpty ? raw.trim() : fallbackPath;
    return AppSettings(libraryPath: path);
  }
}

class SettingsStore {
  /// Identificador de la app en Linux antes de llamarse Lazo. Sus ajustes
  /// quedaron en una carpeta hermana de la actual.
  static const _legacyDirName = 'com.example.foto_sync_desktop';

  final File _file;
  final File _legacyFile;
  SettingsStore(Directory supportDir)
      : _file = File(p.join(supportDir.path, 'settings.json')),
        _legacyFile = File(
          p.join(supportDir.parent.path, _legacyDirName, 'settings.json'),
        );

  Future<AppSettings> load(String fallbackPath) async {
    await _migrateLegacy();
    try {
      if (await _file.exists()) {
        final raw = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
        return AppSettings.fromJson(raw, fallbackPath);
      }
    } catch (_) {}
    return AppSettings(libraryPath: fallbackPath);
  }

  /// Copia los ajustes de la versión antigua si aún no hay ninguno propio.
  Future<void> _migrateLegacy() async {
    try {
      if (await _file.exists() || !await _legacyFile.exists()) return;
      await _file.parent.create(recursive: true);
      await _legacyFile.copy(_file.path);
    } on FileSystemException catch (_) {
      // Sin migración se arranca con la ruta por defecto.
    }
  }

  Future<void> save(AppSettings settings) async {
    await _file.parent.create(recursive: true);
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(settings.toJson()));
    await tmp.rename(_file.path);
  }
}

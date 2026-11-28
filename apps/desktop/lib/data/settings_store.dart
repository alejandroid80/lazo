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
  final File _file;
  SettingsStore(Directory supportDir)
      : _file = File(p.join(supportDir.path, 'settings.json'));

  Future<AppSettings> load(String fallbackPath) async {
    try {
      if (await _file.exists()) {
        final raw = jsonDecode(await _file.readAsString()) as Map<String, dynamic>;
        return AppSettings.fromJson(raw, fallbackPath);
      }
    } catch (_) {}
    return AppSettings(libraryPath: fallbackPath);
  }

  Future<void> save(AppSettings settings) async {
    await _file.parent.create(recursive: true);
    final tmp = File('${_file.path}.tmp');
    await tmp.writeAsString(const JsonEncoder.withIndent('  ').convert(settings.toJson()));
    await tmp.rename(_file.path);
  }
}

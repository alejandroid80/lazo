import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lazo_desktop/data/settings_store.dart';

void main() {
  late Directory root;
  late Directory support;
  late File legacy;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('lazo_settings_');
    support = Directory('${root.path}/com.example.lazo_desktop');
    legacy = File('${root.path}/com.example.foto_sync_desktop/settings.json');
  });
  tearDown(() => root.delete(recursive: true));

  Future<void> writeLegacy(String path) async {
    await legacy.parent.create(recursive: true);
    await legacy.writeAsString('{"libraryPath": "$path"}');
  }

  test('sin ajustes usa la ruta por defecto', () async {
    final settings = await SettingsStore(support).load('/defecto');
    expect(settings.libraryPath, '/defecto');
  });

  test('recupera la biblioteca de la versión antigua', () async {
    await writeLegacy('/disco/fotos');
    final settings = await SettingsStore(support).load('/defecto');
    expect(settings.libraryPath, '/disco/fotos');
    expect(File('${support.path}/settings.json').existsSync(), isTrue);
    expect(legacy.existsSync(), isTrue);
  });

  test('los ajustes actuales tienen prioridad sobre los antiguos', () async {
    await writeLegacy('/disco/fotos');
    await SettingsStore(support).save(const AppSettings(libraryPath: '/nueva'));
    final settings = await SettingsStore(support).load('/defecto');
    expect(settings.libraryPath, '/nueva');
  });
}

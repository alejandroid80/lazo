import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foto_sync_core/foto_sync_core.dart';

void main() {
  test('sha256File coincide con sha256 de bytes', () async {
    final dir = await Directory.systemTemp.createTemp('fs_hash_');
    final file = File('${dir.path}/data.bin');
    await file.writeAsBytes(utf8.encode('hola foto'));
    final expected = sha256.convert(utf8.encode('hola foto')).toString();
    final actual = await sha256File(file);
    expect(actual, expected);
    await dir.delete(recursive: true);
  });
}

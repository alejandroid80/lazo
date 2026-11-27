import 'dart:io';
import 'package:crypto/crypto.dart';

class _DigestSink implements Sink<Digest> {
  Digest? _value;

  @override
  void add(Digest data) => _value = data;

  @override
  void close() {}

  Digest get value => _value!;
}

Future<String> sha256File(File file) async {
  final output = _DigestSink();
  final input = sha256.startChunkedConversion(output);
  await for (final chunk in file.openRead()) {
    input.add(chunk);
  }
  input.close();
  return output.value.toString();
}

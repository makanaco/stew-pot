import 'dart:convert';
import 'dart:typed_data';

import 'gzip_decoder_stub.dart'
    if (dart.library.io) 'gzip_decoder_io.dart' as impl;

/// Decodes raw UTF-8 or gzip-compressed UTF-8 bytes into a String across
/// Android, iOS, desktop, and Web without extra native dependencies.
String decodeUtf8OrGzip(Uint8List bytes) {
  final raw = impl.decompressIfGzip(bytes);
  return utf8.decode(raw, allowMalformed: true);
}

import 'dart:io';
import 'dart:typed_data';

Uint8List decompressIfGzip(Uint8List bytes) {
  if (bytes.length >= 2 && bytes[0] == 0x1f && bytes[1] == 0x8b) {
    return Uint8List.fromList(gzip.decode(bytes));
  }
  return bytes;
}

import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/io_client.dart';

http.Client createResilientHttpClient() {
  final io = HttpClient()
    ..connectionTimeout = const Duration(seconds: 8)
    ..idleTimeout = const Duration(seconds: 6)
    ..maxConnectionsPerHost = 4
    ..autoUncompress = true;
  return IOClient(io);
}

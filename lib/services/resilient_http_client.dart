import 'package:http/http.dart' as http;

import 'resilient_http_client_stub.dart'
    if (dart.library.io) 'resilient_http_client_io.dart' as impl;

/// Creates a platform-appropriate resilient HTTP client with tight connection
/// timeouts and bounded per-host socket pooling on mobile/desktop.
http.Client createResilientHttpClient() => impl.createResilientHttpClient();

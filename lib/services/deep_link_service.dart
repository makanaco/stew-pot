import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'shared_catalog_sync_service.dart';

/// Reads initial and live incoming shared recipe links across Web (`?recipe=` or `/r/<id>`)
/// and Android App Links (`https://stewpot.app/r/<id>`).
class DeepLinkService {
  static const MethodChannel _channel =
      MethodChannel('com.stewpot.stew_pot/deep_links');

  static Future<String?> getInitialLink() async {
    if (kIsWeb) {
      final url = Uri.base.toString();
      return SharedCatalogSyncService.extractRecipeIdFromLink(url) != null
          ? url
          : null;
    }
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return null;
    }
    try {
      final raw = await _channel.invokeMethod<String>('getInitialLink');
      return (raw != null && raw.trim().isNotEmpty) ? raw.trim() : null;
    } catch (_) {
      return null;
    }
  }

  static void listen(ValueChanged<String> onLink) {
    if (kIsWeb) return;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onLink') {
        final raw = call.arguments as String?;
        if (raw != null && raw.trim().isNotEmpty) {
          onLink(raw.trim());
        }
      }
    });
  }
}

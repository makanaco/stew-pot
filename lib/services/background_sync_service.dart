import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Platform bridge to keep Deep Recipe Sync running in an Android `dataSync`
/// foreground service while the user switches to other apps.
/// Safely no-ops on Web, desktop, iOS, and automated widget tests.
class BackgroundSyncService {
  static const _channel = MethodChannel('com.stewpot.stew_pot/background_sync');

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> startOrUpdate({
    required String title,
    required String text,
    int progress = 0,
    int max = 0,
  }) async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<bool>('startOrUpdate', {
        'title': title,
        'text': text,
        'progress': progress,
        'max': max,
      });
    } catch (_) {
      // Safe no-op in tests or if platform channel is unavailable.
    }
  }

  static Future<void> stop() async {
    if (!_supported) return;
    try {
      await _channel.invokeMethod<bool>('stop');
    } catch (_) {
      // Safe no-op.
    }
  }
}

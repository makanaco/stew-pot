import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import 'recipe_ocr_service_stub.dart'
    if (dart.library.io) 'recipe_ocr_service_io.dart';

/// Privacy-first on-device recipe scanner.
/// Uses the system camera/photo picker (no persistent camera permission needed
/// on Android) and Google ML Kit on-device text recognition on Android/iOS.
class RecipeOcrService {
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS) &&
      isNativeOcrSupportedImpl;

  static Future<String?> pickAndExtractText({
    required ImageSource source,
    ImagePicker? picker,
  }) async {
    if (!isSupported) {
      throw UnsupportedError(
        'Camera scanning is available on the Android and iOS apps. '
        'You can paste written recipe text below to format and save it.',
      );
    }
    final imagePicker = picker ?? ImagePicker();
    final picked = await imagePicker.pickImage(
      source: source,
      maxWidth: 2200,
      maxHeight: 2200,
      imageQuality: 92,
    );
    if (picked == null) return null;
    return extractTextFromImageFileImpl(picked.path);
  }

  static Future<String> extractTextFromFile(String filePath) {
    return extractTextFromImageFileImpl(filePath);
  }
}

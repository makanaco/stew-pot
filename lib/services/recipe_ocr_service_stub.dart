/// Web/unsupported stub — on-device ML Kit OCR is available on Android & iOS.
Future<String> extractTextFromImageFileImpl(String filePath) async {
  throw UnsupportedError(
    'Camera text scanning is available on the Android and iOS apps. '
    'On the web, paste your recipe text below to format and save it.',
  );
}

bool get isNativeOcrSupportedImpl => false;

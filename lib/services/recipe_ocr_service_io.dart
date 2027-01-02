import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

/// On-device OCR via Google ML Kit Text Recognition (Android & iOS).
/// Runs completely locally with zero network requests and zero data uploaded.
Future<String> extractTextFromImageFileImpl(String filePath) async {
  final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
  try {
    final inputImage = InputImage.fromFilePath(filePath);
    final recognized = await recognizer.processImage(inputImage);
    return recognized.text;
  } finally {
    await recognizer.close();
  }
}

bool get isNativeOcrSupportedImpl => true;

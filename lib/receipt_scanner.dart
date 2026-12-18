import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'receipt_parser.dart';

Future<ScannedReceipt> scanReceipt(String imagePath) async {
  final recognizer = TextRecognizer();
  try {
    final result = await recognizer.processImage(
      InputImage.fromFilePath(imagePath),
    );
    return parseReceipt([
      for (final block in result.blocks)
        for (final line in block.lines)
          OcrLine(
            line.text,
            line.boundingBox.left,
            line.boundingBox.top,
            line.boundingBox.bottom,
          ),
    ]);
  } finally {
    await recognizer.close();
  }
}
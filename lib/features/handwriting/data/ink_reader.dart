import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_mlkit_digital_ink_recognition/google_mlkit_digital_ink_recognition.dart'
    as mlkit;

import '../../drawing/domain/stroke.dart';
import '../domain/ink_layout.dart';

enum InkLanguage {
  hindi('हिन्दी', 'hi'),
  english('English', 'en-US');

  const InkLanguage(this.label, this.code);
  final String label;
  final String code;
}

final inkReaderProvider = Provider((ref) => const InkReader());

/// Reads handwriting on the device with Google ML Kit. Only the language file
/// comes from the internet, once.
class InkReader {
  const InkReader();

  static const _downloadLimit = Duration(minutes: 3);

  Future<bool> isReady(InkLanguage language) =>
      mlkit.DigitalInkRecognizerModelManager().isModelDownloaded(language.code);

  Future<void> download(InkLanguage language) async {
    var ok = false;
    try {
      ok = await mlkit.DigitalInkRecognizerModelManager()
          .downloadModel(language.code, isWifiRequired: false)
          .timeout(_downloadLimit, onTimeout: () => false);
    } on PlatformException {
      ok = false;
    }
    if (!ok) {
      throw const FormatException(
        'The language could not be downloaded. Connect to the internet and '
        'try again.',
      );
    }
  }

  Future<String> read(Iterable<Stroke> strokes, InkLanguage language) async {
    final lines = await readLines(strokes, language);
    return lines.map((line) => line.first).join('\n');
  }

  /// Possible readings of each written line, most likely first.
  Future<List<List<String>>> readLines(
    Iterable<Stroke> strokes,
    InkLanguage language,
  ) async {
    final recognizer = mlkit.DigitalInkRecognizer(languageCode: language.code);
    try {
      final lines = <List<String>>[];
      for (final line in splitIntoLines(strokes)) {
        final area = inkBounds(line);
        final candidates = await recognizer.recognize(
          _toInk(line),
          context: mlkit.DigitalInkRecognitionContext(
            preContext: '',
            writingArea: mlkit.WritingArea(
              width: area.width + 1,
              height: area.height + 1,
            ),
          ),
        );
        if (candidates.isNotEmpty) {
          lines.add([for (final candidate in candidates) candidate.text]);
        }
      }
      return lines;
    } finally {
      await recognizer.close();
    }
  }

  static mlkit.Ink _toInk(List<Stroke> line) {
    var time = 0;
    final written = [...line]..sort((a, b) => a.seq.compareTo(b.seq));
    return mlkit.Ink()
      ..strokes = [
        for (final stroke in written)
          mlkit.Stroke()
            ..points = [
              for (final (i, p) in stroke.points.indexed)
                mlkit.StrokePoint(x: p.x, y: p.y, t: time += i == 0 ? 200 : 10),
            ],
      ];
  }
}

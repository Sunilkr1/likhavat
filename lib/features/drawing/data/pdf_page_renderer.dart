import 'package:flutter/services.dart';

/// Renders PDF pages with Android's built-in renderer
/// (see `PdfPagesChannel.kt`).
class PdfPageRenderer {
  const PdfPageRenderer();

  static const _channel = MethodChannel('likhavat/pdf_pages');

  Future<int> pageCount(String path) => _call('pageCount', {'path': path});

  /// JPEG that fits inside [maxWidth] by [maxHeight].
  Future<Uint8List> renderPage(
    String path,
    int index, {
    required int maxWidth,
    required int maxHeight,
  }) => _call('renderPage', {
    'path': path,
    'index': index,
    'maxWidth': maxWidth,
    'maxHeight': maxHeight,
  });

  static Future<T> _call<T>(String method, Map<String, Object> args) async {
    try {
      return (await _channel.invokeMethod<T>(method, args)) as T;
    } on PlatformException catch (error) {
      throw FormatException(switch (error.code) {
        'password' => 'This PDF has a password. Remove it and try again.',
        'memory' => 'This PDF is too large for the tablet to open.',
        _ => 'This file could not be opened as a PDF.',
      });
    }
  }
}

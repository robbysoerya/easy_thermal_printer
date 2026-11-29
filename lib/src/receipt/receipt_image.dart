import 'dart:convert';
import 'dart:typed_data';

import 'collection_style.dart';
import 'receipt_alignment.dart';

class ReceiptImage {
  const ReceiptImage(
    this.base64Data, {
    this.alignment = ReceiptAlignment.center,
    this.width = 200,
  });

  final String base64Data;
  final int width;
  final ReceiptAlignment alignment;

  /// Strips any `data:image/...;base64,` URI prefix.
  static String normalizeBase64(String input) {
    final String trimmed = input.trim();
    final int commaIdx = trimmed.indexOf(',');
    if (trimmed.startsWith('data:') && commaIdx != -1) {
      return trimmed.substring(commaIdx + 1).replaceAll(RegExp(r'\s+'), '');
    }
    return trimmed.replaceAll(RegExp(r'\s+'), '');
  }

  /// Decodes [base64Data] into raw image bytes.
  Uint8List toBytes() => base64.decode(normalizeBase64(base64Data));

  String get content {
    final String alignPrefix = CollectionStyle.fromAlignment(alignment);
    final String normalized = normalizeBase64(base64Data);
    return "$alignPrefix<img width='$width'>$normalized</img>\n";
  }
}

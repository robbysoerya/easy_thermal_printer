import 'receipt_text_size_type.dart';
import 'receipt_text_style_type.dart';

/// Text style configuration for receipt elements.
class ReceiptTextStyle {
  const ReceiptTextStyle({
    this.type = ReceiptTextStyleType.normal,
    this.size = ReceiptTextSizeType.medium,
    this.underline = false,
    this.reverseColor = false,
    this.useSpan = false,
  });

  /// Weight of text (`normal` or `bold`).
  final ReceiptTextStyleType type;

  /// Visual size tier (`small`, `medium`, `large`, `extraLarge`).
  final ReceiptTextSizeType size;

  /// Whether to underline the text.
  final bool underline;

  /// Whether to print white text on a black background.
  final bool reverseColor;

  /// Retained for backwards compatibility with v1.x constructors.
  final bool useSpan;

  /// Tag name used when serializing to DantSu-compatible markup.
  String get textStyleContent {
    switch (type) {
      case ReceiptTextStyleType.normal:
        return 'font';
      case ReceiptTextStyleType.bold:
        return 'b';
    }
  }

  /// Size attribute used when serializing to DantSu-compatible markup.
  String get textSizeContent {
    switch (size) {
      case ReceiptTextSizeType.small:
        return "size='normal'";
      case ReceiptTextSizeType.medium:
        return "size='normal'";
      case ReceiptTextSizeType.large:
        return "size='tall'";
      case ReceiptTextSizeType.extraLarge:
        return "size='big'";
    }
  }
}

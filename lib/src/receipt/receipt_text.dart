import '../extensions/string_extension.dart';
import 'collection_style.dart';
import 'receipt_alignment.dart';
import 'receipt_text_size_type.dart';
import 'receipt_text_style.dart';

class ReceiptText {
  const ReceiptText(
    this.text, {
    this.textStyle = const ReceiptTextStyle(),
    this.alignment = ReceiptAlignment.center,
    this.maxCharactersPerLine = 32,
  });

  final String text;
  final ReceiptTextStyle textStyle;
  final ReceiptAlignment alignment;
  final int maxCharactersPerLine;

  String _formattedLine(String line) {
    final String alignPrefix = CollectionStyle.fromAlignment(alignment);
    final String colorAttr = textStyle.reverseColor ? " color='bg-black'" : '';
    String inner = line;
    if (textStyle.underline) {
      inner = '<u>$inner</u>';
    }
    return '$alignPrefix<${textStyle.textStyleContent} ${textStyle.textSizeContent}$colorAttr>$inner</${textStyle.textStyleContent}>\n';
  }

  String get content {
    final int effectiveMax = textStyle.size == ReceiptTextSizeType.extraLarge
        ? (maxCharactersPerLine ~/ 2).clamp(1, maxCharactersPerLine)
        : maxCharactersPerLine;
    final List<String> multiLines = text.splitByLength(effectiveMax);
    final StringBuffer buffer = StringBuffer();
    for (final String line in multiLines) {
      buffer.write(_formattedLine(line));
    }
    return buffer.toString();
  }
}

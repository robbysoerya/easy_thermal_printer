import 'dart:math' as math;

import '../extensions/string_extension.dart';
import 'receipt_text_style.dart';
import 'receipt_text_style_type.dart';

class ReceiptTextLeftRight {
  const ReceiptTextLeftRight(
    this.leftText,
    this.rightText, {
    this.leftTextStyle = const ReceiptTextStyle(useSpan: true),
    this.rightTextStyle = const ReceiptTextStyle(useSpan: true),
    this.prefixText = '',
    this.prefixTextStyle = const ReceiptTextStyle(useSpan: true),
    this.maxCharLeftText,
    this.maxCharactersPerLine = 32,
  });

  final String leftText;
  final String rightText;
  final ReceiptTextStyle leftTextStyle;
  final ReceiptTextStyle rightTextStyle;
  final String prefixText;
  final ReceiptTextStyle prefixTextStyle;
  final int? maxCharLeftText;
  final int maxCharactersPerLine;

  String _formattedLine(
    String label,
    String text,
    ReceiptTextStyle textStyle, {
    int index = 0,
    bool useNewLine = false,
  }) {
    String working = text;
    if (prefixText.isNotEmpty && label == 'L' && index == 0) {
      if (prefixTextStyle.type == ReceiptTextStyleType.bold) {
        working = '<b>$prefixText</b>$working';
      } else {
        working = '$prefixText$working';
      }
    } else if (prefixText.isNotEmpty && label == 'L') {
      working = '${' ' * prefixText.length}$working';
    }
    if (textStyle.underline && working.isNotEmpty) {
      working = '<u>$working</u>';
    }
    final String colorAttr = textStyle.reverseColor ? " color='bg-black'" : '';
    return '[$label]<${textStyle.textStyleContent} ${textStyle.textSizeContent}$colorAttr>$working</${textStyle.textStyleContent}>${useNewLine ? '\n' : ''}';
  }

  String get content {
    final int leftBudget = (maxCharLeftText != null &&
            maxCharLeftText! > 0 &&
            maxCharLeftText! < maxCharactersPerLine - 1)
        ? maxCharLeftText!
        : (maxCharactersPerLine ~/ 2);
    final int rightBudget = math.max(1, maxCharactersPerLine - leftBudget - 1);

    final List<String> leftLines = leftText.splitByLength(
      leftBudget,
      numSpace: prefixText.length,
    );
    final List<String> rightLines = rightText.splitByLength(rightBudget);
    final int maxLines = math.max(leftLines.length, rightLines.length);

    final StringBuffer buffer = StringBuffer();
    for (int i = 0; i < maxLines; i++) {
      final String left = i < leftLines.length ? leftLines[i] : '';
      final String right = i < rightLines.length ? rightLines[i] : '';
      buffer
        ..write(_formattedLine('L', left, leftTextStyle, index: i))
        ..write(
          _formattedLine('R', right, rightTextStyle, useNewLine: true),
        );
    }
    return buffer.toString();
  }
}

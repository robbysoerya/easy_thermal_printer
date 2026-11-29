import 'dart:typed_data';

import 'receipt_alignment.dart';
import 'receipt_barcode_type.dart';
import 'receipt_text_size_type.dart';
import 'receipt_text_style.dart';
import 'receipt_text_style_type.dart';

/// Weighted column definition for [ReceiptSectionText.addRow].
class ReceiptColumn {
  const ReceiptColumn(
    this.text, {
    this.weight = 1,
    this.alignment = ReceiptAlignment.left,
    this.style = ReceiptTextStyleType.normal,
    this.size = ReceiptTextSizeType.medium,
    this.underline = false,
  }) : assert(weight > 0, 'Column weight must be greater than zero.');

  final String text;
  final int weight;
  final ReceiptAlignment alignment;
  final ReceiptTextStyleType style;
  final ReceiptTextSizeType size;
  final bool underline;
}

/// Base AST node representing a logical element in a thermal receipt.
sealed class ReceiptNode {
  const ReceiptNode();
}

/// Single-column aligned text block.
final class ReceiptTextNode extends ReceiptNode {
  const ReceiptTextNode({
    required this.text,
    this.alignment = ReceiptAlignment.center,
    this.textStyle = const ReceiptTextStyle(),
  });

  final String text;
  final ReceiptAlignment alignment;
  final ReceiptTextStyle textStyle;
}

/// Two-column key/value row with automatic word wrapping.
final class ReceiptLeftRightNode extends ReceiptNode {
  const ReceiptLeftRightNode({
    required this.leftText,
    required this.rightText,
    this.prefixText = '',
    this.leftStyle = const ReceiptTextStyle(useSpan: true),
    this.rightStyle = const ReceiptTextStyle(useSpan: true),
    this.prefixStyle = const ReceiptTextStyle(useSpan: true),
    this.maxCharLeftText,
  });

  final String leftText;
  final String rightText;
  final String prefixText;
  final ReceiptTextStyle leftStyle;
  final ReceiptTextStyle rightStyle;
  final ReceiptTextStyle prefixStyle;
  final int? maxCharLeftText;
}

/// Multi-column proportional row.
final class ReceiptRowNode extends ReceiptNode {
  const ReceiptRowNode(this.columns);

  final List<ReceiptColumn> columns;
}

/// Empty line feed(s) or horizontal dashed divider(s).
final class ReceiptSpacerNode extends ReceiptNode {
  const ReceiptSpacerNode({
    this.count = 1,
    this.useDashed = false,
  });

  final int count;
  final bool useDashed;
}

/// Exact vertical spacing in printer dots / pixels.
final class ReceiptPixelSpaceNode extends ReceiptNode {
  const ReceiptPixelSpaceNode({
    required this.pixels,
  }) : assert(pixels > 0, 'Pixels must be greater than zero.');

  final int pixels;
}

/// Embedded PNG/JPEG/BMP raster image.
final class ReceiptImageNode extends ReceiptNode {
  const ReceiptImageNode({
    required this.bytes,
    this.width = 200,
    this.alignment = ReceiptAlignment.center,
  });

  final Uint8List bytes;
  final int width;
  final ReceiptAlignment alignment;
}

/// QR code symbol.
final class ReceiptQRNode extends ReceiptNode {
  const ReceiptQRNode({
    required this.data,
    this.size = 200,
    this.alignment = ReceiptAlignment.center,
  });

  final String data;
  final int size;
  final ReceiptAlignment alignment;
}

/// 1D barcode symbol.
final class ReceiptBarcodeNode extends ReceiptNode {
  const ReceiptBarcodeNode({
    required this.data,
    this.type = ReceiptBarcodeType.code128,
    this.widthPx,
    this.heightPx = 70,
    this.alignment = ReceiptAlignment.center,
    this.showText = true,
  });

  final String data;
  final ReceiptBarcodeType type;
  final int? widthPx;
  final int heightPx;
  final ReceiptAlignment alignment;
  final bool showText;
}

/// Paper cut command within a receipt flow.
final class ReceiptCutNode extends ReceiptNode {
  const ReceiptCutNode({this.fullCut = false});

  final bool fullCut;
}

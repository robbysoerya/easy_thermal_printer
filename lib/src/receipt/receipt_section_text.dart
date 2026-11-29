import 'dart:convert';
import 'dart:typed_data';

import 'collection_style.dart';
import 'receipt_alignment.dart';
import 'receipt_barcode.dart';
import 'receipt_barcode_type.dart';
import 'receipt_image.dart';
import 'receipt_line.dart';
import 'receipt_node.dart';
import 'receipt_pixel_space.dart';
import 'receipt_qr.dart';
import 'receipt_text.dart';
import 'receipt_text_left_right.dart';
import 'receipt_text_size_type.dart';
import 'receipt_text_style.dart';
import 'receipt_text_style_type.dart';

/// Fluent builder representing a structured thermal receipt document.
///
/// Stores typed [ReceiptNode] elements that can be rendered directly to
/// ESC/POS command bytes (via [EscPosReceiptRenderer]) or HTML preview
/// markup (via [HtmlConverter.convertReceipt]).
class ReceiptSectionText {
  ReceiptSectionText() : _nodes = <ReceiptNode>[];

  ReceiptSectionText._(List<ReceiptNode> nodes)
      : _nodes = List<ReceiptNode>.of(nodes);

  final List<ReceiptNode> _nodes;

  /// Read-only list of typed receipt AST nodes.
  List<ReceiptNode> get nodes => List<ReceiptNode>.unmodifiable(_nodes);

  /// Number of logical elements added to this receipt.
  int get contentLength => _nodes.length;

  /// Whether the receipt contains no elements.
  bool get isEmpty => _nodes.isEmpty;

  /// Whether the receipt contains at least one element.
  bool get isNotEmpty => _nodes.isNotEmpty;

  /// Returns a sub-section containing nodes from [start] to [end].
  ReceiptSectionText getSection([int start = 0, int? end]) {
    if (_nodes.isEmpty || start >= _nodes.length) {
      return ReceiptSectionText();
    }
    final int safeStart = start.clamp(0, _nodes.length);
    final int safeEnd = (end ?? _nodes.length).clamp(safeStart, _nodes.length);
    return ReceiptSectionText._(_nodes.sublist(safeStart, safeEnd));
  }

  /// Serializes the receipt (or slice `[start, end)`) into DantSu-compatible
  /// tagged markup.
  String getContent([
    int start = 0,
    int? end,
    int charactersPerLine = 32,
  ]) {
    if (_nodes.isEmpty || start >= _nodes.length) return '';
    final int safeStart = start.clamp(0, _nodes.length);
    final int safeEnd = (end ?? _nodes.length).clamp(safeStart, _nodes.length);
    final StringBuffer buffer = StringBuffer();

    for (final ReceiptNode node in _nodes.sublist(safeStart, safeEnd)) {
      buffer.write(_serializeNode(node, charactersPerLine: charactersPerLine));
    }
    return buffer.toString();
  }

  /// Appends a raw [ReceiptNode] directly.
  ReceiptSectionText addNode(ReceiptNode node) {
    _nodes.add(node);
    return this;
  }

  /// Adds a single-column aligned text line (with automatic word wrapping).
  ReceiptSectionText addText(
    String text, {
    ReceiptAlignment alignment = ReceiptAlignment.center,
    ReceiptTextStyleType style = ReceiptTextStyleType.normal,
    ReceiptTextSizeType size = ReceiptTextSizeType.medium,
    bool underline = false,
    bool reverseColor = false,
  }) {
    _nodes.add(
      ReceiptTextNode(
        text: text,
        alignment: alignment,
        textStyle: ReceiptTextStyle(
          type: style,
          size: size,
          underline: underline,
          reverseColor: reverseColor,
        ),
      ),
    );
    return this;
  }

  /// Adds a left/right key-value row with automatic multi-line wrapping.
  ReceiptSectionText addLeftRightText(
    String leftText,
    String rightText, {
    String prefixText = '',
    ReceiptTextStyleType leftStyle = ReceiptTextStyleType.normal,
    ReceiptTextStyleType rightStyle = ReceiptTextStyleType.normal,
    ReceiptTextSizeType leftSize = ReceiptTextSizeType.medium,
    ReceiptTextSizeType rightSize = ReceiptTextSizeType.medium,
    ReceiptTextStyleType prefixTextStyle = ReceiptTextStyleType.normal,
    bool leftUnderline = false,
    bool rightUnderline = false,
    int? maxCharLeftText,
  }) {
    _nodes.add(
      ReceiptLeftRightNode(
        leftText: leftText,
        rightText: rightText,
        prefixText: prefixText,
        maxCharLeftText: maxCharLeftText,
        leftStyle: ReceiptTextStyle(
          type: leftStyle,
          size: leftSize,
          underline: leftUnderline,
          useSpan: true,
        ),
        rightStyle: ReceiptTextStyle(
          type: rightStyle,
          size: rightSize,
          underline: rightUnderline,
          useSpan: true,
        ),
        prefixStyle: ReceiptTextStyle(
          type: prefixTextStyle,
          size: leftSize,
          useSpan: true,
        ),
      ),
    );
    return this;
  }

  /// Adds a multi-column weighted row (e.g. Qty / Item / Subtotal).
  ReceiptSectionText addRow(List<ReceiptColumn> columns) {
    if (columns.isNotEmpty) {
      _nodes.add(ReceiptRowNode(List<ReceiptColumn>.unmodifiable(columns)));
    }
    return this;
  }

  /// Adds blank line(s) or horizontal dashed divider(s).
  ReceiptSectionText addSpacer({int count = 1, bool useDashed = false}) {
    if (count > 0) {
      _nodes.add(ReceiptSpacerNode(count: count, useDashed: useDashed));
    }
    return this;
  }

  /// Adds exact vertical dot/pixel spacing (`ESC J` on paper, `div` height in HTML).
  ReceiptSectionText addSpacerPx([int pixels = 16]) {
    if (pixels > 0) {
      _nodes.add(ReceiptPixelSpaceNode(pixels: pixels));
    }
    return this;
  }

  /// Adds a base64-encoded PNG/JPEG image.
  ReceiptSectionText addImage(
    String base64Image, {
    int width = 200,
    ReceiptAlignment alignment = ReceiptAlignment.center,
  }) {
    final Uint8List decoded =
        base64.decode(ReceiptImage.normalizeBase64(base64Image));
    return addImageBytes(decoded, width: width, alignment: alignment);
  }

  /// Adds raw PNG/JPEG image [bytes] without base64 round-tripping.
  ReceiptSectionText addImageBytes(
    Uint8List bytes, {
    int width = 200,
    ReceiptAlignment alignment = ReceiptAlignment.center,
  }) {
    _nodes.add(
      ReceiptImageNode(
        bytes: Uint8List.fromList(bytes),
        width: width,
        alignment: alignment,
      ),
    );
    return this;
  }

  /// Adds a QR code of [size] dots/pixels (defaults to `200`).
  ReceiptSectionText addQR(
    String data, {
    int size = 200,
    ReceiptAlignment alignment = ReceiptAlignment.center,
  }) {
    _nodes.add(
      ReceiptQRNode(
        data: data,
        size: size,
        alignment: alignment,
      ),
    );
    return this;
  }

  /// Adds a 1D barcode.
  ///
  /// When [size] (target width in dots/pixels) is omitted, the barcode
  /// automatically scales to ~70% of the printable paper width.
  ReceiptSectionText addBarcode(
    String data, {
    int? size,
    int height = 70,
    ReceiptBarcodeType type = ReceiptBarcodeType.code128,
    ReceiptAlignment alignment = ReceiptAlignment.center,
    bool showText = true,
  }) {
    _nodes.add(
      ReceiptBarcodeNode(
        data: data,
        type: type,
        widthPx: size,
        heightPx: height,
        alignment: alignment,
        showText: showText,
      ),
    );
    return this;
  }

  /// Appends an inline paper cut command.
  ReceiptSectionText addCut({bool fullCut = false}) {
    _nodes.add(ReceiptCutNode(fullCut: fullCut));
    return this;
  }

  static String _serializeNode(
    ReceiptNode node, {
    required int charactersPerLine,
  }) {
    switch (node) {
      case ReceiptTextNode():
        return ReceiptText(
          node.text,
          textStyle: node.textStyle,
          alignment: node.alignment,
          maxCharactersPerLine: charactersPerLine,
        ).content;
      case ReceiptLeftRightNode():
        return ReceiptTextLeftRight(
          node.leftText,
          node.rightText,
          leftTextStyle: node.leftStyle,
          rightTextStyle: node.rightStyle,
          prefixText: node.prefixText,
          prefixTextStyle: node.prefixStyle,
          maxCharLeftText: node.maxCharLeftText,
          maxCharactersPerLine: charactersPerLine,
        ).content;
      case ReceiptRowNode():
        final StringBuffer rowBuf = StringBuffer();
        for (final ReceiptColumn col in node.columns) {
          final String alignTag = CollectionStyle.fromAlignment(col.alignment);
          final ReceiptTextStyle colStyle = ReceiptTextStyle(
            type: col.style,
            size: col.size,
            underline: col.underline,
          );
          String cell = col.text;
          if (col.underline && cell.isNotEmpty) {
            cell = '<u>$cell</u>';
          }
          rowBuf.write(
            '$alignTag<${colStyle.textStyleContent} ${colStyle.textSizeContent}>$cell</${colStyle.textStyleContent}>',
          );
        }
        rowBuf.writeln();
        return rowBuf.toString();
      case ReceiptSpacerNode():
        return ReceiptLine(
          count: node.count,
          useDashed: node.useDashed,
          charactersPerLine: charactersPerLine,
        ).content;
      case ReceiptPixelSpaceNode():
        return ReceiptPixelSpace(pixels: node.pixels).content;
      case ReceiptImageNode():
        return ReceiptImage(
          base64.encode(node.bytes),
          width: node.width,
          alignment: node.alignment,
        ).content;
      case ReceiptQRNode():
        return ReceiptQR(
          node.data,
          size: node.size,
          alignment: node.alignment,
        ).content;
      case ReceiptBarcodeNode():
        return ReceiptBarcode(
          node.data,
          size: node.widthPx,
          heightPx: node.heightPx,
          type: node.type,
          alignment: node.alignment,
          showText: node.showText,
        ).content;
      case ReceiptCutNode():
        return '[C]<cut></cut>\n';
    }
  }
}

import 'dart:math' as math;
import 'dart:typed_data';

import '../barcode/barcodes.dart';
import '../connection/device_connection.dart';
import '../esc_pos_charset_encoding.dart';
import '../esc_pos_printer_commands.dart';
import '../esc_pos_printer_size.dart';
import '../extensions/string_extension.dart';
import 'receipt_alignment.dart';
import 'receipt_barcode_type.dart';
import 'receipt_node.dart';
import 'receipt_text_size_type.dart';
import 'receipt_text_style.dart';
import 'receipt_text_style_type.dart';

/// Renders typed [ReceiptNode] lists directly into ESC/POS command bytes
/// without intermediate string serialization or regex parsing.
class EscPosReceiptRenderer {
  const EscPosReceiptRenderer._();

  /// Renders [nodes] into a complete ESC/POS payload.
  static Future<Uint8List> render(
    List<ReceiptNode> nodes, {
    required EscPosPrinterSize printerSize,
    EscPosCharsetEncoding? charsetEncoding,
    int feedCount = 0,
    int feedDots = 0,
    bool useCut = false,
    bool fullCut = false,
    bool useRaster = true,
    bool ditherImages = false,
    bool openDrawer = false,
  }) async {
    final DeviceConnection connection = DeviceConnection();
    final EscPosPrinterCommands commands = EscPosPrinterCommands(
      connection,
      charsetEncoding,
    )..reset();

    for (final ReceiptNode node in nodes) {
      switch (node) {
        case ReceiptTextNode():
          _renderTextNode(commands, printerSize, node);
        case ReceiptLeftRightNode():
          _renderLeftRightNode(commands, printerSize, node);
        case ReceiptRowNode():
          _renderRowNode(commands, printerSize, node);
        case ReceiptSpacerNode():
          _renderSpacerNode(commands, printerSize, node);
        case ReceiptPixelSpaceNode():
          commands.feedDots(node.pixels);
        case ReceiptImageNode():
          await _renderImageNode(
            commands,
            printerSize,
            node,
            useRaster: useRaster,
            dither: ditherImages,
          );
        case ReceiptQRNode():
          _renderQRNode(
            commands,
            printerSize,
            node,
            useRaster: useRaster,
          );
        case ReceiptBarcodeNode():
          _renderBarcodeNode(commands, printerSize, node);
        case ReceiptCutNode():
          commands
            ..feedLines(2)
            ..cutPaper(fullCut: node.fullCut);
      }
    }

    if (feedDots > 0) {
      commands.feedDots(feedDots);
    }
    if (feedCount > 0) {
      commands.feedLines(feedCount);
    }
    if (useCut) {
      commands.cutPaper(fullCut: fullCut);
    }
    if (openDrawer) {
      commands.openCashBox();
    }

    return connection.toBytes();
  }

  static List<int> _alignBytes(ReceiptAlignment alignment) {
    switch (alignment) {
      case ReceiptAlignment.left:
        return EscPosPrinterCommands.textAlignLeft;
      case ReceiptAlignment.center:
        return EscPosPrinterCommands.textAlignCenter;
      case ReceiptAlignment.right:
        return EscPosPrinterCommands.textAlignRight;
    }
  }

  static List<int> _fontForSize(ReceiptTextSizeType size) {
    return size == ReceiptTextSizeType.small
        ? EscPosPrinterCommands.fontB
        : EscPosPrinterCommands.fontA;
  }

  static List<int> _escPosSize(ReceiptTextSizeType size) {
    switch (size) {
      case ReceiptTextSizeType.small:
      case ReceiptTextSizeType.medium:
        return EscPosPrinterCommands.textSizeNormal;
      case ReceiptTextSizeType.large:
        return EscPosPrinterCommands.textSizeDoubleHeight;
      case ReceiptTextSizeType.extraLarge:
        return EscPosPrinterCommands.textSizeBig;
    }
  }

  static int _effectiveCharsPerLine(
    EscPosPrinterSize printerSize,
    ReceiptTextSizeType size,
  ) {
    final int base = printerSize.charactersPerLine;
    switch (size) {
      case ReceiptTextSizeType.small:
        // Font B is 9 dots wide vs Font A 12 dots wide (~4/3 capacity).
        return (base * 4) ~/ 3;
      case ReceiptTextSizeType.medium:
      case ReceiptTextSizeType.large:
        return base;
      case ReceiptTextSizeType.extraLarge:
        return math.max(1, base ~/ 2);
    }
  }

  static void _writeStyledSpan(
    EscPosPrinterCommands commands,
    String text,
    ReceiptTextStyle style,
  ) {
    commands.printText(
      text,
      _escPosSize(style.size),
      EscPosPrinterCommands.textColorBlack,
      style.reverseColor
          ? EscPosPrinterCommands.textColorReverseOn
          : EscPosPrinterCommands.textColorReverseOff,
      style.type == ReceiptTextStyleType.bold
          ? EscPosPrinterCommands.textWeightBold
          : EscPosPrinterCommands.textWeightNormal,
      style.underline
          ? EscPosPrinterCommands.textUnderLineOn
          : EscPosPrinterCommands.textUnderlineOff,
      EscPosPrinterCommands.textDoubleStrikeOff,
      _fontForSize(style.size),
    );
  }

  static void _renderTextNode(
    EscPosPrinterCommands commands,
    EscPosPrinterSize printerSize,
    ReceiptTextNode node,
  ) {
    final int maxChars =
        _effectiveCharsPerLine(printerSize, node.textStyle.size);
    final List<String> lines = node.text.splitByLength(maxChars);

    commands.setAlign(_alignBytes(node.alignment));
    for (final String line in lines) {
      _writeStyledSpan(commands, line, node.textStyle);
      commands.newLine();
    }
    commands.setAlign(EscPosPrinterCommands.textAlignLeft);
  }

  static void _renderLeftRightNode(
    EscPosPrinterCommands commands,
    EscPosPrinterSize printerSize,
    ReceiptLeftRightNode node,
  ) {
    // Use the wider of the two column sizes to compute available columns safely.
    final bool hasExtraLarge =
        node.leftStyle.size == ReceiptTextSizeType.extraLarge ||
            node.rightStyle.size == ReceiptTextSizeType.extraLarge;
    final int totalWidth = hasExtraLarge
        ? math.max(2, printerSize.charactersPerLine ~/ 2)
        : printerSize.charactersPerLine;

    final int leftWidth = (node.maxCharLeftText != null &&
            node.maxCharLeftText! > 0 &&
            node.maxCharLeftText! < totalWidth - 1)
        ? node.maxCharLeftText!
        : (totalWidth ~/ 2);
    final int rightWidth = math.max(1, totalWidth - leftWidth - 1);

    final List<String> leftLines = node.leftText.splitByLength(
      leftWidth,
      numSpace: node.prefixText.length,
    );
    final List<String> rightLines = node.rightText.splitByLength(rightWidth);
    final int lineCount = math.max(leftLines.length, rightLines.length);

    commands.setAlign(EscPosPrinterCommands.textAlignLeft);

    for (int i = 0; i < lineCount; i++) {
      final String rawLeft = i < leftLines.length ? leftLines[i] : '';
      final String rawRight = i < rightLines.length ? rightLines[i] : '';

      int printedLeftChars = 0;
      if (node.prefixText.isNotEmpty) {
        if (i == 0) {
          _writeStyledSpan(
            commands,
            node.prefixText,
            ReceiptTextStyle(
              type: node.prefixStyle.type,
              size: hasExtraLarge
                  ? ReceiptTextSizeType.extraLarge
                  : ReceiptTextSizeType.medium,
            ),
          );
        } else {
          _writeStyledSpan(
            commands,
            ' ' * node.prefixText.length,
            const ReceiptTextStyle(),
          );
        }
        printedLeftChars += node.prefixText.length;
      }

      if (rawLeft.isNotEmpty) {
        _writeStyledSpan(
          commands,
          rawLeft,
          ReceiptTextStyle(
            type: node.leftStyle.type,
            size: hasExtraLarge
                ? ReceiptTextSizeType.extraLarge
                : (node.leftStyle.size == ReceiptTextSizeType.large
                    ? ReceiptTextSizeType.large
                    : ReceiptTextSizeType.medium),
            underline: node.leftStyle.underline,
            reverseColor: node.leftStyle.reverseColor,
          ),
        );
        printedLeftChars += rawLeft.length;
      }

      final int gap =
          math.max(1, totalWidth - printedLeftChars - rawRight.length);
      _writeStyledSpan(commands, ' ' * gap, const ReceiptTextStyle());

      if (rawRight.isNotEmpty) {
        _writeStyledSpan(
          commands,
          rawRight,
          ReceiptTextStyle(
            type: node.rightStyle.type,
            size: hasExtraLarge
                ? ReceiptTextSizeType.extraLarge
                : (node.rightStyle.size == ReceiptTextSizeType.large
                    ? ReceiptTextSizeType.large
                    : ReceiptTextSizeType.medium),
            underline: node.rightStyle.underline,
            reverseColor: node.rightStyle.reverseColor,
          ),
        );
      }

      commands.newLine();
    }
  }

  static void _renderRowNode(
    EscPosPrinterCommands commands,
    EscPosPrinterSize printerSize,
    ReceiptRowNode node,
  ) {
    if (node.columns.isEmpty) return;

    final int totalChars = printerSize.charactersPerLine;
    final int totalWeight = node.columns.fold<int>(
      0,
      (int sum, ReceiptColumn col) => sum + col.weight,
    );

    final List<int> widths = List<int>.filled(node.columns.length, 1);
    int allocated = 0;
    for (int i = 0; i < node.columns.length; i++) {
      if (i == node.columns.length - 1) {
        widths[i] = math.max(1, totalChars - allocated);
      } else {
        final int w = math.max(
          1,
          (totalChars * node.columns[i].weight / totalWeight).floor(),
        );
        widths[i] = w;
        allocated += w;
      }
    }

    final List<List<String>> wrappedColumns = <List<String>>[
      for (int i = 0; i < node.columns.length; i++)
        node.columns[i].text.splitByLength(widths[i]),
    ];
    final int maxLines = wrappedColumns.fold<int>(
      0,
      (int m, List<String> lines) => math.max(m, lines.length),
    );

    commands.setAlign(EscPosPrinterCommands.textAlignLeft);

    for (int row = 0; row < maxLines; row++) {
      for (int c = 0; c < node.columns.length; c++) {
        final ReceiptColumn col = node.columns[c];
        final int colWidth = widths[c];
        final String cell =
            row < wrappedColumns[c].length ? wrappedColumns[c][row] : '';
        final int padTotal = math.max(0, colWidth - cell.length);

        int leftPad = 0;
        int rightPad = 0;
        switch (col.alignment) {
          case ReceiptAlignment.left:
            rightPad = padTotal;
          case ReceiptAlignment.right:
            leftPad = padTotal;
          case ReceiptAlignment.center:
            leftPad = padTotal ~/ 2;
            rightPad = padTotal - leftPad;
        }

        if (leftPad > 0) {
          _writeStyledSpan(commands, ' ' * leftPad, const ReceiptTextStyle());
        }
        if (cell.isNotEmpty) {
          _writeStyledSpan(
            commands,
            cell,
            ReceiptTextStyle(
              type: col.style,
              size: col.size == ReceiptTextSizeType.large
                  ? ReceiptTextSizeType.large
                  : ReceiptTextSizeType.medium,
              underline: col.underline,
            ),
          );
        }
        if (rightPad > 0) {
          _writeStyledSpan(commands, ' ' * rightPad, const ReceiptTextStyle());
        }
      }
      commands.newLine();
    }
  }

  static void _renderSpacerNode(
    EscPosPrinterCommands commands,
    EscPosPrinterSize printerSize,
    ReceiptSpacerNode node,
  ) {
    if (node.count <= 0) return;
    if (!node.useDashed) {
      commands.feedLines(node.count);
      return;
    }

    final String divider = '-' * printerSize.charactersPerLine;
    commands.setAlign(EscPosPrinterCommands.textAlignCenter);
    for (int i = 0; i < node.count; i++) {
      _writeStyledSpan(commands, divider, const ReceiptTextStyle());
      commands.newLine();
    }
    commands.setAlign(EscPosPrinterCommands.textAlignLeft);
  }

  static Future<void> _renderImageNode(
    EscPosPrinterCommands commands,
    EscPosPrinterSize printerSize,
    ReceiptImageNode node, {
    required bool useRaster,
    required bool dither,
  }) async {
    final Uint8List imageCommands =
        await EscPosPrinterCommands.encodeImageBytesAsync(
      node.bytes,
      maxWidthPx: printerSize.printerWidthPx,
      targetWidthPx: node.width > 0 ? node.width : null,
      useRaster: useRaster,
      dither: dither,
    );

    commands
      ..setAlign(_alignBytes(node.alignment))
      ..printImage(imageCommands)
      ..setAlign(EscPosPrinterCommands.textAlignLeft);
  }

  static void _renderQRNode(
    EscPosPrinterCommands commands,
    EscPosPrinterSize printerSize,
    ReceiptQRNode node, {
    required bool useRaster,
  }) {
    final int clampedPx =
        node.size.clamp(48, math.min(384, printerSize.printerWidthPx));
    final Uint8List qrBytes = EscPosPrinterCommands.convertQRCodeToBytes(
      node.data,
      clampedPx,
      useRaster: useRaster,
    );
    commands
      ..setAlign(_alignBytes(node.alignment))
      ..printImage(qrBytes)
      ..setAlign(EscPosPrinterCommands.textAlignLeft);
  }

  static void _renderBarcodeNode(
    EscPosPrinterCommands commands,
    EscPosPrinterSize printerSize,
    ReceiptBarcodeNode node,
  ) {
    final double widthMM = (node.widthPx != null && node.widthPx! > 0)
        ? printerSize.pxToMM(node.widthPx!)
        : 0.0;
    final double heightMM =
        math.max(8.0, printerSize.pxToMM(math.max(24, node.heightPx)));
    final int textPos = node.showText
        ? EscPosPrinterCommands.barcodeTextPositionBelow
        : EscPosPrinterCommands.barcodeTextPositionNone;

    final Barcode barcode;
    switch (node.type) {
      case ReceiptBarcodeType.code128:
        barcode =
            Barcode128(printerSize, node.data, widthMM, heightMM, textPos);
      case ReceiptBarcodeType.ean13:
        barcode =
            BarcodeEAN13(printerSize, node.data, widthMM, heightMM, textPos);
      case ReceiptBarcodeType.ean8:
        barcode =
            BarcodeEAN8(printerSize, node.data, widthMM, heightMM, textPos);
      case ReceiptBarcodeType.upcA:
        barcode =
            BarcodeUPCA(printerSize, node.data, widthMM, heightMM, textPos);
      case ReceiptBarcodeType.upcE:
        barcode =
            BarcodeUPCE(printerSize, node.data, widthMM, heightMM, textPos);
    }

    commands
      ..setAlign(_alignBytes(node.alignment))
      ..printBarcode(barcode)
      ..newLine()
      ..setAlign(EscPosPrinterCommands.textAlignLeft);
  }
}

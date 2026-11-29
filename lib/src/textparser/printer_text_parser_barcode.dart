import 'dart:collection';

import '../barcode/barcodes.dart';
import '../esc_pos_printer.dart';
import '../esc_pos_printer_commands.dart';
import '../exceptions/esc_pos_parser_exception.dart';
import 'printer_text_parser.dart';
import 'printer_text_parser_column.dart';
import 'printer_text_parser_element.dart';

class PrinterTextParserBarcode implements PrinterTextParserElement {
  PrinterTextParserBarcode(
    PrinterTextParserColumn printerTextParserColumn,
    String textAlign,
    HashMap<String, String> barcodeAttributes,
    String code,
  ) {
    final EscPosPrinter printer =
        printerTextParserColumn.getLine.getTextParser.getPrinter;
    final String trimmedCode = code.trim();

    _align = switch (textAlign) {
      PrinterTextParser.tagsAlignCenter =>
        EscPosPrinterCommands.textAlignCenter,
      PrinterTextParser.tagsAlignRight => EscPosPrinterCommands.textAlignRight,
      _ => EscPosPrinterCommands.textAlignLeft,
    };

    _length = printer.charactersPerLine;

    double height = 10.0;
    if (barcodeAttributes.containsKey(PrinterTextParser.attrBarcodeHeight)) {
      final String? rawHeight =
          barcodeAttributes[PrinterTextParser.attrBarcodeHeight];
      if (rawHeight == null) {
        throw const EscPosParserException(
          'Invalid barcode attribute: ${PrinterTextParser.attrBarcodeHeight}',
        );
      }
      try {
        height = double.parse(rawHeight);
      } on FormatException catch (error) {
        throw EscPosParserException(
          'Invalid barcode ${PrinterTextParser.attrBarcodeHeight} value',
          cause: error,
        );
      }
    }

    double width = 0.0;
    if (barcodeAttributes.containsKey(PrinterTextParser.attrBarcodeWidth)) {
      final String? rawWidth =
          barcodeAttributes[PrinterTextParser.attrBarcodeWidth];
      if (rawWidth == null) {
        throw const EscPosParserException(
          'Invalid barcode attribute: ${PrinterTextParser.attrBarcodeWidth}',
        );
      }
      try {
        width = double.parse(rawWidth);
      } on FormatException catch (error) {
        throw EscPosParserException(
          'Invalid barcode ${PrinterTextParser.attrBarcodeWidth} value',
          cause: error,
        );
      }
    }

    int textPosition = EscPosPrinterCommands.barcodeTextPositionBelow;
    if (barcodeAttributes
        .containsKey(PrinterTextParser.attrBarcodeTextPosition)) {
      final String? rawPos =
          barcodeAttributes[PrinterTextParser.attrBarcodeTextPosition];
      if (rawPos == null) {
        throw const EscPosParserException(
          'Invalid barcode attribute: ${PrinterTextParser.attrBarcodeTextPosition}',
        );
      }
      switch (rawPos) {
        case PrinterTextParser.attrBarcodeTextPositionNone:
          textPosition = EscPosPrinterCommands.barcodeTextPositionNone;
        case PrinterTextParser.attrBarcodeTextPositionAbove:
          textPosition = EscPosPrinterCommands.barcodeTextPositionAbove;
      }
    }

    String barcodeType = PrinterTextParser.attrBarcodeTypeEAN13;
    if (barcodeAttributes.containsKey(PrinterTextParser.attrBarcodeType)) {
      final String? rawType =
          barcodeAttributes[PrinterTextParser.attrBarcodeType];
      if (rawType == null) {
        throw const EscPosParserException(
          'Invalid barcode attribute: ${PrinterTextParser.attrBarcodeType}',
        );
      }
      barcodeType = rawType;
    }

    switch (barcodeType) {
      case PrinterTextParser.attrBarcodeTypeEAN8:
        _barcode =
            BarcodeEAN8(printer, trimmedCode, width, height, textPosition);
      case PrinterTextParser.attrBarcodeTypeEAN13:
        _barcode =
            BarcodeEAN13(printer, trimmedCode, width, height, textPosition);
      case PrinterTextParser.attrBarcodeTypeUPCA:
        _barcode =
            BarcodeUPCA(printer, trimmedCode, width, height, textPosition);
      case PrinterTextParser.attrBarcodeTypeUPCE:
        _barcode =
            BarcodeUPCE(printer, trimmedCode, width, height, textPosition);
      case PrinterTextParser.attrBarcodeType128:
        _barcode =
            Barcode128(printer, trimmedCode, width, height, textPosition);
      default:
        throw const EscPosParserException(
          'Invalid barcode attribute: ${PrinterTextParser.attrBarcodeType}',
        );
    }
  }

  Barcode? _barcode;
  int? _length;
  late final List<int> _align;

  @override
  int length() => _length ?? 0;

  @override
  PrinterTextParserBarcode print(EscPosPrinterCommands printerSocket) {
    printerSocket
      ..setAlign(_align)
      ..printBarcode(_barcode)
      ..newLine()
      ..setAlign(EscPosPrinterCommands.textAlignLeft);
    return this;
  }
}

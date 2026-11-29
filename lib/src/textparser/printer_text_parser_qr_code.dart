import 'dart:collection';
import 'dart:typed_data';

import '../esc_pos_printer.dart';
import '../esc_pos_printer_commands.dart';
import '../exceptions/esc_pos_parser_exception.dart';
import 'printer_text_parser.dart';
import 'printer_text_parser_column.dart';
import 'printer_text_parser_img.dart';

class PrinterTextParserQRCode extends PrinterTextParserImg {
  PrinterTextParserQRCode(
    super.printerTextParserColumn,
    super.textAlign,
    super.qrCodeAttributes,
    String data,
  ) : super(
          bytes: _initConstructor(
            printerTextParserColumn,
            qrCodeAttributes,
            data,
          ),
        );

  static Uint8List _initConstructor(
    PrinterTextParserColumn printerTextParserColumn,
    HashMap<String, String> qrCodeAttributes,
    String data,
  ) {
    final EscPosPrinter printer =
        printerTextParserColumn.getLine.getTextParser.getPrinter;
    final String trimmed = data.trim();

    int size = printer.mmToPx(20);
    if (qrCodeAttributes.containsKey(PrinterTextParser.attrQRCodeSize)) {
      final String? qrCodeAttribute =
          qrCodeAttributes[PrinterTextParser.attrQRCodeSize];
      if (qrCodeAttribute == null) {
        throw const EscPosParserException(
          'Invalid QR code attribute: ${PrinterTextParser.attrQRCodeSize}',
        );
      }
      try {
        size = printer.mmToPx(double.parse(qrCodeAttribute));
      } on FormatException catch (error) {
        throw EscPosParserException(
          'Invalid QR code ${PrinterTextParser.attrQRCodeSize} value',
          cause: error,
        );
      }
    }

    return EscPosPrinterCommands.convertQRCodeToBytes(trimmed, size);
  }
}

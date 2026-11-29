import 'dart:typed_data';

import '../connection/device_connection.dart';
import '../esc_pos_charset_encoding.dart';
import '../esc_pos_printer.dart';
import '../esc_pos_printer_size.dart';

/// Queues formatted receipt markup blocks and compiles them into ESC/POS bytes.
class AsyncEscPosPrinter extends EscPosPrinterSize {
  AsyncEscPosPrinter(
    this.printerConnection,
    int printerDpi,
    double printerWidthMM,
    int printerNbrCharactersPerLine, {
    this.charsetEncoding,
  }) : super(printerDpi, printerWidthMM, printerNbrCharactersPerLine);

  final DeviceConnection printerConnection;
  final EscPosCharsetEncoding? charsetEncoding;

  List<String> textsToPrint = <String>[];

  /// Appends [textToPrint] to the pending print queue.
  AsyncEscPosPrinter addTextToPrint(String? textToPrint) {
    if (textToPrint != null) {
      textsToPrint = <String>[...textsToPrint, textToPrint];
    }
    return this;
  }

  /// Clears all queued text blocks.
  void clearTextsToPrint() {
    textsToPrint = <String>[];
  }

  /// Compiles queued markup strings into raw ESC/POS bytes.
  ///
  /// Propagates any [EasyThermalPrinterException] thrown during parsing or
  /// barcode validation rather than swallowing errors silently.
  Future<Uint8List> parsedToBytes({
    int feedCount = 0,
    int feedDots = 0,
    bool useCut = false,
    bool openDrawer = false,
  }) async {
    final EscPosPrinter printer = EscPosPrinter(
      printerConnection,
      charsetEncoding,
      null,
      printerDpi,
      printerWidthMM,
      charactersPerLine,
    );

    final List<String> snapshot = List<String>.of(textsToPrint);
    for (int i = 0; i < snapshot.length; i++) {
      final bool isLast = i == snapshot.length - 1;
      printer.printFormattedTextAndCut(
        snapshot[i],
        dotsFeedPaper: isLast ? feedDots : 0,
        linesFeedPaper: isLast ? feedCount : 0,
        useCut: isLast && useCut,
        openDrawer: isLast && openDrawer,
      );
    }

    return printerConnection.toBytes();
  }
}

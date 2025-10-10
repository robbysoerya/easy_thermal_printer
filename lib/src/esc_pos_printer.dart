import 'package:easy_thermal_printer/src/connection/device_connection.dart';
import 'package:easy_thermal_printer/src/esc_pos_printer_commands.dart';
import 'package:easy_thermal_printer/src/esc_pos_printer_size.dart';
import 'package:easy_thermal_printer/src/exceptions/esc_pos_encoding_exception.dart';
import 'package:easy_thermal_printer/src/textparser/printer_text_parser.dart';
import 'package:easy_thermal_printer/src/textparser/printer_text_parser_column.dart';
import 'package:easy_thermal_printer/src/textparser/printer_text_parser_element.dart';
import 'package:easy_thermal_printer/src/textparser/printer_text_parser_line.dart';
import 'package:easy_thermal_printer/src/textparser/printer_text_parser_string.dart';

import 'esc_pos_charset_encoding.dart';

/// Handles formatting and sending ESC/POS commands to a printer connection.
class EscPosPrinter extends EscPosPrinterSize {
  /// Connection used to collect the bytes sent to the printer.
  final DeviceConnection printerConnection;
  /// Charset encoding that should be used when converting text to bytes.
  final EscPosCharsetEncoding? charsetEncoding;
  /// Optional low level command helper implementation.
  final EscPosPrinterCommands? printer;

  /// Creates a new ESC/POS printer with the provided [printerConnection] and
  /// optional [charsetEncoding] and command handler [printer].
  ///
  /// The printer measurements are passed to [EscPosPrinterSize] so that
  /// formatting utilities can determine the available printing area.
  EscPosPrinter(
    this.printerConnection,
    this.charsetEncoding,
    this.printer,
    int printerDpi,
    double printerWidthMM,
    int printerNbrCharactersPerLine,
  ) : super(printerDpi, printerWidthMM, printerNbrCharactersPerLine) {
    _printer = printer ??
        EscPosPrinterCommands(
          printerConnection,
          charsetEncoding,
        );
  }

  /// Parses the provided [text] and sends the resulting commands to the
  /// underlying printer, adding [dotsFeedPaper] blank dots at the end.
  Future<EscPosPrinter?> printFormattedText(
      String text, int dotsFeedPaper) async {
    if (_printer == null || printerNbrCharactersPerLine == 0) {
      return this;
    }
    PrinterTextParser textParser = PrinterTextParser(this);
    List<PrinterTextParserLine?> linesParsed =
        textParser.setFormattedText(text).parse();
    _printer?.reset();

    for (PrinterTextParserLine? line in linesParsed) {
      if (line != null) {
        List<PrinterTextParserColumn?> columns = line.getColumns;
        PrinterTextParserElement? lastElement;
        for (PrinterTextParserColumn? column in columns) {
          if (column == null) {
            throw const EscPosEncodingException('Failed to parse');
          }
          List<PrinterTextParserElement?> elements = column.getElements;
          for (PrinterTextParserElement? element in elements) {
            if (element != null) {
              if (_printer != null) {
                element.print(_printer!);
                lastElement = element;
              }
            }
          }
        }

        if (lastElement is PrinterTextParserString) {
          _printer?.newLine();
        }
      }
    }
    _printer?.feedPaper(dotsFeedPaper);
    return this;
  }

  /// Prints [text] and optionally executes post-print actions like cutting the
  /// paper or opening the cash drawer.
  ///
  /// Additional paper can be fed either in millimeters ([mmFeedPaper]) or
  /// printer dots ([dotsFeedPaper]).
  EscPosPrinter? printFormattedTextAndCut(
    String text, {
    double? mmFeedPaper,
    int? dotsFeedPaper,
    required bool useCut,
    required bool openDrawer,
  }) {
    if (_printer == null || printerNbrCharactersPerLine == 0) {
      return this;
    }

    if (mmFeedPaper != null) {
      dotsFeedPaper = mmToPx(mmFeedPaper);
    }

    printFormattedText(text, dotsFeedPaper ?? 0);

    if (useCut) {
      _printer?.cutPaper();
    }

    if (openDrawer) {
      _printer?.openCashBox();
    }
    return this;
  }

  EscPosPrinterCommands? _printer;

  /// Provides access to the active charset encoding.
  EscPosCharsetEncoding? get getEncoding => _printer?.getCharsetEncoding;
}

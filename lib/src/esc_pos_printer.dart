import 'connection/device_connection.dart';
import 'esc_pos_charset_encoding.dart';
import 'esc_pos_printer_commands.dart';
import 'esc_pos_printer_size.dart';
import 'exceptions/esc_pos_encoding_exception.dart';
import 'textparser/printer_text_parser.dart';
import 'textparser/printer_text_parser_column.dart';
import 'textparser/printer_text_parser_element.dart';
import 'textparser/printer_text_parser_line.dart';
import 'textparser/printer_text_parser_string.dart';

/// Parses DantSu-compatible tagged receipt strings and writes ESC/POS commands
/// to [printerConnection].
class EscPosPrinter extends EscPosPrinterSize {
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

  final DeviceConnection printerConnection;
  final EscPosCharsetEncoding? charsetEncoding;
  final EscPosPrinterCommands? printer;

  late final EscPosPrinterCommands _printer;

  /// Active charset encoding.
  EscPosCharsetEncoding get encoding => _printer.charsetEncoding;

  /// Legacy getter for [encoding].
  EscPosCharsetEncoding get getEncoding => _printer.charsetEncoding;

  /// Synchronously parses [text] and appends ESC/POS commands to
  /// [printerConnection], feeding [dotsFeedPaper] vertical dots at the end.
  EscPosPrinter printFormattedTextSync(String text, [int dotsFeedPaper = 0]) {
    if (charactersPerLine <= 0) {
      return this;
    }

    final PrinterTextParser textParser = PrinterTextParser(this);
    final List<PrinterTextParserLine?> linesParsed =
        textParser.setFormattedText(text).parse();
    _printer.reset();

    for (final PrinterTextParserLine? line in linesParsed) {
      if (line == null) continue;
      final List<PrinterTextParserColumn?> columns = line.getColumns;
      PrinterTextParserElement? lastElement;

      for (final PrinterTextParserColumn? column in columns) {
        if (column == null) {
          throw const EscPosEncodingException('Failed to parse text column.');
        }
        for (final PrinterTextParserElement? element in column.getElements) {
          if (element != null) {
            element.print(_printer);
            lastElement = element;
          }
        }
      }

      if (lastElement is PrinterTextParserString) {
        _printer.newLine();
      }
    }

    if (dotsFeedPaper > 0) {
      _printer.feedDots(dotsFeedPaper);
    }
    return this;
  }

  /// Async wrapper around [printFormattedTextSync] retained for source
  /// compatibility.
  Future<EscPosPrinter> printFormattedText(
    String text,
    int dotsFeedPaper,
  ) async {
    return printFormattedTextSync(text, dotsFeedPaper);
  }

  /// Parses [text] and optionally feeds paper, cuts paper, and kicks open the
  /// cash drawer.
  ///
  /// Throws immediately if parsing or encoding fails, preventing premature
  /// paper cuts or drawer pulses on error.
  EscPosPrinter printFormattedTextAndCut(
    String text, {
    double? mmFeedPaper,
    int? dotsFeedPaper,
    int linesFeedPaper = 0,
    required bool useCut,
    required bool openDrawer,
  }) {
    if (charactersPerLine <= 0) {
      return this;
    }

    final int resolvedDots =
        mmFeedPaper != null ? mmToPx(mmFeedPaper) : (dotsFeedPaper ?? 0);

    printFormattedTextSync(text, resolvedDots);

    if (linesFeedPaper > 0) {
      _printer.feedLines(linesFeedPaper);
    }
    if (useCut) {
      _printer.cutPaper();
    }
    if (openDrawer) {
      _printer.openCashBox();
    }
    return this;
  }
}

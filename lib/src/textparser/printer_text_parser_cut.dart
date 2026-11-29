import '../esc_pos_printer_commands.dart';
import 'printer_text_parser_element.dart';

class PrinterTextParserCut implements PrinterTextParserElement {
  @override
  int length() => 0;

  @override
  PrinterTextParserCut print(EscPosPrinterCommands printerSocket) {
    printerSocket
      ..feedLines(2)
      ..cutPaper();
    return this;
  }
}

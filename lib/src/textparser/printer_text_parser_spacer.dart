import '../esc_pos_printer_commands.dart';
import 'printer_text_parser_element.dart';

class PrinterTextParserSpacer implements PrinterTextParserElement {
  const PrinterTextParserSpacer(this.pixels);

  final int pixels;

  @override
  int length() => 0;

  @override
  PrinterTextParserSpacer print(EscPosPrinterCommands printerSocket) {
    if (pixels > 0) {
      printerSocket.feedDots(pixels);
    }
    return this;
  }
}

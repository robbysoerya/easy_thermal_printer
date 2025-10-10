import 'package:easy_thermal_printer/src/esc_pos_printer_commands.dart';

abstract class PrinterTextParserElement {
  int length();
  PrinterTextParserElement print(EscPosPrinterCommands printerSocket);
}

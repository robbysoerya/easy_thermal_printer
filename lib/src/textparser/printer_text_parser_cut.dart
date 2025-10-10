import 'package:easy_thermal_printer/easy_thermal_printer.dart';

class PrinterTextParserCut implements PrinterTextParserElement {
  @override
  int length() => 0;

  @override
  PrinterTextParserCut print(EscPosPrinterCommands printerSocket) {
    printerSocket
      ..feedPaper(2)
      ..cutPaper();
    return this;
  }
}

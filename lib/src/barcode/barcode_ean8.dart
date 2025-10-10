import 'package:easy_thermal_printer/easy_thermal_printer.dart';
import 'package:easy_thermal_printer/src/barcode/barcode_number.dart';

class BarcodeEAN8 extends BarcodeNumber {
  BarcodeEAN8(EscPosPrinterSize printerSize, String code, double widthMM,
      double heightMM, int textPosition)
      : super(printerSize, EscPosPrinterCommands.barcodeTypeEAN8, code,
            textPosition, widthMM, heightMM);

  @override
  int get getCodeLength => 8;
}

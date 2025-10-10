import 'package:easy_thermal_printer/easy_thermal_printer.dart';
import 'package:easy_thermal_printer/src/barcode/barcode_number.dart';

class BarcodeUPCA extends BarcodeNumber {
  BarcodeUPCA(EscPosPrinterSize printerSize, String code, double widthMM,
      double heightMM, int textPosition)
      : super(printerSize, EscPosPrinterCommands.barcodeTypeUPCA, code,
            textPosition, widthMM, heightMM);

  @override
  int get getCodeLength => 12;
}

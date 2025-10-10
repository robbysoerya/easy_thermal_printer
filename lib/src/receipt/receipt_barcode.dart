import 'package:easy_thermal_printer/src/easy_thermal_printer.dart';

class ReceiptBarcode {
  ReceiptBarcode(
    this.data, {
    this.size = 20,
  });

  final String data;
  final int size;

  int get mm => EasyThermalPrinter.instance.pxToMM(size);
  String get content => "[C]<barcode type='128' width='$mm'>$data</barcode>\n";
}

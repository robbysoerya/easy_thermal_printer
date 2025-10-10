import 'package:easy_thermal_printer/src/easy_thermal_printer.dart';

class ReceiptQR {
  ReceiptQR(
    this.data, {
    this.size = 20,
  });

  final String data;
  final int size;

  int get mm => EasyThermalPrinter.instance.pxToMM(size);
  String get content => "[C]<qrcode size='$mm'>$data</qrcode>\n";
}

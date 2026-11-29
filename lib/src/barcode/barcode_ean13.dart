import '../esc_pos_printer_commands.dart';
import '../esc_pos_printer_size.dart';
import 'barcode_number.dart';

/// EAN-13 numeric barcode (`GS k 67`).
class BarcodeEAN13 extends BarcodeNumber {
  BarcodeEAN13(
    EscPosPrinterSize printerSize,
    String code,
    double widthMM,
    double heightMM,
    int textPosition,
  ) : super(
          printerSize,
          EscPosPrinterCommands.barcodeTypeEAN13,
          code,
          textPosition,
          widthMM,
          heightMM,
        );

  @override
  int get codeLength => 13;
}

import '../esc_pos_printer_commands.dart';
import '../esc_pos_printer_size.dart';
import 'barcode_number.dart';

/// EAN-8 numeric barcode (`GS k 68`).
class BarcodeEAN8 extends BarcodeNumber {
  BarcodeEAN8(
    EscPosPrinterSize printerSize,
    String code,
    double widthMM,
    double heightMM,
    int textPosition,
  ) : super(
          printerSize,
          EscPosPrinterCommands.barcodeTypeEAN8,
          code,
          textPosition,
          widthMM,
          heightMM,
        );

  @override
  int get codeLength => 8;
}

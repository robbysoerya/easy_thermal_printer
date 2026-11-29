import '../esc_pos_printer_commands.dart';
import '../esc_pos_printer_size.dart';
import 'barcode_number.dart';

/// UPC-A numeric barcode (`GS k 65`).
class BarcodeUPCA extends BarcodeNumber {
  BarcodeUPCA(
    EscPosPrinterSize printerSize,
    String code,
    double widthMM,
    double heightMM,
    int textPosition,
  ) : super(
          printerSize,
          EscPosPrinterCommands.barcodeTypeUPCA,
          code,
          textPosition,
          widthMM,
          heightMM,
        );

  @override
  int get codeLength => 12;
}

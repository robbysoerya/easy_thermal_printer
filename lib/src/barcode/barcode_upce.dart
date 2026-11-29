import '../esc_pos_printer_commands.dart';
import '../esc_pos_printer_size.dart';
import '../exceptions/esc_pos_barcode_exception.dart';
import 'barcode.dart';

/// UPC-E 6-digit numeric barcode (`GS k 66`).
class BarcodeUPCE extends Barcode {
  BarcodeUPCE(
    EscPosPrinterSize printerSize,
    String code,
    double widthMM,
    double heightMM,
    int textPosition,
  ) : super(
          printerSize,
          EscPosPrinterCommands.barcodeTypeUPCE,
          code,
          textPosition,
          widthMM,
          heightMM,
        ) {
    _validateDigits();
  }

  @override
  int get codeLength => 6;

  @override
  int get colsCount => codeLength * 7 + 16;

  void _validateDigits() {
    if (code.length < codeLength) {
      throw const EscPosBarcodeException(
        'Code is too short for UPC-E (expected at least 6 digits).',
      );
    }

    final String trimmed = code.substring(0, codeLength);
    for (int i = 0; i < codeLength; i++) {
      final int unit = trimmed.codeUnitAt(i);
      if (unit < 0x30 || unit > 0x39) {
        throw const EscPosBarcodeException(
          'Invalid UPC-E barcode: must contain only numeric digits.',
        );
      }
    }
    code = trimmed;
  }
}

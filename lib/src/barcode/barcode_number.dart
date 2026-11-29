import '../exceptions/esc_pos_barcode_exception.dart';
import 'barcode.dart';

/// Base class for fixed-length numeric EAN/UPC barcodes with modulo-10 check
/// digit calculation.
abstract class BarcodeNumber extends Barcode {
  BarcodeNumber(
    super.printerSize,
    super.barcodeType,
    super.code,
    super.textPosition,
    super.widthMM,
    super.heightMM,
  ) {
    _validateAndComputeCheckDigit();
    recalculateMetrics();
  }

  void _validateAndComputeCheckDigit() {
    final int payloadDigits = codeLength - 1;
    if (code.length < payloadDigits) {
      throw const EscPosBarcodeException(
        'Code is too short for the selected barcode type.',
      );
    }

    try {
      final String prefix = code.substring(0, payloadDigits);
      int sum = 0;
      for (int i = 0; i < payloadDigits; i++) {
        final int pos = payloadDigits - 1 - i;
        int digit = int.parse(prefix.substring(pos, pos + 1), radix: 10);
        if (i.isEven) {
          digit *= 3;
        }
        sum += digit;
      }

      final int checkDigit = (10 - (sum % 10)) % 10;
      code = '$prefix$checkDigit';
    } on FormatException catch (error) {
      throw EscPosBarcodeException(
        'Barcode must contain only numeric digits.',
        cause: error,
      );
    }
  }

  @override
  int get colsCount => codeLength * 7 + 11;
}

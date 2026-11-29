import '../esc_pos_printer_commands.dart';
import '../esc_pos_printer_size.dart';
import '../exceptions/esc_pos_barcode_exception.dart';
import 'barcode.dart';

/// CODE128 barcode (`GS k 73`).
///
/// Automatically prepends CODE128 Subset B (`{B`) if no explicit `{A`, `{B`,
/// or `{C` code-set prefix is present, matching the ESC/POS Function B spec.
class Barcode128 extends Barcode {
  Barcode128(
    EscPosPrinterSize printerSize,
    String code,
    double widthMM,
    double heightMM,
    int textPosition,
  ) : super(
          printerSize,
          EscPosPrinterCommands.barcodeType128,
          _normalizeCode128(code),
          textPosition,
          widthMM,
          heightMM,
        );

  static String _normalizeCode128(String raw) {
    if (raw.isEmpty) {
      throw const EscPosBarcodeException('CODE128 payload cannot be empty.');
    }
    if (raw.startsWith('{A') || raw.startsWith('{B') || raw.startsWith('{C')) {
      return raw;
    }
    return '{B$raw';
  }

  @override
  int get codeLength => code.length;

  @override
  int get colsCount {
    // Strip the 2-byte `{X` selector when counting visual data symbols.
    final int visibleSymbols = (code.startsWith('{') && code.length >= 2)
        ? code.length - 2
        : code.length;
    return (visibleSymbols + 3) * 11 + 2;
  }
}

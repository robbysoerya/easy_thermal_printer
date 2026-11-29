import '../esc_pos_printer_size.dart';
import '../exceptions/esc_pos_barcode_exception.dart';

/// Abstract base class for 1D ESC/POS barcodes (`GS k`).
abstract class Barcode {
  Barcode(
    EscPosPrinterSize printerSize,
    this.barcodeType,
    this.code,
    this.textPosition,
    double widthMM,
    double heightMM,
  ) {
    _printerSize = printerSize;
    _requestedWidthMM = widthMM;
    _height = printerSize.mmToPx(heightMM).clamp(1, 255);
    recalculateMetrics();
  }

  late final EscPosPrinterSize _printerSize;
  late final double _requestedWidthMM;

  /// ESC/POS `GS k` barcode symbology code.
  final int barcodeType;

  /// Payload string encoded by the barcode.
  String code;

  /// Human-readable text placement (`0` none, `1` above, `2` below).
  final int textPosition;

  int _colWidth = 2;
  int _height = 80;

  /// Recomputes module width (`GS w`) after [code] normalization in subclasses.
  void recalculateMetrics() {
    final double effectiveWidthMM = _requestedWidthMM <= 0
        ? _printerSize.printerWidthMM * 0.7
        : _requestedWidthMM;

    final int wantedPxWidth = effectiveWidthMM > _printerSize.printerWidthMM
        ? _printerSize.printerWidthPx
        : _printerSize.mmToPx(effectiveWidthMM);

    int computedColWidth = (wantedPxWidth / colsCount).round();
    if ((computedColWidth * colsCount) > _printerSize.printerWidthPx) {
      computedColWidth--;
    }

    if (computedColWidth <= 0) {
      throw const EscPosBarcodeException(
        'Barcode is too long for the selected paper width.',
      );
    }

    // ESC/POS `GS w n` supports module widths 2..6 on most hardware (1..6 max).
    _colWidth = computedColWidth.clamp(1, 6);
  }

  /// Byte length written to `GS k m n`.
  int get codeLength;

  /// Total horizontal modules required to render the barcode.
  int get colsCount;

  /// Barcode height in dots (`1..255`).
  int get height => _height;

  /// Barcode module width (`1..6`).
  int get colWidth => _colWidth;

  /// Updates [code] and recalculates barcode module sizing.
  void setCode(String value) {
    code = value;
    recalculateMetrics();
  }

  // Legacy getters retained for source compatibility.
  int get getCodeLength => codeLength;
  int get getColsCount => colsCount;
  int get getBarcodeType => barcodeType;
  String get getCode => code;
  int get getHeight => _height;
  int get getTextPosition => textPosition;
  int get getColWidth => _colWidth;
}

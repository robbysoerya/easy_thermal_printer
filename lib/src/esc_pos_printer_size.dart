import 'package:easy_thermal_printer/src/esc_pos_printer_commands.dart';
import 'package:image/image.dart';

/// Stores printer configuration such as DPI and printable width and provides
/// helpers to translate those values into pixels.
class EscPosPrinterSize {
  static const double inchToMM = 25.4;

  /// Printer dots per inch.
  final int printerDpi;
  /// Printable width in millimeters.
  final double printerWidthMM;
  final int _printerNbrCharactersPerLine;
  /// Computed printable width in pixels.
  int printerWidthPx = 0;
  /// Width of a single character in pixels when using the default font.
  int printerCharSizeWidthPx = 0;
  /// Number of characters per line calculated at runtime, if overridden.
  int? printerNbrCharactersPerLine;

  /// Builds the printer size helper and pre-calculates pixel metrics so they can
  /// be re-used by the different formatting routines.
  EscPosPrinterSize(
    this.printerDpi,
    this.printerWidthMM,
    this._printerNbrCharactersPerLine,
  ) {
    int printingWidthPx =
        (printerWidthMM * printerDpi / EscPosPrinterSize.inchToMM).round();
    printerWidthPx = printingWidthPx + (printingWidthPx % 8);
    printerCharSizeWidthPx = printingWidthPx ~/ _printerNbrCharactersPerLine;
  }

  /// Converts the provided [image] into ESC/POS bytes that respect the maximum
  /// printable size.
  ///
  /// The image is resized if either width or height exceeds the printer limits.
  /// The [gradient] and [size] arguments are accepted for API compatibility
  /// with Android where they influence dithering, but they are not used in the
  /// pure Dart implementation.
  List<int> imageToBytes(Image image, bool gradient, int size) {
    bool isSizeEdit = false;
    int bitmapWidth = image.width,
        bitmapHeight = image.height,
        maxWidth = printerWidthPx,
        maxHeight = 256;

    if (bitmapWidth > maxWidth) {
      bitmapHeight = ((bitmapHeight) * (maxWidth) / (bitmapWidth)).round();
      bitmapWidth = maxWidth;
      isSizeEdit = true;
    }
    if (bitmapHeight > maxHeight) {
      bitmapWidth = ((bitmapWidth) * (maxHeight) / (bitmapHeight)).round();
      bitmapHeight = maxHeight;
      isSizeEdit = true;
    }

    if (isSizeEdit) {
      image = copyResize(image, width: bitmapWidth, height: bitmapHeight);
    }

    return EscPosPrinterCommands.imageToBytes(image);
  }

  /// Number of characters per line supported by the printer.
  int get getPrinterNbrCharactersPerLine =>
      printerNbrCharactersPerLine ?? _printerNbrCharactersPerLine;
  /// Printable width in millimeters.
  double get getPrinterWidthMM => printerWidthMM;
  /// Printer dots per inch.
  int get getPrinterDpi => printerDpi;
  /// Printable width in pixels.
  int get getPrinterWidthPx => printerWidthPx;
  /// Character width in pixels.
  int get getPrinterCharSizeWidthPx => printerCharSizeWidthPx;
  /// Converts a size expressed in millimeters to printer dots.
  int mmToPx(double mmSize) {
    return (mmSize * printerDpi / EscPosPrinterSize.inchToMM).round();
  }
}

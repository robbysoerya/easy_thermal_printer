import 'dart:typed_data';

import 'package:image/image.dart';

import 'esc_pos_printer_commands.dart';

/// Stores physical printer metrics (DPI, printable width, character columns)
/// and translates millimeter measurements into printer dots.
class EscPosPrinterSize {
  EscPosPrinterSize(
    this.printerDpi,
    this.printerWidthMM,
    this._printerNbrCharactersPerLine,
  ) {
    final int rawWidthPx = (printerWidthMM * printerDpi / inchToMM).round();
    printerWidthPx = (rawWidthPx + 7) & ~7;
    printerCharSizeWidthPx = _printerNbrCharactersPerLine > 0
        ? printerWidthPx ~/ _printerNbrCharactersPerLine
        : 0;
  }

  /// Millimeters per inch constant.
  static const double inchToMM = 25.4;

  /// Printer resolution in dots per inch (typically `203`).
  final int printerDpi;

  /// Printable paper width in millimeters (`48.0` for 58mm, `72.0` for 80mm).
  final double printerWidthMM;

  final int _printerNbrCharactersPerLine;

  /// Byte-aligned printable width in dots (always a multiple of 8).
  late final int printerWidthPx;

  /// Default Font A character width in dots.
  late final int printerCharSizeWidthPx;

  /// Optional runtime override for characters per line.
  int? printerNbrCharactersPerLine;

  /// Number of Font A characters per line.
  int get charactersPerLine =>
      printerNbrCharactersPerLine ?? _printerNbrCharactersPerLine;

  /// Converts [image] into ESC/POS bitmap command bytes constrained to
  /// [printerWidthPx].
  ///
  /// Uses modern `GS v 0` raster encoding when [useRaster] is `true` (default),
  /// or legacy `ESC * 33` column-slice encoding when `false`.
  Uint8List imageToBytes(
    Image image, [
    bool gradient = false,
    int? targetWidth,
    bool useRaster = true,
  ]) {
    Image working = image;
    final int desiredWidth = (targetWidth != null && targetWidth > 0)
        ? (targetWidth > printerWidthPx ? printerWidthPx : targetWidth)
        : (working.width > printerWidthPx ? printerWidthPx : working.width);

    if (working.width != desiredWidth && desiredWidth > 0) {
      final int scaledHeight =
          (working.height * desiredWidth / working.width).round();
      working = copyResize(
        working,
        width: desiredWidth,
        height: scaledHeight < 1 ? 1 : scaledHeight,
      );
    }

    if (useRaster) {
      return EscPosPrinterCommands.imageToRasterBytes(
        working,
        dither: gradient,
      );
    }
    return Uint8List.fromList(EscPosPrinterCommands.imageToBytes(working));
  }

  /// Converts millimeters to printer dots.
  int mmToPx(double mmSize) => (mmSize * printerDpi / inchToMM).round();

  /// Converts printer dots to millimeters.
  double pxToMM(int px) => px * inchToMM / printerDpi;

  /// Legacy getter for [charactersPerLine].
  int get getPrinterNbrCharactersPerLine => charactersPerLine;

  /// Legacy getter for [printerWidthMM].
  double get getPrinterWidthMM => printerWidthMM;

  /// Legacy getter for [printerDpi].
  int get getPrinterDpi => printerDpi;

  /// Legacy getter for [printerWidthPx].
  int get getPrinterWidthPx => printerWidthPx;

  /// Legacy getter for [printerCharSizeWidthPx].
  int get getPrinterCharSizeWidthPx => printerCharSizeWidthPx;
}

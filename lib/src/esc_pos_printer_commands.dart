import 'dart:math' as math;
import 'dart:typed_data';

import 'package:barcode/barcode.dart' as bc;
import 'package:barcode_image/barcode_image.dart' as bc_img;
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

import 'barcode/barcode.dart';
import 'connection/device_connection.dart';
import 'esc_pos_charset_encoding.dart';
import 'exceptions/esc_pos_barcode_exception.dart';
import 'exceptions/esc_pos_encoding_exception.dart';
import 'exceptions/esc_pos_parser_exception.dart';

/// Payload passed to [compute] for background isolate image rasterization.
class _RasterizePayload {
  const _RasterizePayload({
    required this.encodedImageBytes,
    required this.maxWidthPx,
    required this.targetWidthPx,
    required this.useRaster,
    required this.dither,
    required this.threshold,
  });

  final Uint8List encodedImageBytes;
  final int maxWidthPx;
  final int? targetWidthPx;
  final bool useRaster;
  final bool dither;
  final int threshold;
}

Uint8List _rasterizeInBackground(_RasterizePayload payload) {
  final img.Image? decoded = img.decodeImage(payload.encodedImageBytes);
  if (decoded == null) {
    throw const EscPosParserException('Failed to decode image bytes.');
  }

  img.Image working = decoded;
  final int desiredWidth =
      (payload.targetWidthPx != null && payload.targetWidthPx! > 0)
          ? math.min(payload.targetWidthPx!, payload.maxWidthPx)
          : math.min(working.width, payload.maxWidthPx);

  if (desiredWidth > 0 && working.width != desiredWidth) {
    final int scaledHeight =
        math.max(1, (working.height * desiredWidth / working.width).round());
    working = img.copyResize(
      working,
      width: desiredWidth,
      height: scaledHeight,
    );
  }

  if (payload.useRaster) {
    return EscPosPrinterCommands.imageToRasterBytes(
      working,
      dither: payload.dither,
      threshold: payload.threshold,
    );
  }
  return Uint8List.fromList(
    EscPosPrinterCommands.imageToBytes(
      working,
      threshold: payload.threshold,
    ),
  );
}

/// Low-level ESC/POS command builder writing directly into a [DeviceConnection].
class EscPosPrinterCommands {
  EscPosPrinterCommands(
    this._printerConnection, [
    EscPosCharsetEncoding? charsetEncoding,
  ]) : _charsetEncoding = charsetEncoding ?? EscPosCharsetEncoding.windows1252;

  static const int lF = 0x0A;

  static const List<int> resetPrinter = <int>[0x1B, 0x40];

  static const List<int> fontA = <int>[0x1B, 0x4D, 0x00];
  static const List<int> fontB = <int>[0x1B, 0x4D, 0x01];

  static const List<int> textAlignLeft = <int>[0x1B, 0x61, 0x00];
  static const List<int> textAlignCenter = <int>[0x1B, 0x61, 0x01];
  static const List<int> textAlignRight = <int>[0x1B, 0x61, 0x02];

  static const List<int> textWeightNormal = <int>[0x1B, 0x45, 0x00];
  static const List<int> textWeightBold = <int>[0x1B, 0x45, 0x01];

  static const List<int> lineSpacing16 = <int>[0x1B, 0x33, 0x10];
  static const List<int> lineSpacing24 = <int>[0x1B, 0x33, 0x18];
  static const List<int> lineSpacing30 = <int>[0x1B, 0x33, 0x1E];
  static const List<int> resetLineSpacing = <int>[0x1B, 0x32];

  static const List<int> textSizeNormal = <int>[0x1D, 0x21, 0x00];
  static const List<int> textSizeDoubleHeight = <int>[0x1D, 0x21, 0x01];
  static const List<int> textSizeDoubleWidth = <int>[0x1D, 0x21, 0x10];
  static const List<int> textSizeBig = <int>[0x1D, 0x21, 0x11];
  static const List<int> textSizeBig2 = <int>[0x1D, 0x21, 0x22];
  static const List<int> textSizeBig3 = <int>[0x1D, 0x21, 0x33];
  static const List<int> textSizeBig4 = <int>[0x1D, 0x21, 0x44];
  static const List<int> textSizeBig5 = <int>[0x1D, 0x21, 0x55];
  static const List<int> textSizeBig6 = <int>[0x1D, 0x21, 0x66];

  static const List<int> textUnderlineOff = <int>[0x1B, 0x2D, 0x00];
  static const List<int> textUnderLineOn = <int>[0x1B, 0x2D, 0x01];
  static const List<int> textUnderLineLarge = <int>[0x1B, 0x2D, 0x02];

  static const List<int> textDoubleStrikeOff = <int>[0x1B, 0x47, 0x00];
  static const List<int> textDoubleStrikeOn = <int>[0x1B, 0x47, 0x01];

  static const List<int> textColorBlack = <int>[0x1B, 0x72, 0x00];
  static const List<int> textColorRed = <int>[0x1B, 0x72, 0x01];

  static const List<int> textColorReverseOff = <int>[0x1D, 0x42, 0x00];
  static const List<int> textColorReverseOn = <int>[0x1D, 0x42, 0x01];

  static const int barcodeTypeUPCA = 65;
  static const int barcodeTypeUPCE = 66;
  static const int barcodeTypeEAN13 = 67;
  static const int barcodeTypeEAN8 = 68;
  static const int barcodeType128 = 73;

  static const int barcodeTextPositionNone = 0;
  static const int barcodeTextPositionAbove = 1;
  static const int barcodeTextPositionBelow = 2;

  static const int qrCode1 = 49;
  static const int qrCode2 = 50;

  final DeviceConnection _printerConnection;
  final EscPosCharsetEncoding _charsetEncoding;

  bool _charsetInitialized = false;
  List<int> _currentFont = Uint8List(0);
  List<int> _currentTextSize = Uint8List(0);
  List<int> _currentTextColor = Uint8List(0);
  List<int> _currentTextReverseColor = Uint8List(0);
  List<int> _currentTextBold = Uint8List(0);
  List<int> _currentTextUnderline = Uint8List(0);
  List<int> _currentTextDoubleStrike = Uint8List(0);

  /// Active charset encoding.
  EscPosCharsetEncoding get charsetEncoding => _charsetEncoding;

  /// Legacy getter for [charsetEncoding].
  EscPosCharsetEncoding get getCharsetEncoding => _charsetEncoding;

  /// Decodes, resizes, and rasterizes PNG/JPEG [encodedImageBytes] off the UI
  /// thread using [compute].
  static Future<Uint8List> encodeImageBytesAsync(
    Uint8List encodedImageBytes, {
    required int maxWidthPx,
    int? targetWidthPx,
    bool useRaster = true,
    bool dither = false,
    int threshold = 127,
  }) {
    return compute(
      _rasterizeInBackground,
      _RasterizePayload(
        encodedImageBytes: encodedImageBytes,
        maxWidthPx: maxWidthPx,
        targetWidthPx: targetWidthPx,
        useRaster: useRaster,
        dither: dither,
        threshold: threshold,
      ),
    );
  }

  /// Renders a QR code for [data] into ESC/POS bitmap bytes (`GS v 0` by
  /// default, or `ESC * 33` when [useRaster] is `false`).
  static Uint8List convertQRCodeToBytes(
    String data,
    int size, {
    bool useRaster = true,
  }) {
    if (data.isEmpty) {
      throw const EscPosBarcodeException('QR code data cannot be empty.');
    }

    final int clampedSize = size.clamp(48, 384);
    try {
      final img.Image canvas = img.Image(
        width: clampedSize,
        height: clampedSize,
      );
      img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
      final int padding = math.max(4, (clampedSize * 0.04).round());
      bc_img.drawBarcode(
        canvas,
        bc.Barcode.qrCode(
          errorCorrectLevel: bc.BarcodeQRCorrectionLevel.medium,
        ),
        data,
        x: padding,
        y: padding,
        width: clampedSize - (padding * 2),
        height: clampedSize - (padding * 2),
      );

      if (useRaster) {
        return imageToRasterBytes(canvas);
      }
      return Uint8List.fromList(imageToBytes(canvas));
    } on Object catch (error) {
      if (error is EscPosBarcodeException) rethrow;
      throw EscPosBarcodeException(
        'Unable to encode QR code: $error',
        cause: error,
      );
    }
  }

  /// Encodes [imageSrc] using modern ESC/POS `GS v 0` (`0x1D 0x76 0x30`) raster
  /// bit-image bands.
  ///
  /// Transparent pixels are composited against white paper so transparent PNG
  /// logos never print with black backgrounds. Tall images are automatically
  /// split into [maxBandHeight]-dot bands to avoid overflowing small BLE buffers.
  static Uint8List imageToRasterBytes(
    img.Image imageSrc, {
    int mode = 0,
    int threshold = 127,
    bool dither = false,
    int maxBandHeight = 256,
  }) {
    final int width = imageSrc.width;
    final int height = imageSrc.height;
    if (width <= 0 || height <= 0) {
      return Uint8List(0);
    }

    final Float32List luma = _extractCompositedLuma(imageSrc);
    if (dither) {
      _applyFloydSteinbergDither(luma, width, height, threshold);
    }

    final int widthBytes = (width + 7) ~/ 8;
    final BytesBuilder out = BytesBuilder(copy: false);

    int startY = 0;
    while (startY < height) {
      final int bandHeight = math.min(maxBandHeight, height - startY);
      out.add(<int>[
        0x1D,
        0x76,
        0x30,
        mode & 0x03,
        widthBytes & 0xFF,
        (widthBytes >> 8) & 0xFF,
        bandHeight & 0xFF,
        (bandHeight >> 8) & 0xFF,
      ]);

      final Uint8List bandData = Uint8List(widthBytes * bandHeight);
      int byteOffset = 0;
      for (int y = startY; y < startY + bandHeight; y++) {
        final int rowOffset = y * width;
        for (int xByte = 0; xByte < widthBytes; xByte++) {
          int packed = 0;
          final int baseX = xByte * 8;
          for (int bit = 0; bit < 8; bit++) {
            final int x = baseX + bit;
            if (x < width && luma[rowOffset + x] <= threshold) {
              packed |= 1 << (7 - bit);
            }
          }
          bandData[byteOffset++] = packed;
        }
      }
      out.add(bandData);
      startY += bandHeight;
    }

    return out.toBytes();
  }

  /// Legacy ESC/POS `ESC * 33` 24-dot double-density column-slice encoder.
  static List<int> imageToBytes(
    img.Image imageSrc, {
    int threshold = 127,
  }) {
    if (imageSrc.width <= 0 || imageSrc.height <= 0) {
      return const <int>[];
    }

    // Flatten transparency onto white before rotating & slicing.
    final img.Image flattened = _flattenOverWhite(imageSrc);
    img.invert(flattened);
    img.flip(flattened, direction: img.FlipDirection.horizontal);
    final img.Image rotated = img.copyRotate(flattened, angle: 270);

    const int lineHeight = 3; // 24 dots per pass
    final List<Uint8List> blobs = _toColumnFormat(rotated, lineHeight * 8);

    final int heightPx = rotated.height;
    const int densityByte = 33;
    final List<int> header = <int>[
      0x1B,
      0x2A,
      densityByte,
      ..._intLowHigh(heightPx, 2),
    ];

    final BytesBuilder out = BytesBuilder(copy: false)
      ..add(resetLineSpacing)
      ..add(lineSpacing16);

    for (final Uint8List slice in blobs) {
      out
        ..add(header)
        ..add(_packBitsIntoBytes(slice, threshold: threshold))
        ..add(const <int>[lF]);
    }
    out.add(resetLineSpacing);

    return out.toBytes();
  }

  static Float32List _extractCompositedLuma(img.Image source) {
    final int width = source.width;
    final int height = source.height;
    final Float32List luma = Float32List(width * height);
    int idx = 0;

    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final img.Pixel pixel = source.getPixel(x, y);
        final double r = pixel.rNormalized * 255.0;
        final double g = pixel.gNormalized * 255.0;
        final double b = pixel.bNormalized * 255.0;
        final double a = source.hasAlpha ? pixel.aNormalized.toDouble() : 1.0;
        final double rawLuma = 0.299 * r + 0.587 * g + 0.114 * b;
        luma[idx++] = (rawLuma * a) + (255.0 * (1.0 - a));
      }
    }
    return luma;
  }

  static img.Image _flattenOverWhite(img.Image source) {
    final img.Image out = img.Image(width: source.width, height: source.height);
    for (int y = 0; y < source.height; y++) {
      for (int x = 0; x < source.width; x++) {
        final img.Pixel pixel = source.getPixel(x, y);
        final double a = source.hasAlpha ? pixel.aNormalized.toDouble() : 1.0;
        final int r = ((pixel.rNormalized * 255.0 * a) + 255.0 * (1.0 - a))
            .round()
            .clamp(0, 255);
        final int g = ((pixel.gNormalized * 255.0 * a) + 255.0 * (1.0 - a))
            .round()
            .clamp(0, 255);
        final int b = ((pixel.bNormalized * 255.0 * a) + 255.0 * (1.0 - a))
            .round()
            .clamp(0, 255);
        out.setPixelRgb(x, y, r, g, b);
      }
    }
    return out;
  }

  static void _applyFloydSteinbergDither(
    Float32List luma,
    int width,
    int height,
    int threshold,
  ) {
    for (int y = 0; y < height; y++) {
      for (int x = 0; x < width; x++) {
        final int i = y * width + x;
        final double oldPixel = luma[i];
        final double newPixel = oldPixel <= threshold ? 0.0 : 255.0;
        luma[i] = newPixel;
        final double error = oldPixel - newPixel;

        if (x + 1 < width) {
          luma[i + 1] += error * (7.0 / 16.0);
        }
        if (y + 1 < height) {
          if (x > 0) {
            luma[i + width - 1] += error * (3.0 / 16.0);
          }
          luma[i + width] += error * (5.0 / 16.0);
          if (x + 1 < width) {
            luma[i + width + 1] += error * (1.0 / 16.0);
          }
        }
      }
    }
  }

  /// Little-endian multi-byte encoder for `1..4` unsigned bytes.
  static List<int> _intLowHigh(int value, int bytesNb) {
    if (bytesNb < 1 || bytesNb > 4) {
      throw ArgumentError.value(
          bytesNb, 'bytesNb', 'Can only output 1-4 bytes');
    }
    final int maxInput = (1 << (bytesNb * 8)) - 1;
    if (value < 0 || value > maxInput) {
      throw RangeError.range(value, 0, maxInput, 'value');
    }

    final List<int> res = List<int>.filled(bytesNb, 0);
    for (int i = 0; i < bytesNb; i++) {
      res[i] = (value >> (i * 8)) & 0xFF;
    }
    return res;
  }

  static Uint8List _packBitsIntoBytes(
    Uint8List bytes, {
    int threshold = 127,
  }) {
    const int pxPerLine = 8;
    final Uint8List res = Uint8List(bytes.length ~/ pxPerLine);
    int outIdx = 0;
    for (int i = 0; i < bytes.length; i += pxPerLine) {
      int packed = 0;
      for (int bit = 0; bit < pxPerLine; bit++) {
        if (bytes[i + bit] > threshold) {
          packed |= 1 << (7 - bit);
        }
      }
      res[outIdx++] = packed;
    }
    return res;
  }

  static List<Uint8List> _toColumnFormat(img.Image imgSrc, int lineHeight) {
    final int remainder = imgSrc.width % lineHeight;
    final int widthPx =
        remainder == 0 ? imgSrc.width : imgSrc.width + (lineHeight - remainder);
    final int heightPx = imgSrc.height;

    final img.Image biggerImage = img.Image(width: widthPx, height: heightPx);
    img.fill(biggerImage, color: img.ColorRgb8(0, 0, 0));
    img.compositeImage(biggerImage, imgSrc, dstX: 0, dstY: 0);

    final List<Uint8List> blobs = <Uint8List>[];
    for (int left = 0; left < widthPx; left += lineHeight) {
      final img.Image slice = img.copyCrop(
        biggerImage,
        x: left,
        y: 0,
        width: lineHeight,
        height: heightPx,
      );
      final Uint8List grayBytes = Uint8List(slice.width * slice.height);
      int idx = 0;
      for (int y = 0; y < slice.height; y++) {
        for (int x = 0; x < slice.width; x++) {
          final img.Pixel p = slice.getPixel(x, y);
          grayBytes[idx++] =
              ((0.299 * p.r + 0.587 * p.g + 0.114 * p.b)).round().clamp(0, 255);
        }
      }
      blobs.add(grayBytes);
    }
    return blobs;
  }

  /// Sends `ESC @` to initialize the printer and resets cached style state.
  void reset() {
    _printerConnection.write(resetPrinter);
    _charsetInitialized = false;
    _currentFont = Uint8List(0);
    _currentTextSize = Uint8List(0);
    _currentTextColor = Uint8List(0);
    _currentTextReverseColor = Uint8List(0);
    _currentTextBold = Uint8List(0);
    _currentTextUnderline = Uint8List(0);
    _currentTextDoubleStrike = Uint8List(0);
  }

  /// Sets text justification (`ESC a n`).
  EscPosPrinterCommands setAlign(List<int> align) {
    _printerConnection.write(align);
    return this;
  }

  /// Selects character font (`ESC M 0` Font A or `ESC M 1` Font B).
  EscPosPrinterCommands setFont(List<int> font) {
    if (!listEquals(_currentFont, font)) {
      _printerConnection.write(font);
      _currentFont = font;
    }
    return this;
  }

  /// Encodes and writes styled [text] to the command buffer.
  EscPosPrinterCommands printText(
    String text, [
    List<int>? textSize,
    List<int>? textColor,
    List<int>? textReverseColor,
    List<int>? textBold,
    List<int>? textUnderline,
    List<int>? textDoubleStrike,
    List<int>? font,
  ]) {
    textSize ??= textSizeNormal;
    textColor ??= textColorBlack;
    textReverseColor ??= textColorReverseOff;
    textBold ??= textWeightNormal;
    textUnderline ??= textUnderlineOff;
    textDoubleStrike ??= textDoubleStrikeOff;
    font ??= fontA;

    if (!_charsetInitialized) {
      if (_charsetEncoding.command.isNotEmpty) {
        _printerConnection.write(_charsetEncoding.command);
      }
      _charsetInitialized = true;
    }

    setFont(font);

    if (!listEquals(_currentTextSize, textSize)) {
      _printerConnection.write(textSize);
      _currentTextSize = textSize;
    }
    if (!listEquals(_currentTextDoubleStrike, textDoubleStrike)) {
      _printerConnection.write(textDoubleStrike);
      _currentTextDoubleStrike = textDoubleStrike;
    }
    if (!listEquals(_currentTextUnderline, textUnderline)) {
      _printerConnection.write(textUnderline);
      _currentTextUnderline = textUnderline;
    }
    if (!listEquals(_currentTextBold, textBold)) {
      _printerConnection.write(textBold);
      _currentTextBold = textBold;
    }
    if (!listEquals(_currentTextColor, textColor)) {
      _printerConnection.write(textColor);
      _currentTextColor = textColor;
    }
    if (!listEquals(_currentTextReverseColor, textReverseColor)) {
      _printerConnection.write(textReverseColor);
      _currentTextReverseColor = textReverseColor;
    }

    final Uint8List textBytes = _charsetEncoding.encode(text);
    _printerConnection.write(textBytes);
    return this;
  }

  /// Writes pre-encoded bitmap command bytes to the buffer.
  EscPosPrinterCommands printImage(Uint8List image) {
    _printerConnection.write(image);
    return this;
  }

  /// Sends native ESC/POS `GS ( k` QR code commands.
  EscPosPrinterCommands printQRCode(int qrCodeType, String text, int size) {
    final int moduleSize = size.clamp(1, 16);
    try {
      final Uint8List textBytes = _charsetEncoding.encode(text);
      final int commandLength = textBytes.length + 3;
      final int pL = commandLength & 0xFF;
      final int pH = (commandLength >> 8) & 0xFF;

      _printerConnection.write(<int>[
        0x1D,
        0x28,
        0x6B,
        0x04,
        0x00,
        0x31,
        0x41,
        qrCodeType,
        0x00,
      ]);
      _printerConnection.write(<int>[
        0x1D,
        0x28,
        0x6B,
        0x03,
        0x00,
        0x31,
        0x43,
        moduleSize,
      ]);
      _printerConnection.write(const <int>[
        0x1D,
        0x28,
        0x6B,
        0x03,
        0x00,
        0x31,
        0x45,
        0x31, // Error correction level M
      ]);

      final Uint8List qrCodeCommand = Uint8List(textBytes.length + 8);
      qrCodeCommand.setRange(0, 8, <int>[
        0x1D,
        0x28,
        0x6B,
        pL,
        pH,
        0x31,
        0x50,
        0x30,
      ]);
      qrCodeCommand.setRange(8, 8 + textBytes.length, textBytes);

      setAlign(textAlignCenter);
      _printerConnection.write(qrCodeCommand);
      _printerConnection.write(const <int>[
        0x1D,
        0x28,
        0x6B,
        0x03,
        0x00,
        0x31,
        0x51,
        0x30,
      ]);
    } on Object catch (error) {
      if (error is EscPosEncodingException) rethrow;
      throw EscPosEncodingException(error.toString(), cause: error);
    }
    return this;
  }

  /// Sends native ESC/POS `GS k` 1D barcode commands.
  EscPosPrinterCommands printBarcode(Barcode? barcode) {
    if (barcode == null) return this;

    final String code = barcode.code;
    final int barcodeLength = barcode.codeLength;
    final Uint8List barcodeCommand = Uint8List(barcodeLength + 4);
    barcodeCommand[0] = 0x1D;
    barcodeCommand[1] = 0x6B;
    barcodeCommand[2] = barcode.barcodeType;
    barcodeCommand[3] = barcodeLength & 0xFF;

    for (int i = 0; i < barcodeLength; i++) {
      barcodeCommand[i + 4] = code.codeUnitAt(i) & 0xFF;
    }

    _printerConnection.write(<int>[0x1D, 0x48, barcode.textPosition]);
    _printerConnection.write(<int>[0x1D, 0x77, barcode.colWidth]);
    _printerConnection.write(<int>[0x1D, 0x68, barcode.height]);
    _printerConnection.write(barcodeCommand);
    return this;
  }

  /// Prints all 256 code-page tables for printer diagnostics.
  void printAllCharsetsEncodingCharacters() {
    for (int charsetId = 0; charsetId < 256; charsetId++) {
      printCharsetEncodingCharacters(charsetId);
    }
  }

  /// Prints selected code-page tables for printer diagnostics.
  void printCharsetsEncodingCharactersWithId(List<int> charsetsId) {
    for (final int charsetId in charsetsId) {
      printCharsetEncodingCharacters(charsetId);
    }
  }

  /// Prints printable byte values `0x20..0xFF` for [charsetId].
  void printCharsetEncodingCharacters(int charsetId) {
    _printerConnection
      ..write(<int>[0x1B, 0x74, charsetId & 0xFF])
      ..write(textSizeNormal)
      ..write(textColorBlack)
      ..write(textColorReverseOff)
      ..write(textWeightNormal)
      ..write(textUnderlineOff)
      ..write(textDoubleStrikeOff)
      ..write(_charsetEncoding.encode(':::: Charset #$charsetId : '))
      ..write(List<int>.generate(224, (int index) => index + 0x20))
      ..write(const <int>[lF, lF]);
    _charsetInitialized = false;
  }

  /// Appends a line feed (`0x0A`).
  EscPosPrinterCommands newLine() => newLineAlign(null);

  /// Appends a line feed and optionally sets alignment.
  EscPosPrinterCommands newLineAlign(List<int>? align) {
    _printerConnection.write(const <int>[lF]);
    if (align != null) {
      _printerConnection.write(align);
    }
    return this;
  }

  /// Feeds paper by [dots] vertical motion units using `ESC J n` (`0x1B 0x4A`).
  ///
  /// Automatically chunks feeds exceeding 255 dots into multiple commands.
  void feedDots(int dots) {
    int remaining = dots;
    while (remaining > 0) {
      final int chunk = math.min(255, remaining);
      _printerConnection.write(<int>[0x1B, 0x4A, chunk]);
      remaining -= chunk;
    }
  }

  /// Feeds paper by [lines] character lines using `ESC d n` (`0x1B 0x64`).
  ///
  /// Automatically chunks feeds exceeding 255 lines into multiple commands.
  void feedLines(int lines) {
    int remaining = lines;
    while (remaining > 0) {
      final int chunk = math.min(255, remaining);
      _printerConnection.write(<int>[0x1B, 0x64, chunk]);
      remaining -= chunk;
    }
  }

  /// Feeds paper by [dots] vertical motion units (delegates to [feedDots]).
  void feedPaper(int dots) => feedDots(dots);

  /// Sends partial cut command (`GS V 1` / `0x1D 0x56 0x01`), or full cut when
  /// [fullCut] is `true`.
  void cutPaper({bool fullCut = false}) {
    _printerConnection.write(<int>[0x1D, 0x56, fullCut ? 0x00 : 0x01]);
  }

  /// Sends cash drawer kick-out pulse (`ESC p 0 60 255`).
  void openCashBox() {
    _printerConnection.write(const <int>[0x1B, 0x70, 0x00, 0x3C, 0xFF]);
  }
}

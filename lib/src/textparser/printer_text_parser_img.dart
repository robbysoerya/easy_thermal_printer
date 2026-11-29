import 'dart:collection';
import 'dart:convert';
import 'dart:typed_data';

import 'package:image/image.dart';

import '../esc_pos_printer.dart';
import '../esc_pos_printer_commands.dart';
import '../esc_pos_printer_size.dart';
import '../exceptions/esc_pos_parser_exception.dart';
import '../receipt/receipt_image.dart';
import 'printer_text_parser.dart';
import 'printer_text_parser_column.dart';
import 'printer_text_parser_element.dart';

/// Parses `<img>` elements containing either base64-encoded PNG/JPEG data or
/// legacy ESC/POS hexadecimal byte strings.
class PrinterTextParserImg implements PrinterTextParserElement {
  PrinterTextParserImg(
    PrinterTextParserColumn printerTextParserColumn,
    String textAlign,
    HashMap<String, String> imageAttributes, {
    String? hexadecimalString,
    Uint8List? bytes,
    bool useRaster = true,
  }) {
    final EscPosPrinter printer =
        printerTextParserColumn.getLine.getTextParser.getPrinter;

    Uint8List resolved = Uint8List(0);
    if (bytes != null) {
      resolved = bytes;
    } else if (hexadecimalString != null) {
      final String trimmed = hexadecimalString.trim();
      if (trimmed.isNotEmpty) {
        if (_isEscPosHexPayload(trimmed)) {
          resolved = hexadecimalStringToBytes(trimmed);
        } else {
          final String cleanB64 = ReceiptImage.normalizeBase64(trimmed);
          final Uint8List rawImgBytes;
          try {
            rawImgBytes = base64.decode(cleanB64);
          } on FormatException catch (error) {
            throw EscPosParserException(
              'Invalid image payload in <img> tag.',
              cause: error,
            );
          }
          final Image? decoded = decodeImage(rawImgBytes);
          if (decoded == null) {
            throw const EscPosParserException(
              'Failed to decode base64 image in <img> tag.',
            );
          }
          final int? attrWidth = int.tryParse(
              imageAttributes[PrinterTextParser.attrImageWidth] ?? '');
          resolved = printer.imageToBytes(
            decoded,
            false,
            attrWidth,
            useRaster,
          );
        }
      }
    }

    _align = switch (textAlign) {
      PrinterTextParser.tagsAlignCenter =>
        EscPosPrinterCommands.textAlignCenter,
      PrinterTextParser.tagsAlignRight => EscPosPrinterCommands.textAlignRight,
      _ => EscPosPrinterCommands.textAlignLeft,
    };
    _image = resolved;
  }

  static final RegExp _hexRegex = RegExp(r'^[0-9a-fA-F]+$');

  final int _length = 0;
  late final Uint8List _image;
  late final List<int> _align;
  int size = 0;

  static bool _isEscPosHexPayload(String value) {
    return value.length.isEven &&
        (value.startsWith('1b') ||
            value.startsWith('1B') ||
            value.startsWith('1d') ||
            value.startsWith('1D')) &&
        _hexRegex.hasMatch(value);
  }

  static String imageToHexadecimalString(
    EscPosPrinterSize printerSize,
    Image image,
    bool gradient,
    int size, {
    bool useRaster = true,
  }) {
    return bytesToHexadecimalString(
      printerSize.imageToBytes(image, gradient, size, useRaster),
    );
  }

  static String base64ImageToHexadecimalString(
    EscPosPrinterSize printerSize,
    String base64Image,
    bool gradient,
    int size, {
    bool useRaster = true,
  }) {
    final Image? decoded =
        decodeImage(base64.decode(ReceiptImage.normalizeBase64(base64Image)));
    if (decoded == null) {
      throw const EscPosParserException('Failed to parse base64 to image');
    }
    return bytesToHexadecimalString(
      printerSize.imageToBytes(decoded, gradient, size, useRaster),
    );
  }

  static String bytesToHexadecimalString(List<int> bytes) {
    final StringBuffer imageHexString = StringBuffer();
    for (final int aByte in bytes) {
      imageHexString.write((aByte & 0xFF).toRadixString(16).padLeft(2, '0'));
    }
    return imageHexString.toString();
  }

  static Uint8List hexadecimalStringToBytes(String hexString) {
    final Uint8List bytes = Uint8List(hexString.length ~/ 2);
    for (int i = 0; i < bytes.length; i++) {
      final int pos = i * 2;
      bytes[i] = int.parse(hexString.substring(pos, pos + 2), radix: 16);
    }
    return bytes;
  }

  @override
  int length() => _length;

  @override
  PrinterTextParserImg print(EscPosPrinterCommands printerSocket) {
    printerSocket
      ..setAlign(_align)
      ..printImage(_image)
      ..setAlign(EscPosPrinterCommands.textAlignLeft);
    return this;
  }
}

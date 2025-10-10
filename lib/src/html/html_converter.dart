import 'dart:convert';
import 'dart:typed_data';

import 'package:barcode_image/barcode_image.dart';
import 'package:easy_thermal_printer/src/easy_thermal_printer.dart';
import 'package:image/image.dart';
import 'package:zxing_lib/qrcode.dart';
import 'package:zxing_lib/zxing.dart';

/// Converts receipt text with tags to printable HTML
/// Supports [C], [L], [R], <img>, <qrcode>, and <barcode> tags.
class HtmlConverter {
  static String convertToHtmlReceipt(String formattedText) {
    final tagPattern = RegExp(r'\[(C|L|R)\]');
    final imgPattern = RegExp(r"\[C]<img width='(\d+)'>(.*?)<\/img>");
    final qrPattern = RegExp(r"\[C]<qrcode size='(\d+)'>(.*?)<\/qrcode>");
    final barcodePattern =
        RegExp(r"\[C]<barcode type='128' width='(\d+)'>(.*?)<\/barcode>");

    final html = StringBuffer()
      ..writeln('<!DOCTYPE html>')
      ..writeln('<html lang="en">')
      ..writeln('<head>')
      ..writeln('<meta charset="UTF-8">')
      ..writeln(
          '<meta name="viewport" content="width=device-width, initial-scale=1.0">')
      ..writeln('<title>Receipt</title>')
      ..writeln(_receiptCss)
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<div class="receipt"><div class="container">');

    for (final rawLine in formattedText.split('\n')) {
      final line = rawLine.trim();
      if (line.isEmpty) continue;

      // --- Horizontal divider ---
      if (line == '[C]--------------------------------') {
        html.writeln('<hr>');
        continue;
      }

      // --- Line break ---
      if (line == '[L]') {
        html.writeln('<br>');
        continue;
      }

      // --- Image block ---
      final imgMatch = imgPattern.firstMatch(line);
      if (imgMatch != null) {
        final width = imgMatch.group(1);
        final base64 = imgMatch.group(2);
        html.writeln(
            '<div class="text-center"><img src="data:image/png;base64,$base64" width="$width" alt="image"/></div>');
        continue;
      }

      // --- QR code block ---
      final qrMatch = qrPattern.firstMatch(line);
      if (qrMatch != null) {
        final size = int.tryParse(qrMatch.group(1) ?? '0') ?? 0;
        final data = qrMatch.group(2) ?? '';
        final px = EasyThermalPrinter.instance.mmToPx(size);
        final base64Qr = base64.encode(_generateQRCode(data, px));
        html.writeln(
            '<div class="text-center"><img src="data:image/png;base64,$base64Qr" width="$px" alt="QR Code"/></div>');
        continue;
      }

      // --- Barcode block ---
      final barcodeMatch = barcodePattern.firstMatch(line);
      if (barcodeMatch != null) {
        final data = barcodeMatch.group(2) ?? '';
        final base64Barcode = base64.encode(_generateBarcode(data));
        html.writeln(
            '<div class="text-center"><img src="data:image/png;base64,$base64Barcode" alt="Barcode"/></div>');
        continue;
      }

      // --- Alignment tags (C, L, R) ---
      final matches = tagPattern.allMatches(line).toList();
      if (matches.length > 1) {
        html.writeln('<p class="inline-row">');
        for (var i = 0; i < matches.length; i++) {
          final match = matches[i];
          final alignment = match.group(1);
          final nextStart =
              (i + 1 < matches.length) ? matches[i + 1].start : line.length;
          final content = line.substring(match.end, nextStart).trim();
          final cls = _alignmentClass(alignment);
          html.writeln('<span class="$cls">$content</span>');
        }
        html.writeln('</p>');
      } else if (matches.isNotEmpty) {
        final align = matches.first.group(1);
        final cls = _alignmentClass(align);
        final content = line
            .replaceFirst(tagPattern, '')
            .replaceAll("size='normal'", '')
            .trim();
        html.writeln('<div class="$cls">$content</div>');
      }
    }

    html
      ..writeln('</div></div>')
      ..writeln('</body></html>');
    return html.toString();
  }

  // --- CSS Styling ---
  static const _receiptCss = '''
<style>
  body { background: #eee; font-family: 'Courier New', monospace; }
  .receipt {
    background: #fff;
    margin: 20px auto;
    padding: 16px;
    border-radius: 8px;
    width: 576px;
    box-shadow: 0 0 10px rgba(0,0,0,0.1);
  }
  .container { padding: 10px; }
  hr {
    border: none;
    border-top: 2px dashed #000;
    margin: 8px 0;
  }
  .text-center { text-align: center; }
  .text-left { text-align: left; }
  .text-right { text-align: right; }
  .inline-row {
    display: flex;
    justify-content: space-between;
    font-size: 1em;
  }
  img { display: block; margin: 6px auto; }
  p, div { line-height: 1.4; font-size: 1em; }
</style>
''';

  // --- Alignment utility ---
  static String _alignmentClass(String? align) {
    switch (align) {
      case 'L':
        return 'text-left';
      case 'R':
        return 'text-right';
      case 'C':
      default:
        return 'text-center';
    }
  }

  // --- Barcode generator ---
  static Uint8List _generateBarcode(String data) {
    final img = Image(width: 400, height: 150);
    fill(img, color: ColorRgb8(255, 255, 255));
    drawBarcode(img, Barcode.code128(), data, font: arial24);
    return encodePng(img).buffer.asUint8List();
  }

  // --- QR code generator ---
  static Uint8List _generateQRCode(String data, int size) {
    try {
      final matrix = QRCodeWriter().encode(
        data,
        BarcodeFormat.qrCode,
        size,
        size,
        const EncodeHint(errorCorrectionLevel: ErrorCorrectionLevel.M),
      );
      final img = Image(width: size, height: size);
      for (int x = 0; x < size; x++) {
        for (int y = 0; y < size; y++) {
          img.setPixel(
            x,
            y,
            matrix.get(x, y) ? ColorRgb8(0, 0, 0) : ColorRgb8(255, 255, 255),
          );
        }
      }
      return encodePng(img).buffer.asUint8List();
    } catch (_) {
      throw Exception('Failed to generate QR code');
    }
  }
}

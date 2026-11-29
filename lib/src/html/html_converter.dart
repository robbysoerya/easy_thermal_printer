import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:barcode/barcode.dart' as bc;
import 'package:barcode_image/barcode_image.dart' as bc_img;
import 'package:image/image.dart' as img;

import '../models/html_receipt_style.dart';
import '../receipt/receipt_alignment.dart';
import '../receipt/receipt_barcode_type.dart';
import '../receipt/receipt_image.dart';
import '../receipt/receipt_node.dart';
import '../receipt/receipt_section_text.dart';
import '../receipt/receipt_text_size_type.dart';
import '../receipt/receipt_text_style.dart';
import '../receipt/receipt_text_style_type.dart';

/// Converts structured [ReceiptSectionText] documents or tagged receipt markup
/// strings into standalone HTML documents suitable for `flutter_html` or WebView
/// previews.
class HtmlConverter {
  const HtmlConverter._();

  static final RegExp _alignTagPattern = RegExp(r'\[(C|L|R)\]');
  static final RegExp _dashedLinePattern = RegExp(r'^\[[CLR]\]-{3,}$');
  static final RegExp _imgPattern = RegExp(
    r"^\[([CLR])\](?:<img(?:\s+width=['\x22](\d+)['\x22])?>)(.*?)<\/img>$",
  );
  static final RegExp _qrPattern = RegExp(
    r"^\[([CLR])\](?:<qrcode(?:\s+size=['\x22]([\d.]+)['\x22])?>)(.*?)<\/qrcode>$",
  );
  static final RegExp _barcodePattern = RegExp(
    r'^\[([CLR])\](?:<barcode([^>]*)>)(.*?)<\/barcode>$',
  );
  static final RegExp _spacerPattern = RegExp(
    r"^\[[CLR]\]<spacer\s+px=['\x22](\d+)['\x22]><\/spacer>$",
  );
  static final RegExp _cutPattern = RegExp(r'^\[[CLR]\]<cut>.*?<\/cut>$');
  static final RegExp _attrPattern =
      RegExp(r"(\w+)\s*=\s*['\x22]([^'\x22]*)['\x22]");

  static const HtmlEscape _htmlEscape = HtmlEscape(HtmlEscapeMode.element);
  static const HtmlEscape _attrEscape = HtmlEscape(HtmlEscapeMode.attribute);

  /// Renders a typed [ReceiptSectionText] directly to an HTML preview string.
  static String convertReceipt(
    ReceiptSectionText receipt, {
    int? receiptWidthPx,
    int printerDpi = 203,
    HtmlReceiptStyle style = HtmlReceiptStyle.classic,
  }) {
    final int effectiveWidthPx = receiptWidthPx ?? style.receiptWidthPx;
    final StringBuffer html = _openDocument(
      receiptWidthPx: effectiveWidthPx,
      style: style,
    );

    for (final ReceiptNode node in receipt.nodes) {
      switch (node) {
        case ReceiptTextNode():
          final String alignCls = _alignmentClassFromEnum(node.alignment);
          final String styled = _wrapWithStyle(
            _escapeWithBreaks(node.text),
            node.textStyle,
          );
          html.writeln('<div class="$alignCls">$styled</div>');

        case ReceiptLeftRightNode():
          String leftHtml = _escapeWithBreaks(node.leftText);
          if (node.prefixText.isNotEmpty) {
            final String prefixEscaped = _htmlEscape.convert(node.prefixText);
            final String prefixFormatted =
                node.prefixStyle.type == ReceiptTextStyleType.bold
                    ? '<strong>$prefixEscaped</strong>'
                    : prefixEscaped;
            leftHtml = '$prefixFormatted$leftHtml';
          }
          final String styledLeft = _wrapWithStyle(leftHtml, node.leftStyle);
          final String styledRight = _wrapWithStyle(
            _escapeWithBreaks(node.rightText),
            node.rightStyle,
          );
          html.writeln(
            '<div class="inline-row">'
            '<span class="text-left col-left">$styledLeft</span>'
            '<span class="text-right col-right">$styledRight</span>'
            '</div>',
          );

        case ReceiptRowNode():
          if (node.columns.isNotEmpty) {
            html.writeln('<div class="inline-row">');
            for (final ReceiptColumn col in node.columns) {
              final String alignCls = _alignmentClassFromEnum(col.alignment);
              final String styled = _wrapWithStyle(
                _escapeWithBreaks(col.text),
                ReceiptTextStyle(
                  type: col.style,
                  size: col.size,
                  underline: col.underline,
                ),
              );
              html.writeln(
                '<span class="$alignCls" style="flex: ${col.weight};">$styled</span>',
              );
            }
            html.writeln('</div>');
          }

        case ReceiptSpacerNode():
          for (int i = 0; i < node.count; i++) {
            html.writeln(node.useDashed ? '<hr>' : '<br>');
          }

        case ReceiptPixelSpaceNode():
          html.writeln('<div style="height: ${node.pixels}px;"></div>');

        case ReceiptImageNode():
          final String alignCls = _alignmentClassFromEnum(node.alignment);
          final String mime = _detectImageMimeType(node.bytes);
          final String b64 = base64.encode(node.bytes);
          final int w = math.min(node.width, effectiveWidthPx);
          html.writeln(
            '<div class="$alignCls">'
            '<img src="data:$mime;base64,$b64" width="$w" alt="Receipt Image"/>'
            '</div>',
          );

        case ReceiptQRNode():
          final String alignCls = _alignmentClassFromEnum(node.alignment);
          final int px = node.size.clamp(64, math.min(384, effectiveWidthPx));
          final String b64 = base64.encode(_generateQRCodePng(node.data, px));
          html.writeln(
            '<div class="$alignCls">'
            '<img src="data:image/png;base64,$b64" width="$px" alt="QR Code"/>'
            '</div>',
          );

        case ReceiptBarcodeNode():
          final String alignCls = _alignmentClassFromEnum(node.alignment);
          final int w = (node.widthPx != null && node.widthPx! > 0)
              ? math.min(node.widthPx!, effectiveWidthPx)
              : (effectiveWidthPx * 0.75).round();
          final int h = node.heightPx.clamp(40, 180);
          final String b64 = base64.encode(
            _generateBarcodePng(
              node.data,
              type: node.type,
              width: w,
              height: h,
              showText: node.showText,
            ),
          );
          html.writeln(
            '<div class="$alignCls">'
            '<img src="data:image/png;base64,$b64" width="$w" alt="Barcode"/>'
            '</div>',
          );

        case ReceiptCutNode():
          html.writeln('<hr class="cut-line">');
      }
    }

    return _closeDocument(html);
  }

  /// Converts DantSu-compatible tagged [formattedText] into an HTML preview
  /// document.
  static String convertToHtmlReceipt(
    String formattedText, {
    int? receiptWidthPx,
    int printerDpi = 203,
    HtmlReceiptStyle style = HtmlReceiptStyle.classic,
  }) {
    final int effectiveWidthPx = receiptWidthPx ?? style.receiptWidthPx;
    final StringBuffer html = _openDocument(
      receiptWidthPx: effectiveWidthPx,
      style: style,
    );

    for (final String rawLine in formattedText.split(RegExp(r'\r?\n'))) {
      final String line = rawLine.trim();
      if (line.isEmpty) continue;

      if (_dashedLinePattern.hasMatch(line)) {
        html.writeln('<hr>');
        continue;
      }

      if (line == '[L]' || line == '[C]' || line == '[R]') {
        html.writeln('<br>');
        continue;
      }

      if (_cutPattern.hasMatch(line)) {
        html.writeln('<hr class="cut-line">');
        continue;
      }

      final RegExpMatch? spacerMatch = _spacerPattern.firstMatch(line);
      if (spacerMatch != null) {
        final int px = int.tryParse(spacerMatch.group(1) ?? '0') ?? 0;
        if (px > 0) {
          html.writeln('<div style="height: ${px}px;"></div>');
        }
        continue;
      }

      final RegExpMatch? imgMatch = _imgPattern.firstMatch(line);
      if (imgMatch != null) {
        final String alignCls = _alignmentClass(imgMatch.group(1));
        final int width = int.tryParse(imgMatch.group(2) ?? '') ??
            math.min(200, effectiveWidthPx);
        final String payload = (imgMatch.group(3) ?? '').trim();
        final String? imageTag = _buildImgTagFromPayload(
          payload,
          width: math.min(width, effectiveWidthPx),
        );
        if (imageTag != null) {
          html.writeln('<div class="$alignCls">$imageTag</div>');
        }
        continue;
      }

      final RegExpMatch? qrMatch = _qrPattern.firstMatch(line);
      if (qrMatch != null) {
        final String alignCls = _alignmentClass(qrMatch.group(1));
        final double mm = double.tryParse(qrMatch.group(2) ?? '20') ?? 20.0;
        final String data = qrMatch.group(3) ?? '';
        final int px = ((mm * printerDpi) / 25.4)
            .round()
            .clamp(64, math.min(384, effectiveWidthPx));
        final String b64 = base64.encode(_generateQRCodePng(data, px));
        html.writeln(
          '<div class="$alignCls">'
          '<img src="data:image/png;base64,$b64" width="$px" alt="QR Code"/>'
          '</div>',
        );
        continue;
      }

      final RegExpMatch? barcodeMatch = _barcodePattern.firstMatch(line);
      if (barcodeMatch != null) {
        final String alignCls = _alignmentClass(barcodeMatch.group(1));
        final Map<String, String> attrs =
            _parseAttributes(barcodeMatch.group(2) ?? '');
        final String data = barcodeMatch.group(3) ?? '';
        final ReceiptBarcodeType type =
            ReceiptBarcodeType.fromTagValue(attrs['type']);
        final double? widthMM = double.tryParse(attrs['width'] ?? '');
        final double heightMM = double.tryParse(attrs['height'] ?? '') ?? 12.0;
        final bool showText = (attrs['text'] ?? 'below') != 'none';
        final int w = (widthMM != null && widthMM > 0)
            ? math.min(
                ((widthMM * printerDpi) / 25.4).round(), effectiveWidthPx)
            : (effectiveWidthPx * 0.75).round();
        final int h = ((heightMM * printerDpi) / 25.4).round().clamp(40, 180);
        final String b64 = base64.encode(
          _generateBarcodePng(
            data,
            type: type,
            width: w,
            height: h,
            showText: showText,
          ),
        );
        html.writeln(
          '<div class="$alignCls">'
          '<img src="data:image/png;base64,$b64" width="$w" alt="Barcode"/>'
          '</div>',
        );
        continue;
      }

      final List<RegExpMatch> matches =
          _alignTagPattern.allMatches(line).toList();
      if (matches.length > 1) {
        html.writeln('<div class="inline-row">');
        for (int i = 0; i < matches.length; i++) {
          final RegExpMatch match = matches[i];
          final String? alignment = match.group(1);
          final int nextStart =
              (i + 1 < matches.length) ? matches[i + 1].start : line.length;
          final String segment = line.substring(match.end, nextStart);
          final String cls = _alignmentClass(alignment);
          html.writeln(
            '<span class="$cls">${_sanitizeAndTranslateInlineMarkup(segment)}</span>',
          );
        }
        html.writeln('</div>');
      } else if (matches.length == 1) {
        final RegExpMatch match = matches.first;
        final String cls = _alignmentClass(match.group(1));
        final String segment = line.substring(match.end);
        html.writeln(
          '<div class="$cls">${_sanitizeAndTranslateInlineMarkup(segment)}</div>',
        );
      } else {
        html.writeln(
          '<div class="text-left">${_sanitizeAndTranslateInlineMarkup(line)}</div>',
        );
      }
    }

    return _closeDocument(html);
  }

  static StringBuffer _openDocument({
    required int receiptWidthPx,
    required HtmlReceiptStyle style,
  }) {
    return StringBuffer()
      ..writeln('<!DOCTYPE html>')
      ..writeln('<html lang="en">')
      ..writeln('<head>')
      ..writeln('<meta charset="UTF-8">')
      ..writeln(
        '<meta name="viewport" content="width=device-width, initial-scale=1.0">',
      )
      ..writeln('<title>Receipt</title>')
      ..writeln(_buildCss(receiptWidthPx, style))
      ..writeln('</head>')
      ..writeln('<body>')
      ..writeln('<div class="receipt"><div class="container">');
  }

  static String _closeDocument(StringBuffer html) {
    html
      ..writeln('</div></div>')
      ..writeln('</body></html>');
    return html.toString();
  }

  static String _buildCss(int receiptWidthPx, HtmlReceiptStyle style) {
    final String bodyWidthRule =
        style.fullBleed ? 'width: ${receiptWidthPx}px;' : '';
    final String receiptMargin = style.fullBleed ? '0' : '16px auto';
    final String receiptPadding = style.fullBleed ? '0' : '16px';
    final String containerPadding = style.fullBleed ? '10px 15px' : '4px';
    final String shadow =
        style.showCardShadow ? 'box-shadow: 0 2px 10px rgba(0,0,0,0.08);' : '';
    return '''
<style>
  html, body, p { margin: 0; padding: 0; font-family: ${style.fontFamily}; }
  html { background: ${style.backgroundColor}; $bodyWidthRule }
  body { background: ${style.backgroundColor}; color: #000; $bodyWidthRule font-size: ${style.fontSize}; }
  .receipt {
    background: #fff;
    color: #000;
    width: ${receiptWidthPx}px;
    max-width: ${receiptWidthPx}px;
    margin: $receiptMargin;
    padding: $receiptPadding;
    border-radius: ${style.borderRadiusPx}px;
    box-sizing: border-box;
    $shadow
  }
  .container { padding: $containerPadding; box-sizing: border-box; }
  hr { border: none; border-top: 2px dashed #000; margin: 0.5em 0; }
  hr.cut-line { border: none; border-top: 2px dotted #666; margin: 12px 0; }
  .text-center { text-align: center; }
  .text-left { text-align: left; }
  .text-right { text-align: right; }
  .inline-row { display: flex; justify-content: space-between; align-items: flex-start; width: 100%; gap: 8px; }
  .col-left { flex: 1; }
  .col-right { text-align: right; }
  .size-small { font-size: 0.8em; }
  .size-medium { font-size: 1.0em; }
  .size-large { font-size: 1.2em; }
  .size-xlarge { font-size: 1.6em; }
  .reverse-text { background: #000; color: #fff; padding: 0 4px; }
  img { display: block; margin: 6px auto; max-width: 100%; height: auto; }
  div { line-height: 1.35; }
</style>
''';
  }

  static String _alignmentClassFromEnum(ReceiptAlignment alignment) {
    switch (alignment) {
      case ReceiptAlignment.left:
        return 'text-left';
      case ReceiptAlignment.right:
        return 'text-right';
      case ReceiptAlignment.center:
        return 'text-center';
    }
  }

  static String _alignmentClass(String? align) {
    switch (align?.toUpperCase()) {
      case 'L':
        return 'text-left';
      case 'R':
        return 'text-right';
      case 'C':
      default:
        return 'text-center';
    }
  }

  static String _escapeWithBreaks(String text) {
    return _htmlEscape.convert(text).replaceAll('\n', '<br>');
  }

  static String _wrapWithStyle(String escapedHtml, ReceiptTextStyle style) {
    String result = escapedHtml;
    if (style.underline) {
      result = '<u>$result</u>';
    }
    if (style.type == ReceiptTextStyleType.bold) {
      result = '<strong>$result</strong>';
    }
    final List<String> classes = <String>[
      switch (style.size) {
        ReceiptTextSizeType.small => 'size-small',
        ReceiptTextSizeType.medium => 'size-medium',
        ReceiptTextSizeType.large => 'size-large',
        ReceiptTextSizeType.extraLarge => 'size-xlarge',
      },
      if (style.reverseColor) 'reverse-text',
    ];
    return '<span class="${classes.join(' ')}">$result</span>';
  }

  static String? _buildImgTagFromPayload(String payload, {required int width}) {
    if (payload.isEmpty) return null;
    final String normalized = ReceiptImage.normalizeBase64(payload);
    // Reject legacy raw ESC/POS hex streams so they never render broken <img>s
    // or leak raw hex strings into the preview.
    final bool looksLikeEscPosHex = normalized.length.isEven &&
        (normalized.startsWith('1b') ||
            normalized.startsWith('1B') ||
            normalized.startsWith('1d') ||
            normalized.startsWith('1D')) &&
        RegExp(r'^[0-9a-fA-F]+$').hasMatch(normalized);
    if (looksLikeEscPosHex) {
      return null;
    }

    try {
      final Uint8List bytes = base64.decode(normalized);
      final String mime = _detectImageMimeType(bytes);
      final String safeB64 = _attrEscape.convert(normalized);
      return '<img src="data:$mime;base64,$safeB64" width="$width" alt="Receipt Image"/>';
    } on FormatException {
      return null;
    }
  }

  /// Translates supported formatting tags (`<b>`, `<u>`, `<font ...>`) into
  /// safe HTML while escaping all untrusted text characters (`<`, `>`, `&`).
  static String _sanitizeAndTranslateInlineMarkup(String raw) {
    final StringBuffer out = StringBuffer();
    final List<String> closeStack = <String>[];
    int offset = 0;

    while (offset < raw.length) {
      final int openIdx = raw.indexOf('<', offset);
      if (openIdx == -1) {
        out.write(_htmlEscape.convert(raw.substring(offset)));
        break;
      }

      if (openIdx > offset) {
        out.write(_htmlEscape.convert(raw.substring(offset, openIdx)));
      }

      final int closeIdx = raw.indexOf('>', openIdx + 1);
      if (closeIdx == -1) {
        out.write(_htmlEscape.convert(raw.substring(openIdx)));
        break;
      }

      final String tagContent = raw.substring(openIdx + 1, closeIdx).trim();
      final bool isClosing = tagContent.startsWith('/');
      final String body =
          isClosing ? tagContent.substring(1).trim() : tagContent;
      final int spaceIdx = body.indexOf(RegExp(r'\s'));
      final String tagName =
          (spaceIdx == -1 ? body : body.substring(0, spaceIdx)).toLowerCase();
      final String attrRaw = spaceIdx == -1 ? '' : body.substring(spaceIdx + 1);

      if (tagName == 'b' || tagName == 'u' || tagName == 'font') {
        if (isClosing) {
          if (closeStack.isNotEmpty) {
            out.write(closeStack.removeLast());
          }
        } else {
          final Map<String, String> attrs = _parseAttributes(attrRaw);
          final List<String> classes = <String>[];
          final String? sizeAttr = attrs['size']?.toLowerCase();
          if (sizeAttr == 'tall') {
            classes.add('size-large');
          } else if (sizeAttr == 'wide' ||
              sizeAttr == 'big' ||
              (sizeAttr != null && sizeAttr.startsWith('big-'))) {
            classes.add('size-xlarge');
          }

          final String? colorAttr = attrs['color']?.toLowerCase();
          if (colorAttr == 'bg-black' || colorAttr == 'bg-red') {
            classes.add('reverse-text');
          }

          final StringBuffer openHtml = StringBuffer();
          final StringBuffer closeHtml = StringBuffer();

          if (classes.isNotEmpty || colorAttr == 'red') {
            final String colorStyle =
                (colorAttr == 'red') ? ' style="color: #c00;"' : '';
            final String clsAttr =
                classes.isNotEmpty ? ' class="${classes.join(' ')}"' : '';
            openHtml.write('<span$clsAttr$colorStyle>');
            closeHtml.write('</span>');
          }

          if (tagName == 'b') {
            openHtml.write('<strong>');
            closeHtml.write('</strong>');
          } else if (tagName == 'u') {
            openHtml.write('<u>');
            closeHtml.write('</u>');
          }

          // Reverse close order when both wrapper span and b/u were opened.
          final String closeToken =
              tagName == 'b' && openHtml.toString().startsWith('<span')
                  ? '</strong></span>'
                  : (tagName == 'u' && openHtml.toString().startsWith('<span')
                      ? '</u></span>'
                      : closeHtml.toString());

          out.write(openHtml.toString());
          closeStack.add(closeToken);
        }
        offset = closeIdx + 1;
      } else {
        // Not a recognized formatting tag: escape `<` literally.
        out.write('&lt;');
        offset = openIdx + 1;
      }
    }

    while (closeStack.isNotEmpty) {
      out.write(closeStack.removeLast());
    }

    return out.toString();
  }

  static Map<String, String> _parseAttributes(String raw) {
    final Map<String, String> map = <String, String>{};
    for (final RegExpMatch match in _attrPattern.allMatches(raw)) {
      final String? key = match.group(1)?.toLowerCase();
      final String? val = match.group(2);
      if (key != null && val != null) {
        map[key] = val;
      }
    }
    return map;
  }

  static String _detectImageMimeType(Uint8List bytes) {
    if (bytes.length >= 4 &&
        bytes[0] == 0xFF &&
        bytes[1] == 0xD8 &&
        bytes[2] == 0xFF) {
      return 'image/jpeg';
    }
    if (bytes.length >= 4 &&
        bytes[0] == 0x47 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46) {
      return 'image/gif';
    }
    if (bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50) {
      return 'image/webp';
    }
    return 'image/png';
  }

  static Uint8List _generateBarcodePng(
    String data, {
    required ReceiptBarcodeType type,
    required int width,
    required int height,
    required bool showText,
  }) {
    final img.Image canvas = img.Image(width: width, height: height);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));

    final bc.Barcode symbology = switch (type) {
      ReceiptBarcodeType.code128 => bc.Barcode.code128(),
      ReceiptBarcodeType.ean13 => bc.Barcode.ean13(),
      ReceiptBarcodeType.ean8 => bc.Barcode.ean8(),
      ReceiptBarcodeType.upcA => bc.Barcode.upcA(),
      ReceiptBarcodeType.upcE => bc.Barcode.upcE(),
    };

    bc_img.drawBarcode(
      canvas,
      symbology,
      data,
      font: showText ? img.arial24 : null,
      textPadding: showText ? 4 : 0,
    );
    return img.encodePng(canvas);
  }

  static Uint8List _generateQRCodePng(String data, int size) {
    final img.Image canvas = img.Image(width: size, height: size);
    img.fill(canvas, color: img.ColorRgb8(255, 255, 255));
    final int pad = math.max(4, (size * 0.04).round());
    bc_img.drawBarcode(
      canvas,
      bc.Barcode.qrCode(
        errorCorrectLevel: bc.BarcodeQRCorrectionLevel.medium,
      ),
      data,
      x: pad,
      y: pad,
      width: size - (pad * 2),
      height: size - (pad * 2),
    );
    return img.encodePng(canvas);
  }
}

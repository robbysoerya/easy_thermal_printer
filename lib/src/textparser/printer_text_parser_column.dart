import 'dart:collection';

import '../esc_pos_printer_commands.dart';
import 'printer_text_parser.dart';
import 'printer_text_parser_barcode.dart';
import 'printer_text_parser_cut.dart';
import 'printer_text_parser_element.dart';
import 'printer_text_parser_img.dart';
import 'printer_text_parser_line.dart';
import 'printer_text_parser_qr_code.dart';
import 'printer_text_parser_spacer.dart';
import 'printer_text_parser_string.dart';
import 'printer_text_parser_tag.dart';

class PrinterTextParserColumn {
  PrinterTextParserColumn(this._textParserLine, this._textColumn) {
    String textColumn = _textColumn;
    _line = _textParserLine;
    final PrinterTextParser textParser = _line.textParser;
    final List<int> textUnderlineStartColumn = textParser.getLastTextUnderline;
    final List<int> textDoubleStrikeStartColumn =
        textParser.getLastTextDoubleStrike;
    final List<int> textColorStartColumn = textParser.getLastTextColor;
    final List<int> textReverseColorStartColumn =
        textParser.getLastTextReverseColor;

    String textAlign = PrinterTextParser.tagsAlignLeft;

    if (textColumn.length > 2) {
      switch (textColumn.substring(0, 3).toUpperCase()) {
        case '[${PrinterTextParser.tagsAlignLeft}]':
        case '[${PrinterTextParser.tagsAlignCenter}]':
        case '[${PrinterTextParser.tagsAlignRight}]':
          textAlign = textColumn.substring(1, 2).toUpperCase();
          textColumn = textColumn.substring(3);
      }
    }

    final String trimmedTextColumn = textColumn.trim();
    bool isBlockElementLine = false;

    if (_textParserLine.getNbrColumns == 1 &&
        trimmedTextColumn.startsWith('<')) {
      final int openTagIndex = trimmedTextColumn.indexOf('<');
      final int openTagEndIndex =
          trimmedTextColumn.indexOf('>', openTagIndex + 1) + 1;

      if (openTagIndex < openTagEndIndex) {
        final PrinterTextParserTag textParserTag = PrinterTextParserTag(
          trimmedTextColumn.substring(openTagIndex, openTagEndIndex),
        );

        switch (textParserTag.getTagName) {
          case PrinterTextParser.tagsImage:
          case PrinterTextParser.tagsBarcode:
          case PrinterTextParser.tagsQRCode:
          case PrinterTextParser.tagsCut:
          case PrinterTextParser.tagsSpacer:
            final String closeTag = '</${textParserTag.getTagName}>';
            final int closeTagPosition =
                trimmedTextColumn.length - closeTag.length;

            if (closeTagPosition >= openTagEndIndex &&
                trimmedTextColumn.substring(closeTagPosition).toLowerCase() ==
                    closeTag) {
              final String innerPayload = trimmedTextColumn.substring(
                openTagEndIndex,
                closeTagPosition,
              );
              switch (textParserTag.getTagName) {
                case PrinterTextParser.tagsCut:
                  appendCut(textAlign);
                case PrinterTextParser.tagsSpacer:
                  final int px = int.tryParse(
                        textParserTag
                                .getAttribute(PrinterTextParser.attrSpacerPx) ??
                            '0',
                      ) ??
                      0;
                  appendSpacer(px);
                case PrinterTextParser.tagsImage:
                  appendImage(
                    textAlign,
                    textParserTag.attributes,
                    innerPayload,
                  );
                case PrinterTextParser.tagsBarcode:
                  appendBarcode(
                    textAlign,
                    textParserTag.attributes,
                    innerPayload,
                  );
                case PrinterTextParser.tagsQRCode:
                  appendQRCode(
                    textAlign,
                    textParserTag.attributes,
                    innerPayload,
                  );
              }
              isBlockElementLine = true;
            }
        }
      }
    }

    if (!isBlockElementLine) {
      int offset = 0;
      while (true) {
        int openTagIndex = textColumn.indexOf('<', offset);
        int closeTagIndex = -1;
        if (openTagIndex != -1) {
          closeTagIndex = textColumn.indexOf('>', openTagIndex);
        } else {
          openTagIndex = textColumn.length;
        }
        appendStringText(textColumn.substring(offset, openTagIndex));
        if (closeTagIndex == -1) {
          break;
        }
        closeTagIndex++;
        final PrinterTextParserTag textParserTag = PrinterTextParserTag(
          textColumn.substring(openTagIndex, closeTagIndex),
        );
        if (PrinterTextParser.isTagTextFormat(textParserTag.getTagName)) {
          if (textParserTag.isCloseTag) {
            switch (textParserTag.getTagName) {
              case PrinterTextParser.tagsFormatTextBold:
                textParser
                  ..dropLastTextBold()
                  ..dropLastTextSize()
                  ..dropLastTextColor()
                  ..dropLastTextReverseColor();
              case PrinterTextParser.tagsFormatTextUnderline:
                textParser
                  ..dropLastTextUnderline()
                  ..dropLastTextDoubleStrike();
              case PrinterTextParser.tagsFormatTextFont:
                textParser
                  ..dropLastTextSize()
                  ..dropLastTextColor()
                  ..dropLastTextReverseColor();
            }
          } else {
            switch (textParserTag.getTagName) {
              case PrinterTextParser.tagsFormatTextBold:
                textParser.addTextBold(EscPosPrinterCommands.textWeightBold);
                _pushSizeAttribute(textParser, textParserTag);
                _pushColorAttribute(textParser, textParserTag);
              case PrinterTextParser.tagsFormatTextUnderline:
                if (textParserTag.hasAttribute(
                    PrinterTextParser.attrFormatTextUnderlineType)) {
                  switch (textParserTag.getAttribute(
                      PrinterTextParser.attrFormatTextUnderlineType)) {
                    case PrinterTextParser.attrFormatTextUnderlineTypeNormal:
                      textParser
                        ..addTextUnderline(
                            EscPosPrinterCommands.textUnderLineLarge)
                        ..addTextDoubleStrike(
                            textParser.getLastTextDoubleStrike);
                    case PrinterTextParser.attrFormatTextUnderlineTypeDouble:
                      textParser
                        ..addTextUnderline(textParser.getLastTextUnderline)
                        ..addTextDoubleStrike(
                            EscPosPrinterCommands.textDoubleStrikeOn);
                    default:
                      textParser
                        ..addTextUnderline(
                            EscPosPrinterCommands.textUnderLineLarge)
                        ..addTextDoubleStrike(
                            textParser.getLastTextDoubleStrike);
                  }
                } else {
                  textParser
                    ..addTextUnderline(EscPosPrinterCommands.textUnderLineLarge)
                    ..addTextDoubleStrike(textParser.getLastTextDoubleStrike);
                }
              case PrinterTextParser.tagsFormatTextFont:
                _pushSizeAttribute(textParser, textParserTag);
                _pushColorAttribute(textParser, textParserTag);
            }
          }
          offset = closeTagIndex;
        } else {
          appendStringText('<');
          offset = openTagIndex + 1;
        }
      }

      final int nbrCharColumn = _textParserLine.getNbrCharColumn;
      int nbrCharForgetted = _textParserLine.getNbrCharForgetted;
      int nbrCharColumnExceeded = _textParserLine.getNbrCharColumnExceeded;
      int nbrCharTextWithoutTag = 0;
      int leftSpace = 0;
      int rightSpace = 0;

      for (final PrinterTextParserElement? el in _elements) {
        if (el != null) {
          nbrCharTextWithoutTag += el.length();
        }
      }

      switch (textAlign) {
        case PrinterTextParser.tagsAlignLeft:
          rightSpace = nbrCharColumn - nbrCharTextWithoutTag;
        case PrinterTextParser.tagsAlignCenter:
          leftSpace = ((nbrCharColumn - nbrCharTextWithoutTag) / 2).floor();
          rightSpace = nbrCharColumn - nbrCharTextWithoutTag - leftSpace;
        case PrinterTextParser.tagsAlignRight:
          leftSpace = nbrCharColumn - nbrCharTextWithoutTag;
      }

      if (nbrCharForgetted > 0) {
        nbrCharForgetted -= 1;
        rightSpace++;
      }

      if (nbrCharColumnExceeded < 0) {
        leftSpace += nbrCharColumnExceeded;
        nbrCharColumnExceeded = 0;
        if (leftSpace < 1) {
          rightSpace += leftSpace - 1;
          leftSpace = 1;
        }
      }

      if (leftSpace < 0) {
        nbrCharColumnExceeded += leftSpace;
        leftSpace = 0;
      }
      if (rightSpace < 0) {
        nbrCharColumnExceeded += rightSpace;
        rightSpace = 0;
      }

      if (leftSpace > 0) {
        prependString(
          generateSpace(leftSpace),
          EscPosPrinterCommands.textSizeNormal,
          textColorStartColumn,
          textReverseColorStartColumn,
          EscPosPrinterCommands.textWeightNormal,
          textUnderlineStartColumn,
          textDoubleStrikeStartColumn,
        );
      }

      if (rightSpace > 0) {
        appendString(
          generateSpace(rightSpace),
          EscPosPrinterCommands.textSizeNormal,
          textParser.getLastTextColor,
          textParser.getLastTextReverseColor,
          EscPosPrinterCommands.textWeightNormal,
          textParser.getLastTextUnderline,
          textParser.getLastTextDoubleStrike,
        );
      }

      _textParserLine
          .setNbrCharForgotted(nbrCharForgetted)
          .setNbrCharColumnExceeded(nbrCharColumnExceeded);
    }
  }

  final PrinterTextParserLine _textParserLine;
  final String _textColumn;

  late final PrinterTextParserLine _line;
  final List<PrinterTextParserElement?> _elements =
      <PrinterTextParserElement?>[];

  static void _pushSizeAttribute(
    PrinterTextParser textParser,
    PrinterTextParserTag tag,
  ) {
    if (!tag.hasAttribute(PrinterTextParser.attrFormatTextFontSize)) {
      textParser.addTextSize(textParser.getLastTextSize);
      return;
    }
    switch (tag.getAttribute(PrinterTextParser.attrFormatTextFontSize)) {
      case PrinterTextParser.attrFormatTextFontSizeNormal:
        textParser.addTextSize(EscPosPrinterCommands.textSizeNormal);
      case PrinterTextParser.attrFormatTextFontSizeTall:
        textParser.addTextSize(EscPosPrinterCommands.textSizeDoubleHeight);
      case PrinterTextParser.attrFormatTextFontSizeWide:
        textParser.addTextSize(EscPosPrinterCommands.textSizeDoubleWidth);
      case PrinterTextParser.attrFormatTextFontSizeBig:
        textParser.addTextSize(EscPosPrinterCommands.textSizeBig);
      case PrinterTextParser.attrFormatTextFontSizeBig2:
        textParser.addTextSize(EscPosPrinterCommands.textSizeBig2);
      case PrinterTextParser.attrFormatTextFontSizeBig3:
        textParser.addTextSize(EscPosPrinterCommands.textSizeBig3);
      case PrinterTextParser.attrFormatTextFontSizeBig4:
        textParser.addTextSize(EscPosPrinterCommands.textSizeBig4);
      case PrinterTextParser.attrFormatTextFontSizeBig5:
        textParser.addTextSize(EscPosPrinterCommands.textSizeBig5);
      case PrinterTextParser.attrFormatTextFontSizeBig6:
        textParser.addTextSize(EscPosPrinterCommands.textSizeBig6);
      default:
        textParser.addTextSize(EscPosPrinterCommands.textSizeNormal);
    }
  }

  static void _pushColorAttribute(
    PrinterTextParser textParser,
    PrinterTextParserTag tag,
  ) {
    if (!tag.hasAttribute(PrinterTextParser.attrFormatTextFontColor)) {
      textParser
        ..addTextColor(textParser.getLastTextColor)
        ..addTextReverseColor(textParser.getLastTextReverseColor);
      return;
    }
    switch (tag.getAttribute(PrinterTextParser.attrFormatTextFontColor)) {
      case PrinterTextParser.attrFormatTextFontColorBlack:
        textParser
          ..addTextColor(EscPosPrinterCommands.textColorBlack)
          ..addTextReverseColor(EscPosPrinterCommands.textColorReverseOff);
      case PrinterTextParser.attrFormatTextFontColorBgBlack:
        textParser
          ..addTextColor(EscPosPrinterCommands.textColorBlack)
          ..addTextReverseColor(EscPosPrinterCommands.textColorReverseOn);
      case PrinterTextParser.attrFormatTextFontColorRed:
        textParser
          ..addTextColor(EscPosPrinterCommands.textColorRed)
          ..addTextReverseColor(EscPosPrinterCommands.textColorReverseOff);
      case PrinterTextParser.attrFormatTextFontColorBgRed:
        textParser
          ..addTextColor(EscPosPrinterCommands.textColorRed)
          ..addTextReverseColor(EscPosPrinterCommands.textColorReverseOn);
      default:
        textParser
          ..addTextColor(EscPosPrinterCommands.textColorBlack)
          ..addTextReverseColor(EscPosPrinterCommands.textColorReverseOff);
    }
  }

  PrinterTextParserColumn prependString(
    String text,
    List<int> textSize,
    List<int> textColor,
    List<int> textReverseColor,
    List<int> textBold,
    List<int> textUnderline,
    List<int> textDoubleStrike,
  ) {
    return prependElement(
      PrinterTextParserString(
        _line.getTextParser.getPrinter,
        text,
        textSize,
        textColor,
        textReverseColor,
        textBold,
        textUnderline,
        textDoubleStrike,
      ),
    );
  }

  void appendStringText(String text) {
    if (text.isEmpty) return;
    final PrinterTextParser textParser = _line.textParser;
    appendString(
      text,
      textParser.getLastTextSize,
      textParser.getLastTextColor,
      textParser.getLastTextReverseColor,
      textParser.getLastTextBold,
      textParser.getLastTextUnderline,
      textParser.getLastTextDoubleStrike,
    );
  }

  void appendString(
    String text,
    List<int> textSize,
    List<int> textColor,
    List<int> textReverseColor,
    List<int> textBold,
    List<int> textUnderline,
    List<int> textDoubleStrike,
  ) {
    appendElement(
      PrinterTextParserString(
        _line.getTextParser.getPrinter,
        text,
        textSize,
        textColor,
        textReverseColor,
        textBold,
        textUnderline,
        textDoubleStrike,
      ),
    );
  }

  void appendImage(
    String textAlign,
    HashMap<String, String> imageAttributes,
    String hexOrBase64String,
  ) {
    appendElement(
      PrinterTextParserImg(
        this,
        textAlign,
        imageAttributes,
        hexadecimalString: hexOrBase64String,
      ),
    );
  }

  void appendBarcode(
    String textAlign,
    HashMap<String, String> barcodeAttributes,
    String code,
  ) {
    appendElement(
      PrinterTextParserBarcode(this, textAlign, barcodeAttributes, code),
    );
  }

  void appendQRCode(
    String textAlign,
    HashMap<String, String> qrCodeAttributes,
    String data,
  ) {
    appendElement(
      PrinterTextParserQRCode(this, textAlign, qrCodeAttributes, data),
    );
  }

  void appendCut(String textAlign) {
    appendElement(PrinterTextParserCut());
  }

  void appendSpacer(int pixels) {
    appendElement(PrinterTextParserSpacer(pixels));
  }

  PrinterTextParserColumn prependElement(PrinterTextParserElement element) {
    _elements.insert(0, element);
    return this;
  }

  void appendElement(PrinterTextParserElement element) {
    _elements.add(element);
  }

  List<PrinterTextParserElement?> get getElements => _elements;

  PrinterTextParserLine get getLine => _line;

  static String generateSpace(int nbrSpace) =>
      nbrSpace > 0 ? ' ' * nbrSpace : '';
}

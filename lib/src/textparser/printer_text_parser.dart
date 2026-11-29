import '../esc_pos_printer.dart';
import '../esc_pos_printer_commands.dart';
import 'printer_text_parser_line.dart';

class PrinterTextParser {
  PrinterTextParser(this._printer);

  static const String tagsAlignLeft = 'L';
  static const String tagsAlignCenter = 'C';
  static const String tagsAlignRight = 'R';
  static const List<String> tagsAlign = <String>[
    tagsAlignLeft,
    tagsAlignCenter,
    tagsAlignRight,
  ];
  static const String tagsImage = 'img';
  static const String tagsBarcode = 'barcode';
  static const String tagsQRCode = 'qrcode';
  static const String tagsCut = 'cut';
  static const String tagsSpacer = 'spacer';

  static const String attrBarcodeWidth = 'width';
  static const String attrBarcodeHeight = 'height';
  static const String attrBarcodeType = 'type';
  static const String attrBarcodeTypeEAN8 = 'ean8';
  static const String attrBarcodeTypeEAN13 = 'ean13';
  static const String attrBarcodeTypeUPCA = 'upca';
  static const String attrBarcodeTypeUPCE = 'upce';
  static const String attrBarcodeType128 = '128';
  static const String attrBarcodeTextPosition = 'text';
  static const String attrBarcodeTextPositionNone = 'none';
  static const String attrBarcodeTextPositionAbove = 'above';
  static const String attrBarcodeTextPositionBelow = 'below';

  static const String tagsFormatTextFont = 'font';
  static const String tagsFormatTextBold = 'b';
  static const String tagsFormatTextUnderline = 'u';
  static const List<String> tagsFormatText = <String>[
    tagsFormatTextFont,
    tagsFormatTextBold,
    tagsFormatTextUnderline,
  ];

  static const String attrFormatTextUnderlineType = 'type';
  static const String attrFormatTextUnderlineTypeNormal = 'normal';
  static const String attrFormatTextUnderlineTypeDouble = 'double';

  static const String attrFormatTextFontSize = 'size';
  static const String attrFormatTextFontSizeBig = 'big';
  static const String attrFormatTextFontSizeBig2 = 'big-2';
  static const String attrFormatTextFontSizeBig3 = 'big-3';
  static const String attrFormatTextFontSizeBig4 = 'big-4';
  static const String attrFormatTextFontSizeBig5 = 'big-5';
  static const String attrFormatTextFontSizeBig6 = 'big-6';
  static const String attrFormatTextFontSizeTall = 'tall';
  static const String attrFormatTextFontSizeWide = 'wide';
  static const String attrFormatTextFontSizeNormal = 'normal';

  static const String attrFormatTextFontColor = 'color';
  static const String attrFormatTextFontColorBlack = 'black';
  static const String attrFormatTextFontColorBgBlack = 'bg-black';
  static const String attrFormatTextFontColorRed = 'red';
  static const String attrFormatTextFontColorBgRed = 'bg-red';

  static const String attrQRCodeSize = 'size';
  static const String attrImageWidth = 'width';
  static const String attrSpacerPx = 'px';

  static String? _regexAlignTags;

  static String getRegexAlignTags() {
    final String? cached = _regexAlignTags;
    if (cached != null) return cached;

    final String built = tagsAlign.map((String tag) => '\\[$tag\\]').join('|');
    _regexAlignTags = built;
    return built;
  }

  static bool isTagTextFormat(String tagName) {
    final String normalized =
        tagName.startsWith('/') ? tagName.substring(1) : tagName;
    return tagsFormatText.contains(normalized);
  }

  static List<List<int>> arrayByteDropLast(List<List<int>> arr) {
    if (arr.isEmpty) return arr;
    return arr.sublist(0, arr.length - 1);
  }

  static List<List<int>> arrayBytePush(List<List<int>> arr, List<int> add) {
    return <List<int>>[...arr, add];
  }

  final EscPosPrinter _printer;
  List<List<int>> textSize = <List<int>>[EscPosPrinterCommands.textSizeNormal];
  List<List<int>> textColor = <List<int>>[EscPosPrinterCommands.textColorBlack];
  List<List<int>> textReverseColor = <List<int>>[
    EscPosPrinterCommands.textColorReverseOff,
  ];
  List<List<int>> textBold = <List<int>>[
    EscPosPrinterCommands.textWeightNormal,
  ];
  List<List<int>> textUnderline = <List<int>>[
    EscPosPrinterCommands.textUnderlineOff,
  ];
  List<List<int>> textDoubleStrike = <List<int>>[
    EscPosPrinterCommands.textDoubleStrikeOff,
  ];
  String _text = '';

  EscPosPrinter get getPrinter => _printer;

  PrinterTextParser setFormattedText(String text) {
    _text = text;
    return this;
  }

  List<int> get getLastTextSize => textSize.last;

  void addTextSize(List<int> newTextSize) {
    textSize = arrayBytePush(textSize, newTextSize);
  }

  void dropLastTextSize() {
    if (textSize.length > 1) {
      textSize = arrayByteDropLast(textSize);
    }
  }

  List<int> get getLastTextColor => textColor.last;

  void addTextColor(List<int> newTextColor) {
    textColor = arrayBytePush(textColor, newTextColor);
  }

  void dropLastTextColor() {
    if (textColor.length > 1) {
      textColor = arrayByteDropLast(textColor);
    }
  }

  List<int> get getLastTextReverseColor => textReverseColor.last;

  void addTextReverseColor(List<int> newTextReverseColor) {
    textReverseColor = arrayBytePush(textReverseColor, newTextReverseColor);
  }

  void dropLastTextReverseColor() {
    if (textReverseColor.length > 1) {
      textReverseColor = arrayByteDropLast(textReverseColor);
    }
  }

  List<int> get getLastTextBold => textBold.last;

  void addTextBold(List<int> newTextBold) {
    textBold = arrayBytePush(textBold, newTextBold);
  }

  void dropLastTextBold() {
    if (textBold.length > 1) {
      textBold = arrayByteDropLast(textBold);
    }
  }

  List<int> get getLastTextUnderline => textUnderline.last;

  void addTextUnderline(List<int> newTextUnderline) {
    textUnderline = arrayBytePush(textUnderline, newTextUnderline);
  }

  void dropLastTextUnderline() {
    if (textUnderline.length > 1) {
      textUnderline = arrayByteDropLast(textUnderline);
    }
  }

  List<int> get getLastTextDoubleStrike => textDoubleStrike.last;

  void addTextDoubleStrike(List<int> newTextDoubleStrike) {
    textDoubleStrike = arrayBytePush(textDoubleStrike, newTextDoubleStrike);
  }

  void dropLastTextDoubleStrike() {
    if (textDoubleStrike.length > 1) {
      textDoubleStrike = arrayByteDropLast(textDoubleStrike);
    }
  }

  List<PrinterTextParserLine?> parse() {
    final List<String> stringLines = _text.split(RegExp(r'\r?\n'));
    // Avoid trailing extra blank line when markup ends with '\n'.
    if (stringLines.length > 1 && stringLines.last.isEmpty) {
      stringLines.removeLast();
    }
    return <PrinterTextParserLine?>[
      for (final String line in stringLines) PrinterTextParserLine(this, line),
    ];
  }
}

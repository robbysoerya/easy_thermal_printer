import 'printer_text_parser.dart';
import 'printer_text_parser_column.dart';

class PrinterTextParserLine {
  PrinterTextParserLine(
    this.textParser,
    this.textLine,
  ) {
    final int nbrCharactersPerLine = textParser.getPrinter.charactersPerLine;
    final RegExp pattern = RegExp(PrinterTextParser.getRegexAlignTags());
    final Iterable<RegExpMatch> matcher = pattern.allMatches(textLine);
    final List<String> columnsList = <String>[];
    int lastPosition = 0;

    for (final RegExpMatch match in matcher) {
      final int startPosition = match.start;
      if (startPosition > 0) {
        columnsList.add(textLine.substring(lastPosition, startPosition));
      }
      lastPosition = startPosition;
    }
    columnsList.add(textLine.substring(lastPosition));

    _nbrColumns = columnsList.length;
    _nbrCharColumn = (nbrCharactersPerLine / _nbrColumns).floor();
    _nbrCharForgetted = nbrCharactersPerLine - (_nbrCharColumn * _nbrColumns);
    _nbrCharColumnExceeded = 0;
    _columns = List<PrinterTextParserColumn?>.filled(_nbrColumns, null);

    for (int i = 0; i < columnsList.length; i++) {
      _columns[i] = PrinterTextParserColumn(this, columnsList[i]);
    }
  }

  final PrinterTextParser textParser;
  final String textLine;

  int _nbrColumns = 0;
  int _nbrCharColumn = 0;
  int _nbrCharForgetted = 0;
  int _nbrCharColumnExceeded = 0;
  List<PrinterTextParserColumn?> _columns = <PrinterTextParserColumn?>[];

  PrinterTextParser get getTextParser => textParser;

  List<PrinterTextParserColumn?> get getColumns => _columns;

  int get getNbrColumns => _nbrColumns;

  int get getNbrCharColumn => _nbrCharColumn;

  PrinterTextParserLine setNbrCharForgotted(int newValue) {
    _nbrCharForgetted = newValue;
    return this;
  }

  int get getNbrCharForgetted => _nbrCharForgetted;

  void setNbrCharColumnExceeded(int newValue) =>
      _nbrCharColumnExceeded = newValue;

  int get getNbrCharColumnExceeded => _nbrCharColumnExceeded;
}

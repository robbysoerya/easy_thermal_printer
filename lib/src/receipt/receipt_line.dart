class ReceiptLine {
  const ReceiptLine({
    this.count = 1,
    this.useDashed = false,
    this.charactersPerLine = 32,
  });

  final int count;
  final bool useDashed;
  final int charactersPerLine;

  String get content {
    if (count <= 0) return '';
    final String unit = useDashed ? '[C]${'-' * charactersPerLine}\n' : '[L]\n';
    return unit * count;
  }
}

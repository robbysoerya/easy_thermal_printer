/// Printable paper size presets for thermal receipt printers.
enum PaperSize {
  mm58(widthMM: 48.0, charactersPerLine: 32),
  mm80(widthMM: 72.0, charactersPerLine: 48);

  const PaperSize({
    required this.widthMM,
    required this.charactersPerLine,
  });

  /// Printable width in millimeters.
  final double widthMM;

  /// Default Font A characters per line.
  final int charactersPerLine;

  /// Printable width in dots at [dpi] (byte-aligned to a multiple of 8).
  int widthPx({int dpi = 203}) {
    final int raw = (widthMM * dpi / 25.4).round();
    return (raw + 7) & ~7;
  }
}

class ReceiptPixelSpace {
  const ReceiptPixelSpace({
    required this.pixels,
  }) : assert(pixels > 0, 'Pixels must be greater than zero.');

  final int pixels;

  String get content => "[L]<spacer px='$pixels'></spacer>\n";
}

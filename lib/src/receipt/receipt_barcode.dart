import 'collection_style.dart';
import 'receipt_alignment.dart';
import 'receipt_barcode_type.dart';

class ReceiptBarcode {
  const ReceiptBarcode(
    this.data, {
    this.size,
    this.heightPx = 70,
    this.type = ReceiptBarcodeType.code128,
    this.alignment = ReceiptAlignment.center,
    this.showText = true,
    this.printerDpi = 203,
  });

  final String data;

  /// Optional target barcode width in pixels (`null` or `<= 0` uses 70% paper width).
  final int? size;
  final int heightPx;
  final ReceiptBarcodeType type;
  final ReceiptAlignment alignment;
  final bool showText;
  final int printerDpi;

  int get mm =>
      (size != null && size! > 0) ? ((size! * 25.4) / printerDpi).round() : 0;

  int get heightMM => ((heightPx * 25.4) / printerDpi).round().clamp(8, 32);

  String get content {
    final String alignPrefix = CollectionStyle.fromAlignment(alignment);
    final String widthAttr = mm > 0 ? " width='$mm'" : '';
    final String textAttr = showText ? " text='below'" : " text='none'";
    return "$alignPrefix<barcode type='${type.tagValue}' height='$heightMM'$widthAttr$textAttr>$data</barcode>\n";
  }
}

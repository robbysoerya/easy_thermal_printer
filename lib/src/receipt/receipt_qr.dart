import 'collection_style.dart';
import 'receipt_alignment.dart';

class ReceiptQR {
  const ReceiptQR(
    this.data, {
    this.size = 200,
    this.alignment = ReceiptAlignment.center,
    this.printerDpi = 203,
  });

  final String data;
  final int size;
  final ReceiptAlignment alignment;
  final int printerDpi;

  ///Approximate QR width in millimeters at [printerDpi].
  int get mm => ((size * 25.4) / printerDpi).round().clamp(10, 48);

  String get content {
    final String alignPrefix = CollectionStyle.fromAlignment(alignment);
    return "$alignPrefix<qrcode size='$mm'>$data</qrcode>\n";
  }
}

/// Supported 1D barcode symbologies for [ReceiptSectionText.addBarcode].
enum ReceiptBarcodeType {
  code128('128'),
  ean13('ean13'),
  ean8('ean8'),
  upcA('upca'),
  upcE('upce');

  const ReceiptBarcodeType(this.tagValue);

  /// Tag attribute identifier used in serialized markup.
  final String tagValue;

  static ReceiptBarcodeType fromTagValue(String? raw) {
    switch (raw?.trim().toLowerCase()) {
      case 'ean13':
        return ReceiptBarcodeType.ean13;
      case 'ean8':
        return ReceiptBarcodeType.ean8;
      case 'upca':
        return ReceiptBarcodeType.upcA;
      case 'upce':
        return ReceiptBarcodeType.upcE;
      case '128':
      default:
        return ReceiptBarcodeType.code128;
    }
  }
}

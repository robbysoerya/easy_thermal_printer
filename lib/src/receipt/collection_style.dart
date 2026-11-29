import 'receipt_alignment.dart';

class CollectionStyle {
  CollectionStyle._();

  static String get textCenter => '[C]';
  static String get textLeft => '[L]';
  static String get textRight => '[R]';

  static String fromAlignment(ReceiptAlignment alignment) {
    switch (alignment) {
      case ReceiptAlignment.left:
        return textLeft;
      case ReceiptAlignment.right:
        return textRight;
      case ReceiptAlignment.center:
        return textCenter;
    }
  }
}

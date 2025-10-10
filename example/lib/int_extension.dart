import 'package:intl/intl.dart';

extension PriceUtils on int {
  /// Format integer to Indonesian Rupiah, e.g. 15000 → Rp15.000 or -15000 → -Rp15.000
  String get inIDR {
    final formatter = NumberFormat('#,##0', 'id_ID');
    final absValue = abs();
    final formatted = formatter.format(absValue);
    return this < 0 ? '-Rp$formatted' : 'Rp$formatted';
  }

  /// Format integer to numeric price (without currency symbol),
  /// e.g. 15000 → 15.000 or -15000 → -15.000
  String get inPrice {
    final formatter = NumberFormat('#,##0', 'id_ID');
    final absValue = abs();
    final formatted = formatter.format(absValue);
    return this < 0 ? '-$formatted' : formatted;
  }
}

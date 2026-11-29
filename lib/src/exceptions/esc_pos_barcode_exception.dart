import 'easy_thermal_printer_exception.dart';

/// Thrown when barcode or QR code parameters/data are invalid for ESC/POS.
class EscPosBarcodeException extends EasyThermalPrinterException {
  const EscPosBarcodeException(super.message, {super.cause});
}

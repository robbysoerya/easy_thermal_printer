import 'easy_thermal_printer_exception.dart';

/// Thrown when a Bluetooth printer connection or byte transmission fails.
class EscPosConnectionException extends EasyThermalPrinterException {
  const EscPosConnectionException(super.message, {super.cause});
}

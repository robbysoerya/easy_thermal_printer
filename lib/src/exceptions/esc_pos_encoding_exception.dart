import 'easy_thermal_printer_exception.dart';

/// Thrown when text or command payload encoding fails.
class EscPosEncodingException extends EasyThermalPrinterException {
  const EscPosEncodingException(super.message, {super.cause});
}

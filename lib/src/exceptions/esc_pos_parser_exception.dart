import 'easy_thermal_printer_exception.dart';

/// Thrown when formatted receipt markup contains invalid tags or attributes.
class EscPosParserException extends EasyThermalPrinterException {
  const EscPosParserException(super.message, {super.cause});
}

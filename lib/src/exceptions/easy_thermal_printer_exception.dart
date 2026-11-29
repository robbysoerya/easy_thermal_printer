/// Base exception for all errors thrown by `easy_thermal_printer`.
class EasyThermalPrinterException implements Exception {
  const EasyThermalPrinterException(this.message, {this.cause});

  /// Human-readable description of the failure.
  final String message;

  /// Optional underlying exception or error object.
  final Object? cause;

  /// Legacy alias for [message].
  String get errorMessage => message;

  @override
  String toString() => '$runtimeType: $message';
}

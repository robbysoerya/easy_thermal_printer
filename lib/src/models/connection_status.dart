import 'package:fluetooth_plus/fluetooth_plus.dart';

/// Result status returned by [EasyThermalPrinter.connect] and
/// [EasyThermalPrinter.disconnect].
enum ConnectionStatus {
  connected,
  disconnected,
  timeout,
  permissionDenied,
  bluetoothUnavailable,
  deviceNotFound,
  failed;

  /// Legacy v1.x alias for [disconnected].
  @Deprecated('Use ConnectionStatus.disconnected instead.')
  static const ConnectionStatus disconnect = ConnectionStatus.disconnected;

  /// Maps a [FluetoothErrorCode] to the corresponding [ConnectionStatus].
  static ConnectionStatus fromFluetoothError(FluetoothErrorCode code) {
    switch (code) {
      case FluetoothErrorCode.timeout:
        return ConnectionStatus.timeout;
      case FluetoothErrorCode.permissionDenied:
        return ConnectionStatus.permissionDenied;
      case FluetoothErrorCode.bluetoothUnavailable:
        return ConnectionStatus.bluetoothUnavailable;
      case FluetoothErrorCode.deviceNotFound:
        return ConnectionStatus.deviceNotFound;
      case FluetoothErrorCode.notConnected:
      case FluetoothErrorCode.connectionFailed:
      case FluetoothErrorCode.discoveryFailed:
      case FluetoothErrorCode.writeFailed:
      case FluetoothErrorCode.invalidArgument:
      case FluetoothErrorCode.unknown:
        return ConnectionStatus.failed;
    }
  }
}

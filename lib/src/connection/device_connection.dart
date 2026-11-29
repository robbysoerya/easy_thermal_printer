import 'dart:typed_data';

/// In-memory byte sink that accumulates ESC/POS commands in $O(N)$ time.
class DeviceConnection {
  final BytesBuilder _builder = BytesBuilder(copy: false);

  /// Appends [bytes] to the buffer.
  void write(List<int> bytes) {
    if (bytes.isEmpty) return;
    _builder.add(bytes is Uint8List ? bytes : Uint8List.fromList(bytes));
  }

  /// Clears all buffered bytes.
  void clearData() => _builder.clear();

  /// Number of accumulated bytes currently in the buffer.
  int get length => _builder.length;

  /// Whether the buffer contains no bytes.
  bool get isEmpty => _builder.isEmpty;

  /// Whether the buffer contains at least one byte.
  bool get isNotEmpty => _builder.isNotEmpty;

  /// Returns a contiguous [Uint8List] snapshot of all accumulated bytes.
  Uint8List toBytes() => _builder.toBytes();

  /// Returns the accumulated bytes (retained for backwards compatibility).
  Uint8List getData() => _builder.toBytes();
}

import 'dart:async';
import 'dart:typed_data';

import 'package:fluetooth_plus/fluetooth_plus.dart';

import 'async/async_esc_pos_printer.dart';
import 'connection/device_connection.dart';
import 'esc_pos_charset_encoding.dart';
import 'esc_pos_printer_commands.dart';
import 'esc_pos_printer_size.dart';
import 'exceptions/esc_pos_connection_exception.dart';
import 'html/html_converter.dart';
import 'models/batch_print_options.dart';
import 'models/connection_status.dart';
import 'models/html_receipt_style.dart';
import 'models/paper_size.dart';
import 'receipt/esc_pos_receipt_renderer.dart';
import 'receipt/receipt_alignment.dart';
import 'receipt/receipt_barcode_type.dart';
import 'receipt/receipt_node.dart';
import 'receipt/receipt_section_text.dart';
import 'textparser/printer_text_parser_img.dart';

export 'package:fluetooth_plus/fluetooth_plus.dart'
    show
        FluetoothAdapterState,
        FluetoothAdapterStateEvent,
        FluetoothConnectionEvent,
        FluetoothConnectionState,
        FluetoothDevice,
        FluetoothErrorCode,
        FluetoothEvent,
        FluetoothException;

/// High-level client for discovering, connecting to, previewing, and printing
/// ESC/POS receipts on Bluetooth thermal printers via `fluetooth_plus`.
///
/// Use [EasyThermalPrinter.instance] for shared app-wide access, or instantiate
/// [EasyThermalPrinter()] directly for isolated configurations or unit tests.
class EasyThermalPrinter {
  /// Creates an [EasyThermalPrinter] instance with configurable paper metrics,
  /// character encoding, and optional BLE write pacing defaults.
  EasyThermalPrinter({
    Fluetooth? fluetooth,
    PaperSize paperSize = PaperSize.mm58,
    this.dpi = printerDpi,
    EscPosCharsetEncoding? charsetEncoding,
    this.defaultChunkSize,
    this.defaultChunkDelay = Duration.zero,
  })  : _fluetooth = fluetooth ?? Fluetooth.instance,
        _paperSize = paperSize,
        _charsetEncoding = charsetEncoding ?? EscPosCharsetEncoding.windows1252;

  static final EasyThermalPrinter _instance = EasyThermalPrinter();

  /// Shared singleton instance.
  static EasyThermalPrinter get instance => _instance;

  /// Standard thermal receipt printer resolution (203 DPI / 8 dots per mm).
  static const int printerDpi = 203;

  final Fluetooth _fluetooth;

  /// Printer resolution in dots per inch.
  final int dpi;

  /// Optional default byte chunk size forwarded to [Fluetooth.sendBytes].
  final int? defaultChunkSize;

  /// Optional default inter-chunk delay forwarded to [Fluetooth.sendBytes].
  final Duration defaultChunkDelay;

  PaperSize _paperSize;
  EscPosCharsetEncoding _charsetEncoding;
  List<FluetoothDevice> _connectedDevices = const <FluetoothDevice>[];
  StreamSubscription<FluetoothConnectionEvent>? _connectionSub;

  /// Active paper size preset (`mm58` or `mm80`).
  PaperSize get paperSize => _paperSize;

  /// Active character set encoding.
  EscPosCharsetEncoding get charsetEncoding => _charsetEncoding;

  /// Printable width in millimeters (`48.0` for 58mm, `72.0` for 80mm).
  double get printerWidth => _paperSize.widthMM;

  /// Default Font A characters per line (`32` for 58mm, `48` for 80mm).
  int get printerNbrCharactersPerLine => _paperSize.charactersPerLine;

  /// Current [EscPosPrinterSize] descriptor derived from [paperSize] and [dpi].
  EscPosPrinterSize get printerSize => EscPosPrinterSize(
        dpi,
        printerWidth,
        printerNbrCharactersPerLine,
      );

  /// Snapshot of connected printers from the most recent connection operation
  /// or [connectionEvents] update.
  List<FluetoothDevice> get connectedDevices =>
      List<FluetoothDevice>.unmodifiable(_connectedDevices);

  /// Updates the active [PaperSize] (`mm58` or `mm80`).
  void setPaperSize(PaperSize paperSize) {
    _paperSize = paperSize;
  }

  /// Updates the active [EscPosCharsetEncoding] used when encoding receipt text.
  void setCharsetEncoding(EscPosCharsetEncoding encoding) {
    _charsetEncoding = encoding;
  }

  /// Whether Bluetooth is available, powered on, and authorized on the host.
  Future<bool> get isAvailable => _fluetooth.isAvailable;

  /// Checks whether required Bluetooth runtime permissions are granted.
  Future<bool> hasPermissions() => _fluetooth.hasPermissions();

  /// Prompts the user for required Bluetooth runtime permissions if needed.
  Future<bool> requestPermissions() => _fluetooth.requestPermissions();

  /// Broadcast stream of all adapter and peripheral state events.
  Stream<FluetoothEvent> get events => _fluetooth.events;

  /// Broadcast stream of Bluetooth peripheral connection state transitions.
  Stream<FluetoothConnectionEvent> get connectionEvents {
    _ensureConnectionTracking();
    return _fluetooth.connectionEvents;
  }

  /// Broadcast stream of host Bluetooth adapter power/authorization states.
  Stream<FluetoothAdapterState> get adapterStateStream =>
      _fluetooth.adapterStateStream;

  void _ensureConnectionTracking() {
    if (_connectionSub != null) return;
    try {
      _connectionSub = _fluetooth.connectionEvents.listen(
        (FluetoothConnectionEvent event) {
          switch (event.state) {
            case FluetoothConnectionState.connected:
              if (!_connectedDevices
                  .any((FluetoothDevice d) => d.id == event.device.id)) {
                _connectedDevices = <FluetoothDevice>[
                  ..._connectedDevices,
                  event.device,
                ];
              }
            case FluetoothConnectionState.disconnected:
              _connectedDevices = _connectedDevices
                  .where((FluetoothDevice d) => d.id != event.device.id)
                  .toList(growable: false);
            case FluetoothConnectionState.connecting:
              break;
          }
        },
        onError: (_) {},
      );
    } on Object {
      // Safe fallback when platform event channels are unavailable in pure-Dart tests.
    }
  }

  /// Releases any internal stream subscriptions held by this instance.
  Future<void> dispose() async {
    await _connectionSub?.cancel();
    _connectionSub = null;
  }

  /// Discovers available Bluetooth printers.
  ///
  /// - **Android**: Returns paired Bluetooth Classic devices.
  /// - **iOS**: Scans nearby BLE peripherals for [scanDuration].
  Future<List<FluetoothDevice>> scan({
    Duration scanDuration = const Duration(seconds: 3),
  }) {
    return _fluetooth.getAvailableDevices(scanDuration: scanDuration);
  }

  /// Queries currently connected Bluetooth devices from the platform layer.
  Future<List<FluetoothDevice>> getConnectedDevices() async {
    final List<FluetoothDevice> devices =
        await _fluetooth.getConnectedDevices();
    _connectedDevices = List<FluetoothDevice>.unmodifiable(devices);
    return _connectedDevices;
  }

  /// Returns `true` if [deviceId] is currently connected.
  Future<bool> isConnected(String deviceId) => _fluetooth.isConnected(deviceId);

  /// Connects to [device] within [timeout], returning a typed [ConnectionStatus].
  Future<ConnectionStatus> connect(
    FluetoothDevice device, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    _ensureConnectionTracking();
    try {
      await _fluetooth.connect(device.id, timeout: timeout);
      await getConnectedDevices();
      return ConnectionStatus.connected;
    } on FluetoothException catch (error) {
      return ConnectionStatus.fromFluetoothError(error.code);
    } on TimeoutException {
      return ConnectionStatus.timeout;
    } on Object {
      return ConnectionStatus.failed;
    }
  }

  /// Disconnects a specific printer identified by [uuid].
  Future<ConnectionStatus> disconnect(String uuid) async {
    await _fluetooth.disconnectDevice(uuid);
    await getConnectedDevices();
    return ConnectionStatus.disconnected;
  }

  /// Disconnects all currently connected Bluetooth printers.
  Future<ConnectionStatus> disconnectAll() async {
    await _fluetooth.disconnect();
    _connectedDevices = const <FluetoothDevice>[];
    return ConnectionStatus.disconnected;
  }

  /// Converts printer dots/pixels to millimeters at [dpi].
  int pxToMM(int pixel) {
    return (pixel * EscPosPrinterSize.inchToMM / dpi).round();
  }

  /// Converts millimeters to printer dots/pixels at [dpi].
  int mmToPx(int mm) {
    return (mm * dpi / EscPosPrinterSize.inchToMM).round();
  }

  /// Compiles a [ReceiptSectionText] into raw ESC/POS bytes without sending
  /// them over Bluetooth.
  Future<Uint8List> buildReceiptBytes(
    ReceiptSectionText receipt, {
    int feedCount = 0,
    int feedDots = 0,
    bool useCut = false,
    bool fullCut = false,
    bool useRaster = true,
    bool ditherImages = false,
    bool openDrawer = false,
  }) {
    return EscPosReceiptRenderer.render(
      receipt.nodes,
      printerSize: printerSize,
      charsetEncoding: _charsetEncoding,
      feedCount: feedCount,
      feedDots: feedDots,
      useCut: useCut,
      fullCut: fullCut,
      useRaster: useRaster,
      ditherImages: ditherImages,
      openDrawer: openDrawer,
    );
  }

  /// Renders and sends [receiptSectionText] to the connected printer [uuid].
  ///
  /// Throws [EscPosConnectionException] if the printer is not connected or if
  /// Bluetooth transmission fails.
  Future<void> printReceiptText(
    ReceiptSectionText receiptSectionText,
    String uuid, {
    int feedCount = 0,
    int feedDots = 0,
    bool useCut = false,
    bool fullCut = false,
    bool useRaster = true,
    bool ditherImages = false,
    bool openDrawer = false,
    BatchPrintOptions? batchPrintOptions,
    int? chunkSize,
    Duration? chunkDelay,
  }) async {
    final BatchPrintOptions batchOptions =
        batchPrintOptions ?? BatchPrintOptions.full;
    final List<BatchSlice> slices =
        batchOptions.ranges(receiptSectionText.contentLength).toList();

    for (int i = 0; i < slices.length; i++) {
      final BatchSlice slice = slices[i];
      final ReceiptSectionText section =
          receiptSectionText.getSection(slice.start, slice.end);

      final Uint8List bytes = await EscPosReceiptRenderer.render(
        section.nodes,
        printerSize: printerSize,
        charsetEncoding: _charsetEncoding,
        feedCount: slice.isLast ? feedCount : batchOptions.feedCount,
        feedDots: slice.isLast ? feedDots : 0,
        useCut: slice.isLast ? useCut : batchOptions.useCut,
        fullCut: fullCut,
        useRaster: useRaster,
        ditherImages: ditherImages,
        openDrawer: slice.isLast && openDrawer,
      );

      await sendRawBytes(
        bytes,
        uuid,
        chunkSize: chunkSize,
        chunkDelay: chunkDelay,
      );

      if (!slice.isLast && batchOptions.delay > Duration.zero) {
        await Future<void>.delayed(batchOptions.delay);
      }
    }
  }

  /// Compiles DantSu-style tagged [formattedText] into ESC/POS bytes and sends
  /// them to [uuid].
  Future<void> printFormattedMarkup(
    String formattedText,
    String uuid, {
    int feedCount = 0,
    int feedDots = 0,
    bool useCut = false,
    bool openDrawer = false,
    int? chunkSize,
    Duration? chunkDelay,
  }) async {
    final DeviceConnection localConnection = DeviceConnection();
    final AsyncEscPosPrinter parserPrinter = AsyncEscPosPrinter(
      localConnection,
      dpi,
      printerWidth,
      printerNbrCharactersPerLine,
      charsetEncoding: _charsetEncoding,
    )..addTextToPrint(formattedText);

    final Uint8List payload = await parserPrinter.parsedToBytes(
      feedCount: feedCount,
      feedDots: feedDots,
      useCut: useCut,
      openDrawer: openDrawer,
    );

    await sendRawBytes(
      payload,
      uuid,
      chunkSize: chunkSize,
      chunkDelay: chunkDelay,
    );
  }

  /// Prints PNG/JPEG image [bytes] on the connected printer [uuid].
  Future<void> printReceiptImage(
    List<int> bytes,
    String uuid, {
    int width = 200,
    ReceiptAlignment alignment = ReceiptAlignment.center,
    int feedCount = 0,
    bool useCut = false,
    bool useRaster = true,
    bool dither = false,
    bool openDrawer = false,
    int? chunkSize,
    Duration? chunkDelay,
  }) async {
    final Uint8List payload = await EscPosReceiptRenderer.render(
      <ReceiptNode>[
        ReceiptImageNode(
          bytes: bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
          width: width,
          alignment: alignment,
        ),
      ],
      printerSize: printerSize,
      charsetEncoding: _charsetEncoding,
      feedCount: feedCount,
      useCut: useCut,
      useRaster: useRaster,
      ditherImages: dither,
      openDrawer: openDrawer,
    );

    await sendRawBytes(
      payload,
      uuid,
      chunkSize: chunkSize,
      chunkDelay: chunkDelay,
    );
  }

  /// Prints a QR code encoding [data] on the connected printer [uuid].
  Future<void> printQR(
    String data,
    String uuid, {
    int size = 200,
    ReceiptAlignment alignment = ReceiptAlignment.center,
    int feedCount = 0,
    bool useCut = false,
    bool useRaster = true,
    bool openDrawer = false,
    int? chunkSize,
    Duration? chunkDelay,
  }) async {
    final Uint8List payload = await EscPosReceiptRenderer.render(
      <ReceiptNode>[
        ReceiptQRNode(
          data: data,
          size: size,
          alignment: alignment,
        ),
      ],
      printerSize: printerSize,
      charsetEncoding: _charsetEncoding,
      feedCount: feedCount,
      useCut: useCut,
      useRaster: useRaster,
      openDrawer: openDrawer,
    );

    await sendRawBytes(
      payload,
      uuid,
      chunkSize: chunkSize,
      chunkDelay: chunkDelay,
    );
  }

  /// Prints a 1D barcode encoding [data] on the connected printer [uuid].
  Future<void> printBarcode(
    String data,
    String uuid, {
    ReceiptBarcodeType type = ReceiptBarcodeType.code128,
    int? width,
    int height = 70,
    ReceiptAlignment alignment = ReceiptAlignment.center,
    bool showText = true,
    int feedCount = 0,
    bool useCut = false,
    bool openDrawer = false,
    int? chunkSize,
    Duration? chunkDelay,
  }) async {
    final Uint8List payload = await EscPosReceiptRenderer.render(
      <ReceiptNode>[
        ReceiptBarcodeNode(
          data: data,
          type: type,
          widthPx: width,
          heightPx: height,
          alignment: alignment,
          showText: showText,
        ),
      ],
      printerSize: printerSize,
      charsetEncoding: _charsetEncoding,
      feedCount: feedCount,
      useCut: useCut,
      openDrawer: openDrawer,
    );

    await sendRawBytes(
      payload,
      uuid,
      chunkSize: chunkSize,
      chunkDelay: chunkDelay,
    );
  }

  /// Sends raw ESC/POS [bytes] to [uuid], throwing [EscPosConnectionException]
  /// if the device is disconnected or the write fails.
  Future<void> sendRawBytes(
    List<int> bytes,
    String uuid, {
    int? chunkSize,
    Duration? chunkDelay,
  }) async {
    if (bytes.isEmpty) return;

    try {
      final bool connected = await _fluetooth.isConnected(uuid);
      if (!connected) {
        throw EscPosConnectionException(
          'Printer "$uuid" is not connected.',
        );
      }

      await _fluetooth.sendBytes(
        bytes,
        uuid,
        chunkSize: chunkSize ?? defaultChunkSize,
        chunkDelay: chunkDelay ?? defaultChunkDelay,
      );
    } on EscPosConnectionException {
      rethrow;
    } on FluetoothException catch (error) {
      throw EscPosConnectionException(
        'Bluetooth write failed (${error.code.name}): ${error.message}',
        cause: error,
      );
    } on Object catch (error) {
      throw EscPosConnectionException(
        'Failed to send print data to "$uuid": $error',
        cause: error,
      );
    }
  }

  /// Converts a base64-encoded image to an ESC/POS hexadecimal string.
  String base64toHexadecimal(
    String data,
    int size, {
    bool useRaster = true,
  }) {
    return PrinterTextParserImg.base64ImageToHexadecimalString(
      printerSize,
      data,
      false,
      size,
      useRaster: useRaster,
    );
  }

  /// Renders a structured [ReceiptSectionText] directly into an HTML preview
  /// document styled with [style] (defaults to [HtmlReceiptStyle.classic]).
  String previewReceiptHtml(
    ReceiptSectionText receipt, {
    HtmlReceiptStyle style = HtmlReceiptStyle.classic,
  }) =>
      HtmlConverter.convertReceipt(
        receipt,
        receiptWidthPx: style.receiptWidthPx,
        printerDpi: dpi,
        style: style,
      );

  /// Converts DantSu-compatible tagged [formattedText] into an HTML preview
  /// document styled with [style] (defaults to [HtmlReceiptStyle.classic]).
  String convertToHtml(
    String formattedText, {
    HtmlReceiptStyle style = HtmlReceiptStyle.classic,
  }) =>
      HtmlConverter.convertToHtmlReceipt(
        formattedText,
        receiptWidthPx: style.receiptWidthPx,
        printerDpi: dpi,
        style: style,
      );
}

/// Convenience re-export of [EscPosPrinterCommands] constants for raw command
/// composition.
typedef EscPosCommands = EscPosPrinterCommands;

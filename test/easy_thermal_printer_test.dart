import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:easy_thermal_printer/easy_thermal_printer.dart';
import 'package:fluetooth_plus/fluetooth_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class FakeFluetoothPlatform extends FluetoothPlatform
    with MockPlatformInterfaceMixin {
  bool available = true;
  bool permissionsGranted = true;
  List<FluetoothDevice> availableDevices = <FluetoothDevice>[];
  final Set<String> connectedIds = <String>{};
  final List<Uint8List> sentPayloads = <Uint8List>[];
  final List<int?> sentChunkSizes = <int?>[];
  final List<Duration> sentChunkDelays = <Duration>[];
  Duration? lastScanDuration;
  Duration? lastConnectTimeout;
  FluetoothException? connectError;
  FluetoothException? writeError;

  final StreamController<FluetoothEvent> eventController =
      StreamController<FluetoothEvent>.broadcast();

  @override
  Future<bool> get isAvailable async => available;

  @override
  Future<bool> hasPermissions() async => permissionsGranted;

  @override
  Future<bool> requestPermissions() async => permissionsGranted;

  @override
  Future<List<FluetoothDevice>> getAvailableDevices({
    Duration scanDuration = const Duration(seconds: 3),
  }) async {
    lastScanDuration = scanDuration;
    return availableDevices;
  }

  @override
  Future<FluetoothDevice> connect(
    String deviceId, {
    Duration timeout = const Duration(seconds: 10),
  }) async {
    lastConnectTimeout = timeout;
    if (connectError != null) {
      throw connectError!;
    }
    connectedIds.add(deviceId);
    final FluetoothDevice device = availableDevices.firstWhere(
      (FluetoothDevice d) => d.id == deviceId,
      orElse: () => FluetoothDevice(id: deviceId, name: 'Mock Printer'),
    );
    eventController.add(
      FluetoothConnectionEvent(
        device: device,
        state: FluetoothConnectionState.connected,
      ),
    );
    return device;
  }

  @override
  Future<bool> isConnected(String deviceId) async =>
      connectedIds.contains(deviceId);

  @override
  Future<List<FluetoothDevice>> getConnectedDevices() async {
    return availableDevices
        .where((FluetoothDevice d) => connectedIds.contains(d.id))
        .toList();
  }

  @override
  Future<void> sendBytes(
    List<int> bytes,
    String deviceId, {
    int? chunkSize,
    Duration chunkDelay = Duration.zero,
  }) async {
    if (writeError != null) {
      throw writeError!;
    }
    if (!connectedIds.contains(deviceId)) {
      throw const FluetoothException(
        code: FluetoothErrorCode.notConnected,
        message: 'Device is not connected',
      );
    }
    sentPayloads.add(Uint8List.fromList(bytes));
    sentChunkSizes.add(chunkSize);
    sentChunkDelays.add(chunkDelay);
  }

  @override
  Future<void> disconnectDevice(String deviceId) async {
    connectedIds.remove(deviceId);
    eventController.add(
      FluetoothConnectionEvent(
        device: FluetoothDevice(id: deviceId, name: 'Mock Printer'),
        state: FluetoothConnectionState.disconnected,
      ),
    );
  }

  @override
  Future<void> disconnect() async {
    connectedIds.clear();
  }

  @override
  Stream<FluetoothEvent> get events => eventController.stream;

  Future<void> dispose() => eventController.close();
}

Uint8List _createSamplePng({
  int width = 16,
  int height = 16,
  bool transparentBackground = false,
}) {
  final img.Image canvas = img.Image(
    width: width,
    height: height,
    numChannels: 4,
  );
  for (int y = 0; y < height; y++) {
    for (int x = 0; x < width; x++) {
      final bool isCenter = x >= 4 && x < 12 && y >= 4 && y < 12;
      if (isCenter) {
        canvas.setPixelRgba(x, y, 0, 0, 0, 255);
      } else if (transparentBackground) {
        canvas.setPixelRgba(x, y, 0, 0, 0, 0);
      } else {
        canvas.setPixelRgba(x, y, 255, 255, 255, 255);
      }
    }
  }
  return img.encodePng(canvas);
}

bool _containsSubsequence(List<int> haystack, List<int> needle) {
  if (needle.isEmpty) return true;
  if (haystack.length < needle.length) return false;
  for (int i = 0; i <= haystack.length - needle.length; i++) {
    bool match = true;
    for (int j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return true;
  }
  return false;
}

void main() {
  group('DeviceConnection', () {
    test('accumulates chunks in order and clears cleanly', () {
      final DeviceConnection conn = DeviceConnection();
      expect(conn.isEmpty, isTrue);

      conn
        ..write(<int>[0x1B, 0x40])
        ..write(<int>[0x41, 0x42, 0x43]);

      expect(conn.length, 5);
      expect(conn.toBytes(), <int>[0x1B, 0x40, 0x41, 0x42, 0x43]);

      conn.clearData();
      expect(conn.isEmpty, isTrue);
      expect(conn.toBytes(), isEmpty);
    });
  });

  group('EscPosCharsetEncoding', () {
    test('encodes Windows-1252 symbols to single bytes without UTF-8 mojibake',
        () {
      final EscPosCharsetEncoding win1252 = EscPosCharsetEncoding.windows1252;
      expect(win1252.command, <int>[0x1B, 0x74, 16]);

      // '×' = 0xD7, '€' = 0x80, '°' = 0xB0, 'é' = 0xE9 in Windows-1252
      final Uint8List encoded = win1252.encode('2× €10 °C é');
      expect(
        encoded,
        <int>[0x32, 0xD7, 0x20, 0x80, 0x31, 0x30, 0x20, 0xB0, 0x43, 0x20, 0xE9],
      );
    });

    test('replaces unsupported emoji with ? by default and throws when strict',
        () {
      final EscPosCharsetEncoding win1252 = EscPosCharsetEncoding.windows1252;
      expect(win1252.encode('Hi 🙏'), <int>[0x48, 0x69, 0x20, 0x3F]);
      expect(
        () => win1252.encode('Hi 🙏', allowFallback: false),
        throwsA(isA<EscPosEncodingException>()),
      );
    });
  });

  group('EscPosPrinterCommands & Rasterizer', () {
    test('GS v 0 composites transparent PNG pixels over white paper', () {
      final img.Image transparentImg =
          img.decodePng(_createSamplePng(transparentBackground: true))!;
      final Uint8List raster =
          EscPosPrinterCommands.imageToRasterBytes(transparentImg);

      // Header: 1D 76 30 00 xL=02 xH=00 yL=10 yH=00 (16x16 => 2 bytes/row * 16 rows)
      expect(raster.sublist(0, 8), <int>[
        0x1D,
        0x76,
        0x30,
        0x00,
        0x02,
        0x00,
        0x10,
        0x00,
      ]);
      // Row 0 is completely transparent => 0x00, 0x00 (white/unprinted, NOT black!)
      expect(raster.sublist(8, 10), <int>[0x00, 0x00]);
      // Row 6 has black pixels at x=4..11 => 0x0F, 0xF0
      final int row6Start = 8 + (6 * 2);
      expect(raster.sublist(row6Start, row6Start + 2), <int>[0x0F, 0xF0]);
    });

    test('splits tall GS v 0 images into multiple bands', () {
      final img.Image tall = img.Image(width: 8, height: 300);
      img.fill(tall, color: img.ColorRgb8(0, 0, 0));
      final Uint8List raster = EscPosPrinterCommands.imageToRasterBytes(
        tall,
        maxBandHeight: 128,
      );

      // First band header: height = 128 (0x80, 0x00)
      expect(raster.sublist(0, 8), <int>[
        0x1D,
        0x76,
        0x30,
        0x00,
        0x01,
        0x00,
        0x80,
        0x00,
      ]);
      // Total bytes: 3 bands -> (8+128) + (8+128) + (8+44) = 324
      expect(raster.length, 324);
    });

    test('distinguishes ESC J dot feed from ESC d line feed and chunks > 255',
        () {
      final DeviceConnection conn = DeviceConnection();
      EscPosPrinterCommands(conn)
        ..feedDots(300)
        ..feedLines(3);

      expect(conn.toBytes(), <int>[
        0x1B, 0x4A, 255, // ESC J 255 dots
        0x1B, 0x4A, 45, // ESC J 45 dots
        0x1B, 0x64, 3, // ESC d 3 lines
      ]);
    });
  });

  group('Barcodes & QR Codes', () {
    final EscPosPrinterSize size58 = EscPosPrinterSize(203, 48.0, 32);

    test('Barcode128 prepends {B code-set selector automatically', () {
      final Barcode128 b1 = Barcode128(size58, 'INV123', 0, 12, 2);
      expect(b1.code, '{BINV123');
      expect(b1.codeLength, 8);

      final Barcode128 b2 = Barcode128(size58, '{C123456', 0, 12, 2);
      expect(b2.code, '{C123456');
    });

    test('BarcodeEAN13 computes modulo-10 check digit and rejects non-digits',
        () {
      final BarcodeEAN13 ean = BarcodeEAN13(size58, '590123412345', 0, 12, 2);
      expect(ean.code, '5901234123457');

      expect(
        () => BarcodeEAN13(size58, '59012341234X', 0, 12, 2),
        throwsA(isA<EscPosBarcodeException>()),
      );
    });

    test('BarcodeUPCE rejects non-numeric characters', () {
      expect(
        () => BarcodeUPCE(size58, 'ABCDEF', 0, 12, 2),
        throwsA(isA<EscPosBarcodeException>()),
      );
      final BarcodeUPCE valid = BarcodeUPCE(size58, '012345', 0, 12, 2);
      expect(valid.code, '012345');
    });

    test('QR generator emits GS v 0 raster command and rejects empty payload',
        () {
      final Uint8List qrBytes = EscPosPrinterCommands.convertQRCodeToBytes(
          'https://example.com', 160);
      expect(qrBytes.sublist(0, 4), <int>[0x1D, 0x76, 0x30, 0x00]);
      expect(
        () => EscPosPrinterCommands.convertQRCodeToBytes('', 160),
        throwsA(isA<EscPosBarcodeException>()),
      );
    });
  });

  group('ReceiptSectionText, EscPosReceiptRenderer & HtmlConverter', () {
    test(
        'renders all four ReceiptTextSizeType tiers with distinct ESC/POS codes',
        () async {
      final ReceiptSectionText receipt = ReceiptSectionText()
        ..addText('Small', size: ReceiptTextSizeType.small)
        ..addText('Medium', size: ReceiptTextSizeType.medium)
        ..addText('Large', size: ReceiptTextSizeType.large)
        ..addText('Extra', size: ReceiptTextSizeType.extraLarge);

      final Uint8List bytes = await EscPosReceiptRenderer.render(
        receipt.nodes,
        printerSize: EscPosPrinterSize(203, 48.0, 32),
      );

      // Font B (1B 4D 01) used for small
      expect(_containsSubsequence(bytes, <int>[0x1B, 0x4D, 0x01]), isTrue);
      // Font A (1B 4D 00) + normal (1D 21 00)
      expect(_containsSubsequence(bytes, <int>[0x1D, 0x21, 0x00]), isTrue);
      // Double-height (1D 21 01) for large
      expect(_containsSubsequence(bytes, <int>[0x1D, 0x21, 0x01]), isTrue);
      // Double-width + double-height (1D 21 11) for extraLarge
      expect(_containsSubsequence(bytes, <int>[0x1D, 0x21, 0x11]), isTrue);
    });

    test('HTML preview renders PNG images, 80mm dividers, and escapes XSS tags',
        () {
      final Uint8List samplePng = _createSamplePng();
      final ReceiptSectionText receipt = ReceiptSectionText()
        ..addImageBytes(samplePng, width: 180)
        ..addText('Promo <script>alert(1)</script> & Save')
        ..addSpacer(useDashed: true)
        ..addBarcode('12345678')
        ..addQR('HELLO');

      final String astHtml = HtmlConverter.convertReceipt(
        receipt,
        receiptWidthPx: PaperSize.mm80.widthPx(),
      );
      expect(astHtml, contains('data:image/png;base64,'));
      expect(astHtml, contains('width="180"'));
      expect(astHtml,
          contains('&lt;script&gt;alert(1)&lt;/script&gt; &amp; Save'));
      expect(astHtml, isNot(contains('<script>')));
      expect(astHtml, contains('<hr>'));

      // Also verify string markup conversion for 80mm (48 dashes) + image + escaping
      final String markup = receipt.getContent(0, null, 48);
      final String markupHtml = HtmlConverter.convertToHtmlReceipt(
        markup,
        receiptWidthPx: PaperSize.mm80.widthPx(),
      );
      expect(markupHtml, contains('data:image/png;base64,'));
      expect(markupHtml, contains('<hr>'));
      expect(markupHtml, isNot(contains('<script>')));
    });

    test(
        'defaults to HtmlReceiptStyle.classic full-bleed 576px CSS and supports thermalCard preset',
        () {
      final ReceiptSectionText receipt = ReceiptSectionText()
        ..addText('Store Header', style: ReceiptTextStyleType.bold)
        ..addLeftRightText('Total', 'Rp10.000');

      final EasyThermalPrinter printer = EasyThermalPrinter();

      final String classicHtml = printer.previewReceiptHtml(receipt);
      expect(
          classicHtml, contains('font-family: Helvetica, Arial, sans-serif;'));
      expect(classicHtml, contains('font-size: 1.8em;'));
      expect(classicHtml, contains('width: 576px;'));
      expect(classicHtml, contains('margin: 0;'));
      expect(classicHtml, contains('border-radius: 0px;'));
      expect(classicHtml, isNot(contains('font-size: 14px;')));
      expect(classicHtml, isNot(contains('box-shadow:')));

      final String cardHtml = printer.convertToHtml(
        receipt.getContent(),
        style: HtmlReceiptStyle.thermalCard,
      );
      expect(cardHtml,
          contains("font-family: 'Courier New', Courier, monospace;"));
      expect(cardHtml, contains('font-size: 14px;'));
      expect(cardHtml, contains('width: 384px;'));
      expect(cardHtml, contains('margin: 16px auto;'));
      expect(cardHtml, contains('border-radius: 8px;'));
      expect(cardHtml, contains('box-shadow: 0 2px 10px rgba(0,0,0,0.08);'));

      final HtmlReceiptStyle custom =
          HtmlReceiptStyle.thermalCard.copyWith(receiptWidthPx: 576);
      expect(custom.receiptWidthPx, 576);
      expect(custom.fullBleed, isFalse);
      expect(custom, isNot(equals(HtmlReceiptStyle.thermalCard)));
    });
  });

  group('PrinterTextParser regressions', () {
    test('closing </b> preserves outer <font color="bg-black"> reverse color',
        () {
      final DeviceConnection conn = DeviceConnection();
      final EscPosPrinter printer =
          EscPosPrinter(conn, null, null, 203, 48.0, 32);

      printer.printFormattedTextSync(
        '[L]<font color="bg-black"><b>Bold</b> StillReversed</font>',
      );

      final Uint8List bytes = conn.toBytes();
      final List<int> labelBytes = ascii.encode(' StillReversed');
      // Reverse mode (1D 42 01) must not be turned off (1D 42 00) before ' StillReversed'
      final int reverseOnIdx =
          _indexOfSubsequence(bytes, <int>[0x1D, 0x42, 0x01]);
      final int textIdx = _indexOfSubsequence(bytes, labelBytes);
      expect(reverseOnIdx, isNonNegative);
      expect(textIdx, greaterThan(reverseOnIdx));

      final Uint8List between = bytes.sublist(reverseOnIdx + 3, textIdx);
      expect(_containsSubsequence(between, <int>[0x1D, 0x42, 0x00]), isFalse);
    });

    test('unclosed attribute quote does not throw RangeError', () {
      final DeviceConnection conn = DeviceConnection();
      final EscPosPrinter printer =
          EscPosPrinter(conn, null, null, 203, 48.0, 32);

      expect(
        () => printer.printFormattedTextSync("[L]<font size='big>Safe</font>"),
        returnsNormally,
      );
    });

    test(
        'printFormattedTextAndCut throws synchronously before cutting on bad barcode',
        () {
      final DeviceConnection conn = DeviceConnection();
      final EscPosPrinter printer =
          EscPosPrinter(conn, null, null, 203, 48.0, 32);

      expect(
        () => printer.printFormattedTextAndCut(
          "[C]<barcode type='upce'>NOT_DIGITS</barcode>",
          useCut: true,
          openDrawer: true,
        ),
        throwsA(isA<EscPosBarcodeException>()),
      );
      // Neither cut (1D 56) nor cash drawer kick (1B 70) was written
      expect(_containsSubsequence(conn.toBytes(), <int>[0x1D, 0x56]), isFalse);
      expect(_containsSubsequence(conn.toBytes(), <int>[0x1B, 0x70]), isFalse);
    });
  });

  group('EasyThermalPrinter + FluetoothPlatform integration', () {
    late FakeFluetoothPlatform fakePlatform;
    late EasyThermalPrinter printer;
    const FluetoothDevice mockDevice = FluetoothDevice(
      id: 'AA:BB:CC:DD:EE:FF',
      name: 'POS-58',
    );

    setUp(() {
      fakePlatform = FakeFluetoothPlatform()
        ..availableDevices = <FluetoothDevice>[mockDevice];
      FluetoothPlatform.instance = fakePlatform;
      printer = EasyThermalPrinter(
        defaultChunkSize: 180,
        defaultChunkDelay: const Duration(milliseconds: 10),
      );
    });

    tearDown(() async {
      await printer.dispose();
      await fakePlatform.dispose();
    });

    test('maps FluetoothException codes to accurate ConnectionStatus values',
        () async {
      fakePlatform.connectError = const FluetoothException(
        code: FluetoothErrorCode.permissionDenied,
        message: 'BLUETOOTH_CONNECT denied',
      );
      expect(
        await printer.connect(mockDevice),
        ConnectionStatus.permissionDenied,
      );

      fakePlatform.connectError = const FluetoothException(
        code: FluetoothErrorCode.bluetoothUnavailable,
        message: 'Adapter off',
      );
      expect(
        await printer.connect(mockDevice),
        ConnectionStatus.bluetoothUnavailable,
      );

      fakePlatform.connectError = null;
      expect(
        await printer.connect(
          mockDevice,
          timeout: const Duration(seconds: 7),
        ),
        ConnectionStatus.connected,
      );
      expect(fakePlatform.lastConnectTimeout, const Duration(seconds: 7));
      expect(printer.connectedDevices, <FluetoothDevice>[mockDevice]);

      // Hardware disconnect event updates cached connectedDevices automatically
      await fakePlatform.disconnectDevice(mockDevice.id);
      await Future<void>.delayed(Duration.zero);
      expect(printer.connectedDevices, isEmpty);
    });

    test(
        'throws EscPosConnectionException when printing to disconnected device',
        () async {
      final ReceiptSectionText receipt = ReceiptSectionText()..addText('Hello');

      await expectLater(
        printer.printReceiptText(receipt, mockDevice.id),
        throwsA(isA<EscPosConnectionException>()),
      );
    });

    test(
        'batches receipts without duplicate slices, kicks drawer once, and forwards BLE chunking',
        () async {
      await printer.connect(mockDevice);

      final ReceiptSectionText receipt = ReceiptSectionText()
        ..addText('Line 1')
        ..addText('Line 2')
        ..addText('Line 3');

      await printer.printReceiptText(
        receipt,
        mockDevice.id,
        feedCount: 2,
        useCut: true,
        openDrawer: true,
        batchPrintOptions: const BatchPrintOptions(
          10, // Greater than contentLength (3) — must yield exactly 3 slices, not 10!
          delay: Duration(milliseconds: 5),
        ),
      );

      expect(fakePlatform.sentPayloads.length, 3);
      expect(fakePlatform.sentChunkSizes, <int?>[180, 180, 180]);
      expect(
        fakePlatform.sentChunkDelays,
        List<Duration>.filled(3, const Duration(milliseconds: 10)),
      );

      // Drawer pulse (1B 70 00 3C FF) must ONLY appear on the final batch!
      const List<int> drawerPulse = <int>[0x1B, 0x70, 0x00, 0x3C, 0xFF];
      expect(
        _containsSubsequence(fakePlatform.sentPayloads[0], drawerPulse),
        isFalse,
      );
      expect(
        _containsSubsequence(fakePlatform.sentPayloads[1], drawerPulse),
        isFalse,
      );
      expect(
        _containsSubsequence(fakePlatform.sentPayloads[2], drawerPulse),
        isTrue,
      );
    });
  });
}

int _indexOfSubsequence(List<int> haystack, List<int> needle) {
  if (needle.isEmpty) return 0;
  for (int i = 0; i <= haystack.length - needle.length; i++) {
    bool match = true;
    for (int j = 0; j < needle.length; j++) {
      if (haystack[i + j] != needle[j]) {
        match = false;
        break;
      }
    }
    if (match) return i;
  }
  return -1;
}

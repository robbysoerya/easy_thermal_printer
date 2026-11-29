# easy_thermal_printer

[![pub package](https://img.shields.io/pub/v/easy_thermal_printer.svg)](https://pub.dev/packages/easy_thermal_printer)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

A modern Flutter package for **Bluetooth ESC/POS thermal receipt printing** and **HTML receipt preview** on **Android** and **iOS**, powered by [`fluetooth_plus`](https://pub.dev/packages/fluetooth_plus).

---

## Features

- **Typed Receipt Builder (`ReceiptSectionText`)** — Fluent API for styled text (`small` / `medium` / `large` / `extraLarge`, bold, underline, reverse), key/value pairs, weighted multi-column rows, dashed dividers, pixel spacers, PNG/JPEG logos, QR codes, and 1D barcodes (`CODE128`, `EAN-13`, `EAN-8`, `UPC-A`, `UPC-E`).
- **Modern `GS v 0` Rasterizer** — Alpha-aware white-paper compositing (transparent PNG logos never print black boxes), optional Floyd-Steinberg dithering, automatic 256-dot band chunking, and background-isolate (`compute`) image decoding.
- **Accurate Codepage Encoding** — Single-byte ESC/POS codepage support (`windows-1252`, `cp437`, `cp850`, `cp858`, `iso-8859-1`, and `utf-8`) via `package:charset`—printing `×`, `€`, `£`, `°`, and accented Latin cleanly without UTF-8 mojibake.
- **58mm & 80mm Paper Presets** — Built-in sizing for 58mm (`384px` / 32 columns) and 80mm (`576px` / 48 columns) rolls.
- **HTML Receipt Preview** — Direct AST-to-HTML rendering (`previewReceiptHtml`) with XSS-safe escaping, embedded PNG/QR/barcode data URIs, and paper-accurate widths for `flutter_html` or WebView.
- **Full `fluetooth_plus` 2.0 Integration** — Runtime permission helpers, reactive `connectionEvents` and `adapterStateStream`, native connection timeouts, BLE write chunking (`chunkSize` / `chunkDelay`), and typed `EasyThermalPrinterException` errors.

---

## Platform Setup

| Platform | Transport | Discovery | Minimum Version |
|---|---|---|---|
| **Android** | Bluetooth Classic (`RFCOMM / SPP`) | Paired (`bonded`) system devices | `minSdk 21` (Android 5.0+) |
| **iOS** | CoreBluetooth (`BLE GATT`) | Nearby BLE peripheral scan | iOS `13.0+` |

### Installation

```yaml
dependencies:
  easy_thermal_printer: ^2.1.0
```

### Android
`fluetooth_plus` automatically merges `BLUETOOTH`, `BLUETOOTH_ADMIN` (`maxSdkVersion="30"`), and Android 12+ `BLUETOOTH_CONNECT` manifest permissions and handles runtime permission prompts natively.

### iOS
Add `NSBluetoothAlwaysUsageDescription` to `ios/Runner/Info.plist`:

```xml
<key>NSBluetoothAlwaysUsageDescription</key>
<string>Bluetooth is used to connect and print receipts on your thermal printer.</string>
```

---

## Quick Start

```dart
import 'dart:typed_data';
import 'package:easy_thermal_printer/easy_thermal_printer.dart';
import 'package:flutter/services.dart';

final printer = EasyThermalPrinter.instance;

Future<void> printSampleReceipt() async {
  // 1. Configure paper size (mm58 or mm80)
  printer.setPaperSize(PaperSize.mm58);

  // 2. Request runtime Bluetooth permissions & discover printers
  final bool granted = await printer.requestPermissions();
  if (!granted) return;

  final List<FluetoothDevice> devices = await printer.scan(
    scanDuration: const Duration(seconds: 3),
  );
  if (devices.isEmpty) return;

  // 3. Connect with a native timeout
  final ConnectionStatus status = await printer.connect(
    devices.first,
    timeout: const Duration(seconds: 10),
  );
  if (status != ConnectionStatus.connected) return;

  // 4. Build a structured receipt
  final ByteData logo = await rootBundle.load('assets/logo.png');
  final Uint8List logoBytes = logo.buffer.asUint8List();

  final receipt = ReceiptSectionText()
    ..addImageBytes(logoBytes, width: 220)
    ..addSpacer()
    ..addText(
      'EASY COFFEE',
      size: ReceiptTextSizeType.extraLarge,
      style: ReceiptTextStyleType.bold,
    )
    ..addText('Jakarta, Indonesia', size: ReceiptTextSizeType.small)
    ..addSpacer(useDashed: true)
    ..addRow(const [
      ReceiptColumn('Item', weight: 6, style: ReceiptTextStyleType.bold),
      ReceiptColumn('Qty', weight: 2, alignment: ReceiptAlignment.center, style: ReceiptTextStyleType.bold),
      ReceiptColumn('Total', weight: 4, alignment: ReceiptAlignment.right, style: ReceiptTextStyleType.bold),
    ])
    ..addSpacer(useDashed: true)
    ..addRow(const [
      ReceiptColumn('Iced Latte', weight: 6),
      ReceiptColumn('2×', weight: 2, alignment: ReceiptAlignment.center),
      ReceiptColumn('Rp50.000', weight: 4, alignment: ReceiptAlignment.right),
    ])
    ..addSpacer(useDashed: true)
    ..addLeftRightText(
      'Grand Total',
      'Rp50.000',
      leftStyle: ReceiptTextStyleType.bold,
      rightStyle: ReceiptTextStyleType.bold,
      rightSize: ReceiptTextSizeType.large,
    )
    ..addSpacer()
    ..addBarcode('INV20260001')
    ..addQR('https://pub.dev/packages/easy_thermal_printer', size: 180)
    ..addText('Thank you!');

  // 5. Generate HTML for share/download (classic 576px full-bleed by default)
  final String htmlShare = printer.previewReceiptHtml(receipt);

  // Or render as a monospace thermal-paper card for in-app WebView previews:
  final String htmlCard = printer.previewReceiptHtml(
    receipt,
    style: HtmlReceiptStyle.thermalCard,
  );

  // 6. Print receipt (with optional BLE chunk pacing for small RX buffers)
  await printer.printReceiptText(
    receipt,
    devices.first.id,
    feedCount: 3,
    useCut: true,
    chunkSize: 256,
    chunkDelay: const Duration(milliseconds: 10),
  );
}
```

---

## Reactive Streams & Error Handling

```dart
// Monitor printer disconnects (e.g. powered off or out of range)
printer.connectionEvents.listen((FluetoothConnectionEvent event) {
  debugPrint('${event.device.name}: ${event.state.name}');
});

// Catch typed printing exceptions
try {
  await printer.printReceiptText(receipt, device.id, useCut: true);
} on EscPosConnectionException catch (e) {
  debugPrint('Connection/write error: ${e.message}');
} on EasyThermalPrinterException catch (e) {
  debugPrint('Printer error: ${e.message}');
}
```

---

## Migrating from `1.x` to `2.0.0`

1. **SDK Requirements**: Minimum SDK is now Dart `^3.5.0` and Flutter `>=3.24.0` (aligned with `fluetooth_plus` `^2.0.0`).
2. **Typed Errors on Print**: `printReceiptText`, `printReceiptImage`, `printQR`, and `printBarcode` now throw `EscPosConnectionException` when the target printer is disconnected or transmission fails instead of failing silently.
3. **`ConnectionStatus` Variants**: `connect()` now maps Bluetooth failures accurately to `ConnectionStatus.permissionDenied`, `bluetoothUnavailable`, `deviceNotFound`, `timeout`, or `failed`. `ConnectionStatus.disconnected` replaces `ConnectionStatus.disconnect` (`disconnect` is retained as a `@Deprecated` alias).
4. **HTML Preview**: Prefer `printer.previewReceiptHtml(receipt)` over `printer.convertToHtml(receipt.getContent())` for faster, zero-regex AST rendering (`convertToHtml` remains supported and now properly renders images and 80mm dividers).
5. **Removed `zxing_lib`**: QR and barcode image generation is consolidated on `barcode` + `barcode_image` with zero `dart:io` dependencies.

---

## Credits

Inspired by [DantSu/ESCPOS-ThermalPrinter-Android](https://github.com/DantSu/ESCPOS-ThermalPrinter-Android) and [blue_print_pos](https://pub.dev/packages/blue_print_pos).

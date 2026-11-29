# Changelog

## 2.0.0

- **Breaking / Architecture**:
  - Upgraded minimum SDK constraints to Dart `^3.5.0` and Flutter `>=3.24.0` to align with `fluetooth_plus: ^2.0.0`.
  - Replaced string/hex intermediate receipt representation with a typed `ReceiptNode` AST (`ReceiptSectionText.nodes`), direct `EscPosReceiptRenderer`, and direct `HtmlConverter.convertReceipt`.
  - Printing to a disconnected device or encountering a Bluetooth write failure now throws a typed `EscPosConnectionException` (subclass of `EasyThermalPrinterException`) instead of silently no-opping.
  - Updated `ConnectionStatus` to surface `disconnected` (`disconnect` retained as `@Deprecated` alias), `permissionDenied`, `bluetoothUnavailable`, `deviceNotFound`, `timeout`, and `failed`.
  - Removed redundant `zxing_lib` and `dart:io` dependencies; standardized QR and 1D barcode image generation on `barcode` + `barcode_image`.
- **Features**:
  - Integrated `fluetooth_plus` 2.0 APIs: `isAvailable`, `hasPermissions()`, `requestPermissions()`, `connectionEvents`, `adapterStateStream`, native `connect(timeout:)`, configurable `scan(scanDuration:)`, and BLE `chunkSize` / `chunkDelay` write pacing.
  - Made `EasyThermalPrinter` instantiable (`EasyThermalPrinter(...)`) in addition to `EasyThermalPrinter.instance`, using isolated per-job command buffers to prevent concurrent print race conditions.
  - Added modern `GS v 0` (`0x1D 0x76 0x30`) raster bitmap encoder with alpha-over-white compositing, optional Floyd-Steinberg dithering, 256-dot band chunking, and background-isolate (`compute`) execution.
  - Added real single-byte ESC/POS codepage encoding (`windows-1252`, `cp437`, `cp850`, `cp858`, `iso-8859-1`, and `utf-8`) via `package:charset`.
  - Added `ReceiptSectionText.addImageBytes`, `addRow` (weighted multi-column layout), `EasyThermalPrinter.buildReceiptBytes`, `printBarcode`, `sendRawBytes`, and `previewReceiptHtml`.
  - Mapped all four `ReceiptTextSizeType` tiers (`small` Font B, `medium` normal, `large` double-height, `extraLarge` 2× width & height) distinctly in both ESC/POS and HTML output.
- **Bug Fixes**:
  - Fixed unawaited `async` call in `EscPosPrinter.printFormattedTextAndCut` that leaked unhandled async exceptions and executed paper cuts on parse errors.
  - Fixed `DeviceConnection.write` $O(N^2)$ buffer reallocations by switching to `BytesBuilder(copy: false)`.
  - Fixed `ReceiptImage` ↔ `HtmlConverter` incompatibility where PNG logos leaked raw hex into HTML previews, fixed 80mm dashed `<hr>` rendering, and added HTML entity escaping for untrusted text.
  - Fixed `ESC J` (dot feed) vs `ESC d` (line feed) unit mismatch and >255 feed overflow.
  - Fixed `Barcode128` missing `{B` code-set prefix, `BarcodeUPCE` non-digit validation bypass, `</b>` color stack corruption, and unclosed tag quote `RangeError`.
  - Fixed `BatchPrintOptions` duplicate empty slices, awaited `BatchPrintOptions.delay`, and ensured `openDrawer` triggers only on the final batch.

## 1.0.1

- Updated **README.md**

## 1.0.0

- Initial release of **Easy Thermal Printer**
- Support 58mm & 80mm paper size
- Print text, images, barcodes, and QR codes
- Convert receipt to HTML for preview
- Bluetooth device scan, connect, and print
- Example app with live HTML preview

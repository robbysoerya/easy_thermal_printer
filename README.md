# Easy Thermal Printer

[![pub package](https://img.shields.io/pub/v/easy_thermal_printer.svg)](https://pub.dev/packages/easy_thermal_printer)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
[![Flutter](https://img.shields.io/badge/Platform-Flutter-blue)](https://flutter.dev)

A simple Flutter library for Bluetooth thermal printing using ESC/POS commands.  
Supports text, images, QR codes, barcodes, and HTML receipt preview.

---

## 🚀 Features

- 🖨 Print text, images, barcodes, and QR codes
- 📏 Support for 58mm and 80mm paper sizes
- 🔗 Bluetooth scanning, connection, and printing
- 🧾 Convert receipts to HTML for print preview
- 💡 Example app with live receipt preview using `flutter_html`

---

## 📦 Installation

Add this to your `pubspec.yaml`:

```yaml
dependencies:
  easy_thermal_printer:
    git:
      url: https://github.com/robbysoerya/easy_thermal_printer.git
```

---

### 🙏 Credits & Inspiration

This project is a Flutter reimplementation and enhancement inspired by:

- [**DantSu/ESCPOS-ThermalPrinter-Android**](https://github.com/DantSu/ESCPOS-ThermalPrinter-Android)  
  The original Android Java library that provides ESC/POS printing support.

- [**blue_print_pos**](https://pub.dev/packages/blue_print_pos)  
  A Flutter plugin for Bluetooth printing that inspired the Flutter integration layer.

Both projects helped shape the design and features of **Easy Thermal Printer**,
with major rewrites and cross-platform improvements for modern Flutter use.


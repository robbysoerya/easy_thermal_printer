import 'dart:async';
import 'dart:math' as math;

import 'package:easy_thermal_printer/easy_thermal_printer.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_html/flutter_html.dart';
import 'package:intl/intl.dart';

import 'int_extension.dart';

void main() => runApp(const EasyPrinterDemoApp());

class EasyPrinterDemoApp extends StatelessWidget {
  const EasyPrinterDemoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Easy Thermal Printer Demo',
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: Colors.indigo,
      ),
      home: const PrinterHomePage(),
      debugShowCheckedModeBanner: false,
    );
  }
}

class PrinterHomePage extends StatefulWidget {
  const PrinterHomePage({super.key});

  @override
  State<PrinterHomePage> createState() => _PrinterHomePageState();
}

class _PrinterHomePageState extends State<PrinterHomePage> {
  final EasyThermalPrinter _printer = EasyThermalPrinter.instance;

  bool _isBusy = false;
  bool _useThermalCardStyle = false;
  PaperSize _paperSize = PaperSize.mm58;
  List<FluetoothDevice> _devices = const <FluetoothDevice>[];
  List<FluetoothDevice> _connectedDevices = const <FluetoothDevice>[];
  String _htmlPreview = '';

  StreamSubscription<FluetoothConnectionEvent>? _connectionSub;

  @override
  void initState() {
    super.initState();
    _printer.setPaperSize(_paperSize);
    _connectionSub = _printer.connectionEvents.listen((_) async {
      final List<FluetoothDevice> connected =
          await _printer.getConnectedDevices();
      if (mounted) {
        setState(() => _connectedDevices = connected);
      }
    });
    unawaited(_initializeAndRefresh());
  }

  @override
  void dispose() {
    unawaited(_connectionSub?.cancel());
    super.dispose();
  }

  Future<void> _initializeAndRefresh() async {
    await _refreshPreview();
    await _refreshPrinters();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red.shade700 : null,
      ),
    );
  }

  Future<void> _refreshPrinters() async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final bool granted = await _printer.requestPermissions();
      if (!granted) {
        _showSnack('Bluetooth permission was denied.', isError: true);
        return;
      }
      final List<FluetoothDevice> devices = await _printer.scan();
      final List<FluetoothDevice> connected =
          await _printer.getConnectedDevices();
      if (mounted) {
        setState(() {
          _devices = devices;
          _connectedDevices = connected;
        });
      }
    } on Object catch (error) {
      _showSnack('Scan failed: $error', isError: true);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _connect(FluetoothDevice device) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      final ConnectionStatus status = await _printer.connect(device);
      final List<FluetoothDevice> connected =
          await _printer.getConnectedDevices();
      if (mounted) {
        setState(() => _connectedDevices = connected);
      }
      if (status != ConnectionStatus.connected) {
        _showSnack('Connection failed: ${status.name}', isError: true);
      } else {
        _showSnack('Connected to ${device.name}');
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Future<void> _disconnect(FluetoothDevice device) async {
    if (_isBusy) return;
    setState(() => _isBusy = true);
    try {
      await _printer.disconnect(device.id);
      final List<FluetoothDevice> connected =
          await _printer.getConnectedDevices();
      if (mounted) {
        setState(() => _connectedDevices = connected);
      }
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  bool _isConnected(FluetoothDevice device) =>
      _connectedDevices.any((FluetoothDevice d) => d.id == device.id);

  Future<ReceiptSectionText> _buildReceipt({bool useLogo = true}) async {
    final ByteData logoData = await rootBundle.load('assets/image.png');
    final Uint8List logoBytes = logoData.buffer.asUint8List(
      logoData.offsetInBytes,
      logoData.lengthInBytes,
    );

    final ReceiptSectionText receipt = ReceiptSectionText();

    if (useLogo) {
      receipt
        ..addImageBytes(logoBytes, width: 220)
        ..addSpacer();
    }

    receipt
      ..addText(
        'EASY STORE',
        size: ReceiptTextSizeType.extraLarge,
        style: ReceiptTextStyleType.bold,
      )
      ..addText(
        'Wisma 46, Jakarta, Indonesia',
        size: ReceiptTextSizeType.small,
      )
      ..addSpacer()
      ..addLeftRightText('Order No', '#INV-123456')
      ..addLeftRightText(
        'Time',
        DateFormat('HH:mm, dd/MM/yy').format(DateTime.now()),
      )
      ..addSpacer(useDashed: true)
      ..addRow(const <ReceiptColumn>[
        ReceiptColumn('Item', weight: 6, style: ReceiptTextStyleType.bold),
        ReceiptColumn(
          'Qty',
          weight: 2,
          alignment: ReceiptAlignment.center,
          style: ReceiptTextStyleType.bold,
        ),
        ReceiptColumn(
          'Subtotal',
          weight: 4,
          alignment: ReceiptAlignment.right,
          style: ReceiptTextStyleType.bold,
        ),
      ])
      ..addSpacer(useDashed: true);

    final math.Random rng = math.Random(42);
    int total = 0;
    for (int i = 0; i < 4; i++) {
      final int qty = rng.nextInt(4) + 1;
      final int price = 15000 + (i * 5000);
      final int lineTotal = qty * price;
      total += lineTotal;

      receipt.addRow(<ReceiptColumn>[
        ReceiptColumn('Coffee Blend #${i + 1}', weight: 6),
        ReceiptColumn(
          '$qty×',
          weight: 2,
          alignment: ReceiptAlignment.center,
        ),
        ReceiptColumn(
          lineTotal.inIDR,
          weight: 4,
          alignment: ReceiptAlignment.right,
        ),
      ]);
    }

    receipt
      ..addSpacer(useDashed: true)
      ..addLeftRightText(
        'Total',
        total.inIDR,
        leftStyle: ReceiptTextStyleType.bold,
        rightStyle: ReceiptTextStyleType.bold,
        rightSize: ReceiptTextSizeType.large,
      )
      ..addLeftRightText('Payment', 'QRIS / Cash')
      ..addSpacer()
      ..addBarcode('INV123456')
      ..addSpacerPx(12)
      ..addText('Scan QR to verify receipt:')
      ..addQR('https://pub.dev/packages/easy_thermal_printer', size: 180)
      ..addSpacer()
      ..addText('Thank you for your purchase!');

    return receipt;
  }

  Future<void> _refreshPreview() async {
    final ReceiptSectionText receipt = await _buildReceipt();
    final HtmlReceiptStyle style = _useThermalCardStyle
        ? HtmlReceiptStyle.thermalCard.copyWith(
            receiptWidthPx: _paperSize.widthPx(),
          )
        : HtmlReceiptStyle.classic;
    final String html = _printer.previewReceiptHtml(receipt, style: style);
    if (mounted) {
      setState(() => _htmlPreview = html);
    }
  }

  Future<void> _printNow(FluetoothDevice device) async {
    setState(() => _isBusy = true);
    try {
      final ReceiptSectionText receipt = await _buildReceipt();
      await _printer.printReceiptText(
        receipt,
        device.id,
        feedCount: 3,
        useCut: true,
      );
      _showSnack('Receipt printed on ${device.name}');
    } on EasyThermalPrinterException catch (error) {
      _showSnack(error.message, isError: true);
    } finally {
      if (mounted) {
        setState(() => _isBusy = false);
      }
    }
  }

  Widget _buildPrinterPanel() {
    if (_isBusy) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_devices.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.bluetooth_searching, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('No Bluetooth printers found'),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _refreshPrinters,
              icon: const Icon(Icons.refresh),
              label: const Text('Scan Printers'),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemCount: _devices.length,
      itemBuilder: (BuildContext context, int index) {
        final FluetoothDevice device = _devices[index];
        final bool isConnected = _isConnected(device);
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: Icon(
              isConnected ? Icons.print : Icons.print_disabled_outlined,
              color: isConnected ? Colors.green : Colors.grey,
            ),
            title: Text(device.name.isEmpty ? 'Unnamed Printer' : device.name),
            subtitle: Text(device.id),
            trailing: Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                IconButton(
                  icon: const Icon(Icons.print),
                  tooltip: 'Print Receipt',
                  onPressed: isConnected ? () => _printNow(device) : null,
                ),
                FilledButton.tonal(
                  onPressed: isConnected
                      ? () => _disconnect(device)
                      : () => _connect(device),
                  child: Text(isConnected ? 'Disconnect' : 'Connect'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPreviewPanel() {
    return Column(
      children: <Widget>[
        Container(
          color: Theme.of(context).colorScheme.surfaceContainerHighest,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: <Widget>[
              const Icon(Icons.receipt_long, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Live Receipt Preview',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                tooltip: _useThermalCardStyle
                    ? 'Switch to Classic Full-Bleed Style'
                    : 'Switch to Thermal Card Style',
                onPressed: () {
                  setState(
                    () => _useThermalCardStyle = !_useThermalCardStyle,
                  );
                  unawaited(_refreshPreview());
                },
                icon: Icon(
                  _useThermalCardStyle
                      ? Icons.crop_free
                      : Icons.credit_card_outlined,
                ),
              ),
              SegmentedButton<PaperSize>(
                segments: const <ButtonSegment<PaperSize>>[
                  ButtonSegment<PaperSize>(
                    value: PaperSize.mm58,
                    label: Text('58mm'),
                  ),
                  ButtonSegment<PaperSize>(
                    value: PaperSize.mm80,
                    label: Text('80mm'),
                  ),
                ],
                selected: <PaperSize>{_paperSize},
                onSelectionChanged: (Set<PaperSize> selection) {
                  final PaperSize chosen = selection.first;
                  setState(() => _paperSize = chosen);
                  _printer.setPaperSize(chosen);
                  unawaited(_refreshPreview());
                },
              ),
            ],
          ),
        ),
        Expanded(
          child: _htmlPreview.isEmpty
              ? const Center(child: Text('Generating preview...'))
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Html(data: _htmlPreview),
                ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Easy Thermal Printer v2.0'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Refresh Preview',
            onPressed: _refreshPreview,
            icon: const Icon(Icons.visibility),
          ),
          IconButton(
            tooltip: 'Scan Printers',
            onPressed: _isBusy ? null : _refreshPrinters,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          if (constraints.maxWidth >= 720) {
            return Row(
              children: <Widget>[
                Expanded(child: _buildPrinterPanel()),
                const VerticalDivider(width: 1),
                Expanded(child: _buildPreviewPanel()),
              ],
            );
          }
          return DefaultTabController(
            length: 2,
            child: Column(
              children: <Widget>[
                const TabBar(
                  tabs: <Widget>[
                    Tab(icon: Icon(Icons.bluetooth), text: 'Printers'),
                    Tab(icon: Icon(Icons.receipt_long), text: 'HTML Preview'),
                  ],
                ),
                Expanded(
                  child: TabBarView(
                    children: <Widget>[
                      _buildPrinterPanel(),
                      _buildPreviewPanel(),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

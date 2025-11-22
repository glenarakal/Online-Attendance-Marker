import 'package:flutter/material.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:thermal_receipt_printing/models.dart';
import 'package:thermal_receipt_printing/services/add.dart';

class BillingScreen extends StatefulWidget {
  final ShopInfo shop;
  BillingScreen({required this.shop});

  @override
  _BillingScreenState createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  List<BillItem> _items = [];
  List<BluetoothInfo> _devices = [];
  bool _isConnected = false;
  String? _connectedDevice;
  String _printerStatus = 'Not connected';
  int _billNo = 1;

  double get _total => _items.fold(0, (sum, item) => sum + item.amount);

  @override
  void initState() {
    super.initState();
    _requestPermissions();
  }

  Future<void> _requestPermissions() async {
    await [
      Permission.bluetooth,
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
  }

  void _addItem() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => AddItemSheet(onAdd: (item) {
        setState(() => _items.add(item));
      }),
    );
  }

  void _removeItem(int index) {
    setState(() => _items.removeAt(index));
  }

  void _clearBill() {
    setState(() => _items.clear());
  }

  Future<void> _scanPrinters() async {
    final enabled = await PrintBluetoothThermal.bluetoothEnabled;
    if (!enabled) {
      _showSnack('Please enable Bluetooth');
      return;
    }
    final devices = await PrintBluetoothThermal.pairedBluetooths;
    _showPrinterDialog(devices);
  }

  void _showPrinterDialog(List<BluetoothInfo> devices) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Select Printer'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: devices.length,
            itemBuilder: (_, i) {
              final d = devices[i];
              return ListTile(
                leading: Icon(Icons.print),
                title: Text(d.name),
                subtitle: Text(d.macAdress),
                onTap: () {
                  Navigator.pop(context);
                  _connectPrinter(d);
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: Text('Cancel')),
        ],
      ),
    );
  }

  Future<void> _connectPrinter(BluetoothInfo device) async {
    setState(() => _printerStatus = 'Connecting...');
    final result = await PrintBluetoothThermal.connect(macPrinterAddress: device.macAdress);
    setState(() {
      _isConnected = result;
      _connectedDevice = result ? device.name : null;
      _printerStatus = result ? 'Connected: ${device.name}' : 'Connection failed';
    });
  }

  Future<void> _printBill() async {
    if (!_isConnected) {
      _showSnack('Connect printer first');
      return;
    }
    if (_items.isEmpty) {
      _showSnack('Add items to bill');
      return;
    }

    try {
      List<int> bytes = [];
      bytes += [27, 64]; // Initialize

      // Center - Shop Header
      bytes += [27, 97, 1];
      bytes += [27, 69, 1]; // Bold
      bytes += [29, 33, 16]; // Double height
      bytes += _text('${widget.shop.name}\n');
      bytes += [29, 33, 0];
      bytes += [27, 69, 0];

      if (widget.shop.address.isNotEmpty) {
        bytes += _text('${widget.shop.address}\n');
      }
      if (widget.shop.contact.isNotEmpty) {
        bytes += _text('Tel: ${widget.shop.contact}\n');
      }

      bytes += _text('--------------------------------\n');
      bytes += _text('Bill No: $_billNo\n');
      bytes += _text('${_formatDate(DateTime.now())}\n');
      bytes += _text('--------------------------------\n');

      // Header row
      bytes += [27, 97, 0]; // Left align
      bytes += [27, 69, 1]; // Bold
      bytes += _text(_padRow('Item', 'Qty', 'Rate', 'Amt'));
      bytes += [27, 69, 0];
      bytes += _text('--------------------------------\n');

      // Items
      for (var item in _items) {
        bytes += _text(_padRow(
          _truncate(item.name, 10),
          item.qty.toString(),
          item.rate.toStringAsFixed(0),
          item.amount.toStringAsFixed(2),
        ));
      }

      bytes += _text('--------------------------------\n');

      // Total
      bytes += [27, 69, 1];
      bytes += [29, 33, 16];
      bytes += _text(_padTotal('TOTAL:', _total.toStringAsFixed(2)));
      bytes += [29, 33, 0];
      bytes += [27, 69, 0];

      bytes += _text('================================\n');

      // Footer
      bytes += [27, 97, 1];
      bytes += _text('\nThank you for your purchase!\n');
      bytes += _text('Visit again!\n\n\n');

      bytes += [29, 86, 0]; // Cut

      final result = await PrintBluetoothThermal.writeBytes(bytes);
      if (result) {
        _showSnack('Bill printed successfully!');
        setState(() {
          _billNo++;
          _items.clear();
        });
      } else {
        _showSnack('Print failed');
      }
    } catch (e) {
      _showSnack('Error: $e');
    }
  }

  List<int> _text(String s) => s.codeUnits;

  String _truncate(String s, int len) => s.length > len ? s.substring(0, len) : s;

  String _padRow(String c1, String c2, String c3, String c4) {
    return '${c1.padRight(10)}${c2.padLeft(4)}${c3.padLeft(8)}${c4.padLeft(10)}\n';
  }

  String _padTotal(String label, String value) {
    return '${label.padRight(20)}${value.padLeft(12)}\n';
  }

  String _formatDate(DateTime d) {
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year} ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

  void _showSnack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.shop.name),
        actions: [
          IconButton(
            icon: Icon(_isConnected ? Icons.print : Icons.print_disabled,
                color: _isConnected ? Colors.green : null),
            onPressed: _scanPrinters,
            tooltip: 'Connect Printer',
          ),
          IconButton(
            icon: Icon(Icons.delete_outline),
            onPressed: _items.isEmpty ? null : _clearBill,
            tooltip: 'Clear Bill',
          ),
        ],
      ),
      body: Column(
        children: [
          // Printer Status Bar
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
            color: _isConnected ? Colors.green.shade100 : Colors.orange.shade100,
            child: Row(
              children: [
                Icon(_isConnected ? Icons.bluetooth_connected : Icons.bluetooth_disabled,
                    size: 16, color: _isConnected ? Colors.green : Colors.orange),
                SizedBox(width: 8),
                Text(_printerStatus, style: TextStyle(fontSize: 12)),
              ],
            ),
          ),

          // Items List
          Expanded(
            child: _items.isEmpty
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.receipt_long, size: 80, color: Colors.grey.shade300),
                        SizedBox(height: 16),
                        Text('No items added', style: TextStyle(color: Colors.grey)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.all(8),
                    itemCount: _items.length,
                    itemBuilder: (_, i) {
                      final item = _items[i];
                      return Card(
                        child: ListTile(
                          title: Text(item.name, style: TextStyle(fontWeight: FontWeight.w500)),
                          subtitle: Text('${item.qty} x ₹${item.rate.toStringAsFixed(2)}'),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text('₹${item.amount.toStringAsFixed(2)}',
                                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              SizedBox(width: 8),
                              IconButton(
                                icon: Icon(Icons.close, color: Colors.red, size: 20),
                                onPressed: () => _removeItem(i),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // Bottom Summary & Actions
          Container(
            padding: EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [BoxShadow(color: Colors.black12, blurRadius: 10, offset: Offset(0, -2))],
            ),
            child: SafeArea(
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Total (${_items.length} items)', style: TextStyle(fontSize: 16)),
                      Text('₹${_total.toStringAsFixed(2)}',
                          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.indigo)),
                    ],
                  ),
                  SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _addItem,
                          icon: Icon(Icons.add),
                          label: Text('Add Item'),
                          style: OutlinedButton.styleFrom(padding: EdgeInsets.all(14)),
                        ),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton.icon(
                          onPressed: _items.isNotEmpty ? _printBill : null,
                          icon: Icon(Icons.print),
                          label: Text('Print Bill'),
                          style: ElevatedButton.styleFrom(
                            padding: EdgeInsets.all(14),
                            backgroundColor: Colors.indigo,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

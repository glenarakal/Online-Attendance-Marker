
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:thermal_receipt_printing/services/screen.dart';

void main() => runApp(MyApp());

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Thermal Printer',
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
      home: ShopSetupScreen()
    );
  }
}

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';

/// Family scans the QR shown on the elder's phone.
class ScanScreen extends StatefulWidget {
  const ScanScreen({super.key});

  @override
  State<ScanScreen> createState() => _ScanScreenState();
}

class _ScanScreenState extends State<ScanScreen> {
  bool _done = false;
  String? _msg;

  void _onDetect(BarcodeCapture capture) {
    if (_done) return;
    for (final b in capture.barcodes) {
      final raw = b.rawValue;
      if (raw == null) continue;
      final token = AppSettings.parsePairUri(raw);
      if (token != null) {
        _done = true;
        context.read<AppSettings>().chooseFamily(token);
        Navigator.of(context).maybePop();
        return;
      }
      setState(() => _msg = 'That is not an ElderWatch code.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Scan the elder\'s QR code')),
      body: Stack(
        children: [
          MobileScanner(onDetect: _onDetect),
          if (_msg != null)
            Positioned(
              left: 16,
              right: 16,
              bottom: 32,
              child: Card(
                  child: Padding(
                      padding: const EdgeInsets.all(12), child: Text(_msg!))),
            ),
        ],
      ),
    );
  }
}

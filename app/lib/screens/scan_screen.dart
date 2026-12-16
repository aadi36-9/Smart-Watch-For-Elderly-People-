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
        _askNameThenJoin(token);
        return;
      }
      setState(() => _msg = 'That is not an ElderWatch code.');
    }
  }

  /// Joining needs a name (D31). Cancel = go back to scanning, nothing is joined.
  Future<void> _askNameThenJoin(String token) async {
    final settings = context.read<AppSettings>();
    final ctrl = TextEditingController(text: settings.familyName);
    final name = await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) {
        String? err;
        return StatefulBuilder(
          builder: (ctx, setD) => AlertDialog(
            title: const Text('Your name'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('The elder and other family will see this name. It is required to connect.'),
                const SizedBox(height: 12),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: InputDecoration(
                      labelText: 'Name', errorText: err, border: const OutlineInputBorder()),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Cancel')),
              FilledButton(
                onPressed: () {
                  final v = ctrl.text.trim();
                  if (v.length < 2) {
                    setD(() => err = 'Enter at least 2 letters');
                    return;
                  }
                  Navigator.of(ctx).pop(v);
                },
                child: const Text('Connect'),
              ),
            ],
          ),
        );
      },
    );
    ctrl.dispose();
    if (!mounted) return;
    if (name == null) {
      setState(() {
        _done = false;
        _msg = 'Not connected. A name is needed to join.';
      });
      return;
    }
    await settings.saveFamilyName(name);
    await settings.chooseFamily(token);
    if (mounted) Navigator.of(context).maybePop();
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

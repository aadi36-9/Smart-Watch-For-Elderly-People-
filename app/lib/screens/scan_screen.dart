import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';
import '../theme/carewatch_theme.dart';
import '../widgets/theme_picker.dart';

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
    final t = Theme.of(context).textTheme;
    final c = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Scan QR code'), actions: const [ThemeButton()]),
      body: ListView(
        padding: const EdgeInsets.all(CareWatchTokens.spaceLg),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(CareWatchTokens.spaceXl),
              child: Column(children: [
                Text("Scan the elder's QR code", style: t.headlineSmall),
                const SizedBox(height: 4),
                Text('On the elder\'s phone: Settings, then "Show pairing QR code".',
                    style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
                    textAlign: TextAlign.center),
                const SizedBox(height: CareWatchTokens.spaceLg),
                ClipRRect(
                  borderRadius: BorderRadius.circular(CareWatchTokens.radiusCard),
                  child: SizedBox(
                    width: 280,
                    height: 280,
                    child: Stack(fit: StackFit.expand, children: [
                      MobileScanner(onDetect: _onDetect),
                      Center(
                        child: Container(
                          width: 180,
                          height: 180,
                          decoration: BoxDecoration(
                            border: Border.all(color: c.primary, width: 3),
                            borderRadius: BorderRadius.circular(CareWatchTokens.radiusMd),
                          ),
                        ),
                      ),
                    ]),
                  ),
                ),
                if (_msg != null) ...[
                  const SizedBox(height: CareWatchTokens.spaceMd),
                  Text(_msg!, style: t.bodyMedium?.copyWith(color: c.error), textAlign: TextAlign.center),
                ],
              ]),
            ),
          ),
        ],
      ),
    );
  }
}

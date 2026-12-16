import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';

/// Shown to a family phone that has no name yet (for example, paired by an
/// older app version). It does not connect until a name is entered (D31).
class NameGateScreen extends StatefulWidget {
  const NameGateScreen({super.key});

  @override
  State<NameGateScreen> createState() => _NameGateScreenState();
}

class _NameGateScreenState extends State<NameGateScreen> {
  final _ctrl = TextEditingController();
  String? _err;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Enter your name')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('The elder and other family will see this name. You are not connected until you enter it.'),
            const SizedBox(height: 16),
            TextField(
              controller: _ctrl,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                  labelText: 'Name', errorText: _err, border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: () {
                final v = _ctrl.text.trim();
                if (v.length < 2) {
                  setState(() => _err = 'Enter at least 2 letters');
                  return;
                }
                context.read<AppSettings>().saveFamilyName(v);
              },
              child: const Text('Connect'),
            ),
            TextButton(
              onPressed: context.read<AppSettings>().reset,
              child: const Text('Leave'),
            ),
          ],
        ),
      ),
    );
  }
}

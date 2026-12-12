import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../services/app_settings.dart';

class RoleScreen extends StatefulWidget {
  const RoleScreen({super.key});

  @override
  State<RoleScreen> createState() => _RoleScreenState();
}

class _RoleScreenState extends State<RoleScreen> {
  final _code = TextEditingController();

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.read<AppSettings>();
    return Scaffold(
      appBar: AppBar(title: const Text('ElderWatch')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Who uses this phone?',
              style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: settings.chooseElder,
            icon: const Icon(Icons.watch),
            label: const Text('The person wearing the watch'),
          ),
          const SizedBox(height: 32),
          const Text('Or a family member? Enter the code shown on their phone:'),
          const SizedBox(height: 8),
          TextField(
            controller: _code,
            textCapitalization: TextCapitalization.characters,
            maxLength: 6,
            decoration: const InputDecoration(
                border: OutlineInputBorder(), labelText: 'Family code'),
          ),
          FilledButton.tonalIcon(
            onPressed: () {
              if (_code.text.trim().length == 6) settings.chooseFamily(_code.text);
            },
            icon: const Icon(Icons.family_restroom),
            label: const Text('Join as family'),
          ),
        ],
      ),
    );
  }
}

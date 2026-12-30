import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../crypto/key_manager.dart';
import '../../l10n/app_localizations.dart';

class KeyManagementScreen extends StatefulWidget {
  const KeyManagementScreen({super.key});
  @override
  State<KeyManagementScreen> createState() => _KeyManagementScreenState();
}

class _KeyManagementScreenState extends State<KeyManagementScreen> {
  final _convId = TextEditingController();

  Future<void> _rotate() async {
    final id = _convId.text.trim();
    if (id.isEmpty) return;
    await context.read<KeyManager>().rotateConversationKey(id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).rotated)));
    }
  }

  Future<void> _revoke() async {
    final id = _convId.text.trim();
    if (id.isEmpty) return;
    await context.read<KeyManager>().revokeConversationKey(id);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).revoked)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).keyManagementTitle)),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              controller: _convId,
              decoration: InputDecoration(labelText: AppLocalizations.of(context).conversationIdLabel),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                ElevatedButton(onPressed: _rotate, child: Text(AppLocalizations.of(context).rotateKey)),
                const SizedBox(width: 12),
                ElevatedButton(onPressed: _revoke, child: Text(AppLocalizations.of(context).revokeKey)),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              AppLocalizations.of(context).keyInfo,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}

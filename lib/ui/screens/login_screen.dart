import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/identity_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _name = TextEditingController();
  bool _busy = false;

  Future<void> _create() async {
    if (_name.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      await context.read<IdentityService>().create(_name.text.trim());
      if (mounted) Navigator.pushReplacementNamed(context, '/chats');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('ShadowChat Zero MAX',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              Text(AppLocalizations.of(context).createIdentityTitle,
                  textAlign: TextAlign.center),
              const SizedBox(height: 32),
              TextField(
                controller: _name,
                decoration: InputDecoration(labelText: AppLocalizations.of(context).displayNameLabel),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: _busy ? null : _create,
                child: _busy
                    ? const CircularProgressIndicator()
                    : Text(AppLocalizations.of(context).createIdentityButton),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

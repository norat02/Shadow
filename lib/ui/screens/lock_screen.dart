import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/auto_lock_service.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;

  Future<void> _unlock() async {
    final svc = context.read<AutoLockService>();
    if (svc.lockedOut) {
      setState(() => _error = 'Thử lại sau');
      return;
    }
    setState(() => _busy = true);
    final ok = await svc.unlock(_pin.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = ok ? null : 'Sai PIN';
    });
    if (ok) _pin.clear();
  }

  @override
  Widget build(BuildContext context) {
    final svc = context.watch<AutoLockService>();
    return Material(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.lock, size: 48),
                const SizedBox(height: 16),
                const Text('Ứng dụng đã khóa', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                const SizedBox(height: 16),
                TextField(
                  controller: _pin,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'PIN',
                    errorText: _error,
                  ),
                  onSubmitted: (_) => _unlock(),
                ),
                const SizedBox(height: 16),
                if (svc.lockedOut)
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Text('Quá nhiều lần thử. Vui lòng đợi.'),
                  ),
                if (!svc.lockedOut && svc.failedAttempts > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text('Sai ${svc.failedAttempts}/5'),
                  ),
                ElevatedButton(
                  onPressed: (_busy || svc.lockedOut) ? null : _unlock,
                  child: _busy
                      ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Text('Mở khóa'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

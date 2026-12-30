import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/auto_lock_service.dart';
import '../screens/lock_screen.dart';

class AutoLockGate extends StatelessWidget {
  final Widget child;
  const AutoLockGate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final autoLock = context.watch<AutoLockService>();
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => autoLock.recordActivity(),
      child: Stack(
        children: [
          child,
          if (autoLock.locked) const LockScreen(),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/identity_service.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _go();
  }

  Future<void> _go() async {
    final id = context.read<IdentityService>();
    final has = await id.has();
    if (!mounted) return;
    Navigator.pushReplacementNamed(context, has ? '/chats' : '/login');
  }

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator()),
    );
  }
}

import 'dart:convert';

import 'package:flutter/material.dart';

import '../../services/bot_service.dart';
import '../../crypto/key_manager.dart';
import '../../crypto/crypto_service.dart';

class BotSettingsScreen extends StatefulWidget {
  const BotSettingsScreen({super.key});
  @override
  State<BotSettingsScreen> createState() => _BotSettingsScreenState();
}

class _BotSettingsScreenState extends State<BotSettingsScreen> {
  // placeholder; full content from local
  @override
  Widget build(BuildContext context) => const Scaffold(body: Center(child: Text('Bots')));
}

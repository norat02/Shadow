import 'package:flutter/material.dart';
import 'theme.dart';
import 'ui/screens/chat_list_screen.dart';
import 'ui/screens/chat_screen.dart';
import 'ui/screens/key_management_screen.dart';
import 'ui/screens/login_screen.dart';
import 'ui/screens/qr_scan_screen.dart';
import 'ui/screens/qr_show_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/screens/splash_screen.dart';

class ShadowChatApp extends StatelessWidget {
  const ShadowChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ShadowChat Zero MAX',
      debugShowCheckedModeBanner: false,
      theme: ShadowTheme.dark(),
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreen(),
        '/login': (_) => const LoginScreen(),
        '/chats': (_) => const ChatListScreen(),
        '/chat': (_) => const ChatScreen(),
        '/qr-show': (_) => const QrShowScreen(),
        '/qr-scan': (_) => const QrScanScreen(),
        '/settings': (_) => const SettingsScreen(),
        '/keys': (_) => const KeyManagementScreen(),
      },
    );
  }
}

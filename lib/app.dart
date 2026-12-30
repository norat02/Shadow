import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:provider/provider.dart';

import 'l10n/app_localizations.dart';
import 'services/locale_controller.dart';
import 'services/theme_controller.dart';
import 'theme.dart';
import 'ui/screens/bot_settings_screen.dart';
import 'ui/screens/chat_list_screen.dart';
import 'ui/screens/chat_screen.dart';
import 'ui/screens/create_group_screen.dart';
import 'ui/screens/encryption_code_screen.dart';
import 'ui/screens/group_chat_screen.dart';
import 'ui/screens/key_management_screen.dart';
import 'ui/screens/login_screen.dart';
import 'ui/screens/qr_scan_screen.dart';
import 'ui/screens/qr_show_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/widgets/auto_lock_gate.dart';
import 'ui/screens/splash_screen.dart';

class ShadowChatApp extends StatelessWidget {
  const ShadowChatApp({super.key});

  @override
  Widget build(BuildContext context) {
    final locale = context.watch<LocaleController>().locale;
    final themeMode = context.watch<ThemeController>().mode;
    return AutoLockGate(
      child: MaterialApp(
      title: 'ShadowChat Zero MAX',
      debugShowCheckedModeBanner: false,
      theme: ShadowTheme.light(),
      darkTheme: ShadowTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('en'),
        Locale('vi'),
        Locale('zh'),
      ],
      initialRoute: '/',
      routes: {
        '/': (_) => const SplashScreen(),
        '/login': (_) => const LoginScreen(),
        '/chats': (_) => const ChatListScreen(),
        '/chat': (_) => const ChatScreen(),
        '/group-chat': (_) => const GroupChatScreen(),
        '/create-group': (_) => const CreateGroupScreen(),
        '/qr-show': (_) => const QrShowScreen(),
        '/qr-scan': (_) => const QrScanScreen(),
        '/settings': (_) => const SettingsScreen(),
        '/bots': (_) => const BotSettingsScreen(),
        '/encryption-code': (_) => const EncryptionCodeScreen(),
        '/keys': (_) => const KeyManagementScreen(),
      },
      ),
    );
  }
}

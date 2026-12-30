import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../l10n/app_localizations.dart';
import '../../services/backup_service.dart';
import '../../services/identity_service.dart';
import '../../services/locale_controller.dart';
import '../../services/auto_lock_service.dart';
import '../../services/screenshot_guard.dart';
import '../../models/identity.dart';
import '../../services/theme_controller.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _blockScreenshots = false;
  Identity? _identity;

  @override
  void initState() {
    super.initState();
    _blockScreenshots = context.read<ScreenshotGuard>().blockAll;
    context.read<IdentityService>().load().then((v) {
      if (mounted) setState(() => _identity = v);
    });
  }

  Future<String?> _askPin(BuildContext ctx, {required bool confirm}) async {
    final c1 = TextEditingController();
    final c2 = TextEditingController();
    return showDialog<String>(
      context: ctx,
      builder: (dctx) {
        String? error;
        return StatefulBuilder(
          builder: (dctx, setSt) => AlertDialog(
            title: Text(confirm ? 'Đặt PIN' : 'Nhập PIN'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: c1,
                  obscureText: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(labelText: 'PIN', errorText: error),
                ),
                if (confirm)
                  TextField(
                    controller: c2,
                    obscureText: true,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Nhập lại PIN'),
                  ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.pop(dctx), child: const Text('Hủy')),
              TextButton(
                onPressed: () {
                  if (!AutoLockService.isValidPin(c1.text)) {
                    setSt(() => error = 'PIN phải 4-6 chữ số');
                    return;
                  }
                  if (confirm && c1.text != c2.text) {
                    setSt(() => error = 'PIN không khớp');
                    return;
                  }
                  Navigator.pop(dctx, c1.text);
                },
                child: const Text('OK'),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _section(String title) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Text(
          title,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Theme.of(context).colorScheme.primary,
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final themeMode = context.watch<ThemeController>().mode;
    return Scaffold(
      appBar: AppBar(title: Text(AppLocalizations.of(context).securitySettingsTitle)),
      body: ListView(
        children: [
          ListTile(
            leading: const CircleAvatar(child: Icon(Icons.person)),
            title: Text(_identity?.displayName ?? '...'),
            subtitle: Text(_identity?.id ?? ''),
          ),
          _section('Giao diện'),
          ListTile(
            leading: Icon(
              themeMode == ThemeMode.system
                  ? Icons.brightness_auto
                  : themeMode == ThemeMode.dark
                      ? Icons.dark_mode
                      : Icons.light_mode,
            ),
            title: const Text('Giao diện'),
            subtitle: Text(
              themeMode == ThemeMode.system
                  ? 'Theo hệ thống'
                  : themeMode == ThemeMode.dark
                      ? 'Tối'
                      : 'Sáng',
            ),
            onTap: () async {
              final ctrl = context.read<ThemeController>();
              final chosen = await showDialog<ThemeMode>(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: const Text('Giao diện'),
                  children: [
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, ThemeMode.system),
                      child: const Text('Theo hệ thống'),
                    ),
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, ThemeMode.light),
                      child: const Text('Sáng'),
                    ),
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(ctx, ThemeMode.dark),
                      child: const Text('Tối'),
                    ),
                  ],
                ),
              );
              if (chosen != null) await ctrl.setMode(chosen);
            },
          ),
          ListTile(
            leading: const Icon(Icons.smart_toy),
            title: const Text('Bot / API token'),
            onTap: () => Navigator.pushNamed(context, '/bots'),
          ),
          _section('Bảo mật'),
          SwitchListTile(
            secondary: const Icon(Icons.no_photography),
            title: const Text('Chặn chụp màn hình'),
            subtitle: const Text('Không cho chụp hoặc quay màn hình ứng dụng'),
            value: _blockScreenshots,
            onChanged: (v) async {
              setState(() => _blockScreenshots = v);
              await context.read<ScreenshotGuard>().setBlockAll(v);
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.lock_clock),
            title: const Text('Tự khóa ứng dụng'),
            subtitle: const Text('Khóa sau 60 giây không hoạt động'),
            value: context.watch<AutoLockService>().enabled,
            onChanged: (v) async {
              final svc = context.read<AutoLockService>();
              if (v) {
                final pin = await _askPin(context, confirm: true);
                if (pin != null) await svc.enable(pin);
              } else {
                final pin = await _askPin(context, confirm: false);
                if (pin != null) await svc.disable(pin);
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.vpn_key),
            title: Text(AppLocalizations.of(context).keyManagement),
            onTap: () => Navigator.pushNamed(context, '/keys'),
          ),
          _section('Dữ liệu'),
          ListTile(
            leading: const Icon(Icons.backup),
            title: Text(AppLocalizations.of(context).backupData),
            onTap: () async {
              final backup = context.read<BackupService>();
              final path = await backup.exportEncrypted('shadowchat-backup', 'change-me');
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(AppLocalizations.of(context).backupSaved(path))),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever),
            title: Text(AppLocalizations.of(context).wipeIdentity),
            textColor: Colors.red,
            onTap: () async {
              await context.read<IdentityService>().wipe();
              if (context.mounted) Navigator.pushReplacementNamed(context, '/login');
            },
          ),
          _section('Khác'),
          ListTile(
            leading: const Icon(Icons.language),
            title: Text(AppLocalizations.of(context).language),
            subtitle: Text(context.watch<LocaleController>().locale?.languageCode ?? 'system'),
            onTap: () async {
              final ctrl = context.read<LocaleController>();
              final chosen = await showDialog<String>(
                context: context,
                builder: (ctx) => SimpleDialog(
                  title: Text(AppLocalizations.of(ctx).language),
                  children: [
                    SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'system'), child: const Text('System')),
                    SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'en'), child: const Text('English')),
                    SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'vi'), child: const Text('Tiếng Việt')),
                    SimpleDialogOption(onPressed: () => Navigator.pop(ctx, 'zh'), child: const Text('中文')),
                  ],
                ),
              );
              if (chosen == null) return;
              if (chosen == 'system') {
                ctrl.setLocale(null);
              } else {
                ctrl.setLocale(Locale(chosen));
              }
            },
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              AppLocalizations.of(context).settingsNote,
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}

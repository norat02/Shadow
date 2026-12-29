import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../services/backup_service.dart';
import '../../services/identity_service.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cài đặt bảo mật')),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.vpn_key),
            title: const Text('Quản lý khóa mã hóa'),
            onTap: () => Navigator.pushNamed(context, '/keys'),
          ),
          ListTile(
            leading: const Icon(Icons.backup),
            title: const Text('Sao lưu dữ liệu đã mã hóa'),
            onTap: () async {
              final backup = context.read<BackupService>();
              final path = await backup.exportEncrypted('shadowchat-backup', 'change-me');
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Đã lưu: $path')),
                );
              }
            },
          ),
          ListTile(
            leading: const Icon(Icons.delete_forever),
            title: const Text('Xóa danh tính (wipe)'),
            textColor: Colors.red,
            onTap: () async {
              await context.read<IdentityService>().wipe();
              if (context.mounted) Navigator.pushReplacementNamed(context, '/login');
            },
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Lưu ý: signaling server chỉ trao đổi thông tin thiết lập kết nối, '
              'không chuyển tiếp nội dung tin nhắn. TURN không dùng mặc định.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ),
        ],
      ),
    );
  }
}
